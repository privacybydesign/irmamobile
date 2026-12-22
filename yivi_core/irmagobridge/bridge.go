package irmagobridge

import (
	"crypto/tls"
	"crypto/x509"
	"embed"
	"encoding/json"
	"fmt"
	"io/fs"
	"net/http"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"sync"
	"time"

	"github.com/go-errors/errors"
	"github.com/privacybydesign/irmago/client"
	"github.com/privacybydesign/irmago/irma"
	"github.com/privacybydesign/irmago/irma/irmaclient"
	"github.com/sirupsen/logrus"
)

// IrmaMobileBridge is the iOS or Android native component that is used for message passing
type IrmaMobileBridge interface {
	DispatchFromGo(name string, payload string)
	DebugLog(message string)
}

type Signer irmaclient.Signer

const (
	// how often the EUDI certificate revocation lists are re-fetched
	eudiCrlUpdateInterval = 60 * time.Minute
	// how often our own sweep re-fetches the referenced Token Status Lists
	statusTokenListRefreshInterval = 60 * time.Minute
	// How often the notifications are brought in step with the cards while the
	// app stays open, for a card that crosses an expiry line meanwhile.
	notificationsReconcileInterval = 60 * time.Minute
)

var bridge IrmaMobileBridge
var yiviClient *client.Client
var appDataVersion = "v2"
var clientLoaded = make(chan struct{})
var clientErr *errors.Error

//go:embed assets
var embeddedAssets embed.FS

// eventHandler maintains a sessionLookup for actions incoming
// from irma_mobile (see action_handler.go)
var bridgeEventHandler = &eventHandler{}

// clientHandler is used for messages coming in from irmago (see client_handler.go)
var bridgeClientHandler = &YiviClientHandler{}
var sessionHandler = &YiviSessionHandler{}

// Prestart is invoked only on Android in MainActivity's onCreate, to initialize
// the Go binding at the earliest moment, instead of inside the Flutter plugin
func Prestart() {
	// noop
}

type writer func(string)

func (p writer) Write(b []byte) (int, error) {
	p(string(b))
	return len(b), nil
}

// Start is invoked from the native side, when the app starts. locale is the
// effective app language (a bare language code such as "nl"); irmago uses it
// to resolve all app-facing text and logos.
func Start(givenBridge IrmaMobileBridge, appDataPath string, assetsPath string, signer Signer, aesKey []byte, locale string) {
	defer recoverFromEarlyPanic("Starting of bridge panicked")

	// Copy the byte slice to a byte array. This enforces the correct key size and prevents that the
	// bytes change due to unexpected memory allocation of C.
	var aesKeyCopy [32]byte
	copy(aesKeyCopy[:], aesKey)

	bridge = givenBridge

	startMu.Lock()
	defer startMu.Unlock()
	if starting {
		// Started before: the client is there, is being opened, or could not be (clientErr), and
		// retrying won't help. Either way, we just return - also ensuring that clientLoaded is not
		// closed a second time, which would panic.
		return
	}
	starting = true

	// Opening the client reads the disk and the schemes, which takes a while: off the thread the
	// app calls in on, which is also the thread its UI runs on. The events from the app wait for
	// clientLoaded.
	go func() {
		defer close(clientLoaded) // make all future reads return immediately
		defer recoverFromEarlyPanic("Starting of bridge panicked")
		startClient(appDataPath, assetsPath, signer, aesKeyCopy, locale)
	}()
}

// starting is set once Start was called, until Stop.
var (
	startMu  sync.Mutex
	starting bool
)

// startClient opens the client (yiviClient), or sets clientErr.
func startClient(appDataPath string, assetsPath string, signer Signer, aesKeyCopy [32]byte, locale string) {
	// Older Android versions don't have the most recent cacerts in storage. Because web browsers either ship their own
	// cacerts or rely on expired cacerts (the trust anchor approach), websites keep working on these devices.
	// To make sure the IRMA app keeps working too, we ship it with some cacerts that are known to be missing.
	rootCAs, err := x509.SystemCertPool()
	if err != nil {
		clientErr = errors.WrapPrefix(err, "System certificate pool could not be loaded", 0)
		return
	}

	err = fs.WalkDir(embeddedAssets, "assets/cacerts", func(path string, d fs.DirEntry, err error) error {
		// We have to skip the root directory itself.
		if err != nil || d.IsDir() {
			return err
		}

		f, err := embeddedAssets.ReadFile(path)
		if err != nil {
			return err
		}

		if !rootCAs.AppendCertsFromPEM(f) {
			return errors.Errorf("Certificate could not be parsed: %s", path)
		}
		return nil
	})
	if err != nil {
		clientErr = errors.WrapPrefix(err, "Embedded certificates could not be loaded", 0)
		return
	}
	tlsConfig := &tls.Config{
		RootCAs: rootCAs,
		// Go's default for clients, spelled out: nothing older than TLS 1.2 is spoken.
		MinVersion: tls.VersionTLS12,
		CipherSuites: []uint16{
			// TLS 1.3 cipher suites are always accepted, so we only specify the secure cipher suites for <= TLS 1.2.
			tls.TLS_ECDHE_ECDSA_WITH_CHACHA20_POLY1305_SHA256,
			tls.TLS_ECDHE_RSA_WITH_CHACHA20_POLY1305_SHA256,
			tls.TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256,
			tls.TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384,
			tls.TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256,
			tls.TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384,
		},
	}
	irma.SetTLSClientConfig(tlsConfig)
	useTLSConfigForDefaultTransport(tlsConfig)

	// Check for user data directory, and create version-specific directory
	exists, err := pathExists(appDataPath)
	if err != nil || !exists {
		clientErr = errors.WrapPrefix(err, "Cannot access app data directory", 0)
		return
	}

	appVersionDataPath := filepath.Join(appDataPath, appDataVersion)
	exists, err = pathExists(appVersionDataPath)
	if err != nil {
		clientErr = errors.WrapPrefix(err, "Cannot check for app data path existence", 0)
		return
	}

	if !exists {
		if err = os.Mkdir(appVersionDataPath, 0770); err != nil {
			clientErr = errors.WrapPrefix(err, "Cannot create app data directory", 0)
			return
		}
	}

	// forward irma log message to bridge. Warnings are deliberately NOT escalated
	// to app-facing ErrorEvents — a warning is not an error, and doing so flooded
	// the app with non-fatal ones. They arrive as debug log lines only while the
	// level is Info: outside developer mode it drops to ErrorLevel below, and
	// logrus then filters warnings out before they reach this writer.
	irma.Logger.SetOutput(writer(func(m string) {
		bridge.DebugLog(fmt.Sprintf("[irmago] %s", m))
	}))

	// Initialize the client
	irmaConfigurationPath := filepath.Join(assetsPath, "irma_configuration")
	eudiAppDataPath := filepath.Join(appVersionDataPath, "eudi")

	// set to trace level for initializing client, then determine the level based on whether dev mode is enabled
	irma.Logger.SetLevel(logrus.InfoLevel)
	yiviClient, err = client.New(appVersionDataPath, irmaConfigurationPath, eudiAppDataPath, bridgeClientHandler, sessionHandler, signer, aesKeyCopy, locale)
	if err != nil {
		clientErr = errors.WrapPrefix(err, "Cannot initialize client", 0)
		return
	}

	if !yiviClient.GetPreferences().DeveloperMode {
		irma.Logger.SetLevel(logrus.ErrorLevel)
	}

	// The client owns both jobs. Its status sweep runs immediately and then on
	// the interval, and wakes the app itself through ClientHandler.
	// CredentialsChanged whenever a status actually moved.
	//
	// The notification pass runs the same way and wakes the app through
	// ClientHandler.NotificationsChanged.
	yiviClient.InitJobs(eudiCrlUpdateInterval, statusTokenListRefreshInterval, notificationsReconcileInterval)
}

// useTLSConfigForDefaultTransport gives Go's default HTTP transport the same TLS
// configuration as the IRMA transport. irma.SetTLSClientConfig only reaches the
// IRMA and keyshare traffic; the EUDI clients in irmago (OpenID4VCI, OpenID4VP,
// status lists, did:web) use http clients without a transport of their own, which
// fall back to http.DefaultTransport. Without this they would accept the weaker
// TLS 1.2 cipher suites and miss the embedded root certificates.
func useTLSConfigForDefaultTransport(config *tls.Config) {
	if transport, ok := http.DefaultTransport.(*http.Transport); ok {
		transport.TLSClientConfig = config.Clone()
	}
}

func dispatchEvent(event any) {
	jsonBytes, err := json.MarshalIndent(event, "", "    ")
	if err != nil {
		reportError(errors.Errorf("Cannot marshal event payload: %s", err), false)
		return
	}

	eventName := strings.Title(reflect.TypeOf(event).Elem().Name())
	bridge.DebugLog("Sending event " + eventName)
	bridge.DispatchFromGo(eventName, string(jsonBytes))
}

func Stop() {
	defer recoverFromEarlyPanic("Closing of bridge panicked")

	startMu.Lock()
	defer startMu.Unlock()
	if !starting {
		return
	}
	// A client still being opened is closed once it is there.
	<-clientLoaded

	if yiviClient != nil {
		if err := yiviClient.Close(); err != nil {
			clientErr = errors.WrapPrefix(err, "Cannot close client", 0)
			return
		}
	}

	yiviClient = nil
	clientErr = nil
	clientLoaded = make(chan struct{})
	starting = false
}

func reportError(err *errors.Error, fatal bool) {
	message := fmt.Sprintf("%s\n%s", err.Error(), err.ErrorStack())

	// raven.CaptureError(err, nil)
	bridge.DebugLog(message)

	// We need to json encode the error, but cant do full error checking
	jsonBytes, err2 := json.Marshal(errorEvent{Exception: err.Error(), Stack: err.ErrorStack(), Fatal: fatal})
	if err2 != nil {
		bridge.DebugLog(err2.Error())
	} else {
		bridge.DispatchFromGo("ErrorEvent", string(jsonBytes))
	}
}

// PathExists checks if the specified path exists.
func pathExists(path string) (bool, error) {
	_, err := os.Stat(path)
	if err == nil {
		return true, nil
	}
	if os.IsNotExist(err) {
		return false, nil
	}
	return true, err
}

// recoverFromPanic recovers a panic, converts it to an error and reports it back as an ErrorEvent.
func recoverFromPanic(message string) {
	if e := recover(); e != nil {
		reportError(errors.WrapPrefix(e, message, 0), false)
	}
}

// recoverFromEarlyPanic recovers a panic, converts it to an error and caches it in clientErr. It will be handled
// as soon as the app is ready. Only use this function when the app is not ready yet to handle errors. Otherwise,
// use recoverFromPanic.
func recoverFromEarlyPanic(message string) {
	if e := recover(); e != nil {
		clientErr = errors.WrapPrefix(e, message, 0)
	}
}

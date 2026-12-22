package irmagobridge

import (
	"encoding/json"
	"fmt"

	"github.com/go-errors/errors"
	"github.com/privacybydesign/irmago/irma"
)

// nativeEvents handles the events from the app in order, off the thread the
// app calls in on (see eventQueue).
var nativeEvents = newEventQueue(func(e nativeEvent) { handleNativeEvent(e.name, e.payload) })

// DispatchFromNative receives events from the Android / iOS native side. It
// returns at once: the event is handled after the ones before it, on the
// queue's goroutine.
func DispatchFromNative(eventName, payloadString string) {
	nativeEvents.add(nativeEvent{name: eventName, payload: payloadString})
}

func handleNativeEvent(eventName, payloadString string) {
	defer recoverFromPanic(fmt.Sprintf("Handling %s panicked", eventName))

	payloadBytes := []byte(payloadString)
	var err error

	<-clientLoaded
	if clientErr != nil {
		// Error occurred during client initialization. If the app is ready, we can report it.
		// If the client couldn't be started at all, we can't do anything sensible here, so then just return.
		fatal := yiviClient == nil
		if eventName == "AppReadyEvent" {
			reportError(clientErr, fatal)
		}
		if fatal {
			return
		}
	}

	switch eventName {
	case "AppReadyEvent":
		dispatchEnrollmentStatusEvent()
		dispatchConfigurationEvent()
		dispatchPreferencesEvent()
		dispatchNotificationsEvent()
	case "EnrollEvent":
		event := &enrollEvent{}
		if err = json.Unmarshal(payloadBytes, event); err == nil {
			err = bridgeEventHandler.enroll(event)
		}
	case "AuthenticateEvent":
		event := &authenticateEvent{}
		if err = json.Unmarshal(payloadBytes, event); err == nil {
			err = bridgeEventHandler.authenticate(event)
		}
	case "ChangePinEvent":
		event := &changePinEvent{}
		if err = json.Unmarshal(payloadBytes, event); err == nil {
			err = bridgeEventHandler.changePin(event)
		}
	case "NewSessionEvent":
		event := &newSessionEvent{}
		if err = json.Unmarshal(payloadBytes, event); err == nil {
			err = bridgeEventHandler.newSession(event)
		}
	case "PreviewSessionEvent":
		event := &previewSessionEvent{}
		if err = json.Unmarshal(payloadBytes, event); err == nil {
			err = bridgeEventHandler.previewSession(event)
		}
	case "SessionUserInteractionEvent":
		event := &sessionUserInteractionEvent{}
		if err = json.Unmarshal(payloadBytes, event); err != nil {
			break
		}
		// Run in a goroutine: the permission handler may block waiting for
		// pin input (via the keyshare session), which only arrives as a later
		// event. Running it on the event queue would block the queue, so that
		// event would never be handled.
		go func() {
			defer recoverFromPanic("Handling SessionUserInteractionEvent panicked")
			if err := bridgeEventHandler.handleUserInteraction(event); err != nil {
				reportError(errors.New(err), false)
			}
		}()
	case "ClearAllDataEvent":
		err = bridgeEventHandler.clearAllData()
	case "DeleteKeyshareTokensEvent":
		err = bridgeEventHandler.deleteKeyshareTokens()
	case "DeleteCredentialEvent":
		event := &deleteCredentialEvent{}
		if err = json.Unmarshal(payloadBytes, event); err == nil {
			err = bridgeEventHandler.deleteCredential(event)
		}
	case "UpdateSchemesEvent":
		go func() {
			defer recoverFromPanic("Handling UpdateSchemesEvent panicked")
			err := bridgeEventHandler.updateSchemes()
			// Ignore transport errors
			if serr, ok := err.(*irma.SessionError); ok && serr.ErrorType == irma.ErrorTransport {
				return
			}
			if err != nil {
				reportError(errors.New(err), false)
			}
		}()
	case "RefreshCredentialStatusesEvent":
		// In a goroutine: the sweep fetches over HTTP and would hold up the
		// event queue (as with UpdateSchemesEvent above).
		go func() {
			defer recoverFromPanic("Handling RefreshCredentialStatusesEvent panicked")
			if err := bridgeEventHandler.refreshCredentialStatuses(); err != nil {
				reportError(errors.New(err), false)
			}
		}()
	case "QueryLogsEvent":
		event := &queryLogsEvent{}
		if err = json.Unmarshal(payloadBytes, &event); err == nil {
			err = bridgeEventHandler.queryLogs(event)
		}
	case "CountLogsEvent":
		event := &countLogsEvent{}
		if err = json.Unmarshal(payloadBytes, &event); err == nil {
			err = bridgeEventHandler.countLogs(event)
		}
	case "ListPartiesEvent":
		event := &listPartiesEvent{}
		if err = json.Unmarshal(payloadBytes, &event); err == nil {
			err = bridgeEventHandler.listParties(event)
		}
	case "ClientPreferencesEvent":
		event := &clientPreferencesEvent{}
		if err = json.Unmarshal(payloadBytes, &event); err == nil {
			err = bridgeEventHandler.setPreferences(event)
		}
	case "InstallSchemeEvent":
		event := &installSchemeEvent{}
		if err = json.Unmarshal(payloadBytes, &event); err == nil {
			err = bridgeEventHandler.installScheme(event)
		}
	case "RemoveSchemeEvent":
		event := &removeSchemeEvent{}
		if err = json.Unmarshal(payloadBytes, &event); err == nil {
			err = bridgeEventHandler.removeScheme(event)
		}
	case "RemoveRequestorSchemeEvent":
		event := &removeRequestorSchemeEvent{}
		if err = json.Unmarshal(payloadBytes, &event); err == nil {
			err = bridgeEventHandler.removeRequestorScheme(event)
		}
	case "RequestDebugSchemesEvent":
		err = bridgeEventHandler.requestDebugSchemes()
	case "RequestSupportDirectoryEvent":
		err = bridgeEventHandler.requestSupportDirectory()
	case "InstallCertificateEvent":
		event := &installCertificateEvent{}
		if err = json.Unmarshal(payloadBytes, &event); err == nil {
			err = bridgeEventHandler.installCertificate(event)
		}
	case "RemoveCertificateEvent":
		event := &removeCertificateEvent{}
		if err = json.Unmarshal(payloadBytes, &event); err == nil {
			err = bridgeEventHandler.removeCertificate(event)
		}
	case "MarkNotificationsReadEvent":
		event := &markNotificationsReadEvent{}
		if err = json.Unmarshal(payloadBytes, &event); err == nil {
			err = bridgeEventHandler.markNotificationsRead(event)
		}
	case "DismissNotificationEvent":
		event := &dismissNotificationEvent{}
		if err = json.Unmarshal(payloadBytes, &event); err == nil {
			err = bridgeEventHandler.dismissNotification(event)
		}
	case "AppResumedEvent":
		err = bridgeEventHandler.appResumed()
	case "SetLocaleEvent":
		event := &setLocaleEvent{}
		if err = json.Unmarshal(payloadBytes, &event); err == nil {
			err = bridgeEventHandler.setLocale(event)
		}
	}

	if err != nil {
		reportError(errors.New(err), false)
	}
}

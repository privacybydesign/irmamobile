package irmagobridge

import (
	"encoding/json"
	"fmt"

	"github.com/go-errors/errors"
	"github.com/privacybydesign/irmago/eudi"
	"github.com/privacybydesign/irmago/eudi/utils"
)

type WrappedEudiConfiguration eudi.Configuration
type Cert struct {
	Thumbprint string `json:"thumbprint"`
	Subject    string `json:"subject"`
	ChildCert  *Cert  `json:"childCert,omitempty"`
	Deleteable bool   `json:"deleteable"`
}

func (conf *WrappedEudiConfiguration) MarshalJSON() ([]byte, error) {
	var encodedData struct {
		Issuers   []Cert `json:"issuers"`
		Verifiers []Cert `json:"verifiers"`
	}

	encodedData.Issuers = []Cert{}
	encodedData.Verifiers = []Cert{}

	// Get issuer certs
	issuerCerts, err := conf.Issuers.GetSavedTrustChains()
	if err != nil {
		return nil, err
	}

	// Read the bytes as certs
	for _, chain := range issuerCerts {
		chain, err := utils.ParsePemCertificateChain(chain)
		if err != nil {
			return nil, err
		}

		var parentCert *Cert
		for _, cert := range chain {
			c := &Cert{
				Thumbprint: fmt.Sprintf("%x", cert.Signature),
				Subject:    cert.Subject.CommonName,
				// Only the chain's top-level (leaf) certificate is removable:
				// its thumbprint names the chain's file on disk, and removing
				// it removes the whole chain.
				Deleteable: parentCert == nil,
			}

			if parentCert != nil {
				parentCert.ChildCert = c
			} else {
				encodedData.Issuers = append(encodedData.Issuers, *c)
			}
			parentCert = c
		}
	}

	// Get issuer certs
	verifierCerts, err := conf.Verifiers.GetSavedTrustChains()
	if err != nil {
		return nil, err
	}

	// Read the bytes as certs
	for _, chain := range verifierCerts {
		chain, err := utils.ParsePemCertificateChain(chain)
		if err != nil {
			return nil, err
		}

		var parentCert *Cert
		for _, cert := range chain {
			c := &Cert{
				Thumbprint: fmt.Sprintf("%x", cert.Signature),
				Subject:    cert.Subject.CommonName,
				// Only the chain's top-level (leaf) certificate is removable:
				// its thumbprint names the chain's file on disk, and removing
				// it removes the whole chain.
				Deleteable: parentCert == nil,
			}

			if parentCert != nil {
				parentCert.ChildCert = c
			} else {
				encodedData.Verifiers = append(encodedData.Verifiers, *c)
			}
			parentCert = c
		}
	}

	return json.Marshal(encodedData)
}

func dispatchConfigurationEvent() {
	dispatchEvent(schemeRules(yiviClient.GetIrmaConfiguration()))
	e := WrappedEudiConfiguration(*yiviClient.GetEudiConfiguration())
	dispatchEvent(&eudiConfigurationEvent{
		EudiConfiguration: &e,
	})
	dispatchCredentialsEvent()
}

func dispatchCredentialsEvent() {
	storeItems, err := yiviClient.GetCredentialStore()
	if err != nil {
		reportError(errors.Errorf("Failed to get credential store: %w", err), false)
	}
	dispatchEvent(&credentialStoreEvent{
		Credentials: storeItems,
	})

	creds, problematic, err := yiviClient.GetCredentials()
	if err != nil {
		reportError(errors.Errorf("Failed to get credentials: %w", err), false)
	}
	// Even when the read above failed for the EUDI half, `creds` still holds the
	// IRMA credentials that did load, and `problematic` surfaces stored
	// credentials the wallet cannot render so the app can show and delete them.
	dispatchEvent(&credentialsEvent{
		Credentials: creds,
		Problematic: problematic,
	})
}

// dispatchNotificationsEvent sends the notifications to show, in full. When
// they cannot be read the app keeps the list it has.
func dispatchNotificationsEvent() {
	// The first reconcile pass can finish before startClient has stored the
	// client; the app gets its first list on AppReadyEvent either way.
	if yiviClient == nil {
		return
	}
	notifications, err := yiviClient.GetNotifications()
	if err != nil {
		reportError(errors.Errorf("Failed to get notifications: %w", err), false)
		return
	}
	dispatchEvent(&notificationsEvent{Notifications: notifications})
}

func dispatchEnrollmentStatusEvent() {
	dispatchEvent(&enrollmentStatusEvent{
		EnrolledSchemeManagerIds:   yiviClient.EnrolledSchemeManagers(),
		UnenrolledSchemeManagerIds: yiviClient.UnenrolledSchemeManagers(),
	})
}

func dispatchPreferencesEvent() {
	dispatchEvent(&clientPreferencesEvent{
		Preferences: yiviClient.GetPreferences(),
	})
}

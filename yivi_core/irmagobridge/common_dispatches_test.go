package irmagobridge

import (
	"encoding/json"
	"testing"

	"github.com/privacybydesign/irmago/irma"
)

// The app reads these fields from the JSON of the configuration (IrmaConfiguration in
// irma_configuration.dart), so they must stay when the way the JSON is made changes.
func TestConfigurationJSONHasTheFieldsTheAppReads(t *testing.T) {
	credID := irma.NewCredentialTypeIdentifier("scheme.issuer.cred")
	conf := &irma.Configuration{
		Path: "/configuration",
		SchemeManagers: map[irma.SchemeManagerIdentifier]*irma.SchemeManager{
			irma.NewSchemeManagerIdentifier("scheme"): {ID: "scheme"},
		},
		CredentialTypes: map[irma.CredentialTypeIdentifier]*irma.CredentialType{
			credID: {ID: "cred", IssuerID: "issuer", SchemeManagerID: "scheme"},
		},
	}

	bts, err := json.Marshal((*WrappedConfiguration)(conf))
	if err != nil {
		t.Fatal(err)
	}
	var got map[string]json.RawMessage
	if err = json.Unmarshal(bts, &got); err != nil {
		t.Fatal(err)
	}

	for _, field := range []string{
		"SchemeManagers", "RequestorSchemes", "Requestors", "Issuers",
		"CredentialTypes", "AttributeTypes", "IssueWizards", "Path",
	} {
		if _, ok := got[field]; !ok {
			t.Errorf("field %s is missing from the JSON", field)
		}
	}

	var credTypes map[string]struct{ ID string }
	if err = json.Unmarshal(got["CredentialTypes"], &credTypes); err != nil {
		t.Fatal(err)
	}
	if credTypes[credID.String()].ID != "cred" {
		t.Errorf("credential type %s is missing from the JSON: %s", credID, got["CredentialTypes"])
	}
	if string(got["Path"]) != `"/configuration"` {
		t.Errorf("Path is %s", got["Path"])
	}
}

import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_flow.dart";

import "../../disclosure_session/disclosure_helpers.dart";
import "../../helpers/eudi_issuance_helpers.dart";
import "../../helpers/helpers.dart";
import "../../irma_binding.dart";
import "../eudi_choice_helpers.dart";

/// Issue two emails, then disclose. The Change sheet lists exactly the two
/// owned creds under "In your app" — nothing under "Not in your app yet"
/// (irmago leaves `obtainable_options == null` for OID4VCI cred types
/// because they have no `IssueURL`). The user picks the second one; one tap
/// selects it and closes the sheet.
Future<void> oneCredentialTwoChoicesTest(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  await pumpAndUnlockApp(tester, irmaBinding.repository);
  await issueEmailViaOpenID4VCI(
    tester,
    irmaBinding,
    email: "one@example.com",
    domain: "example.com",
  );
  await issueEmailViaOpenID4VCI(
    tester,
    irmaBinding,
    email: "two@template.com",
    domain: "template.com",
  );

  final dcql = {
    "credentials": [
      {
        "id": "mail",
        "format": "dc+sd-jwt",
        "meta": {
          "vct_values": [veramoEmailCredentialVct],
        },
        "claims": [
          {
            "path": ["email"],
          },
        ],
      },
    ],
  };

  final sessionUrl = await startVeramoVPSession(dcql);
  irmaBinding.repository.startTestSessionFromUrl(sessionUrl);
  await waitForRequest(tester);

  expect(find.byType(DisclosureFlow, skipOffstage: false), findsOneWidget);

  // The default is irmago's first candidate: the newest e-mail address.
  await evaluateCredentialCard(
    tester,
    findShareSlot(0),
    issuerName: "Test Issuer",
    credentialName: "Email Credential (SD-JWT)",
    attributes: [("Email", "two@template.com")],
  );

  await changeChoice(tester, 0);

  // Two owned, told apart by their value; nothing to add for OID4VCI.
  expectOnlyOwnedInSheet(2);
  expect(findSheetOwnedRowShowing("one@example.com"), findsOneWidget);
  expect(findSheetOwnedRowShowing("two@template.com"), findsOneWidget);

  // Pick the other owned cred: "Choose" applies it.
  await pickOwned(tester, "one@example.com");
  await evaluateCredentialCard(
    tester,
    findShareSlot(0),
    issuerName: "Test Issuer",
    credentialName: "Email Credential (SD-JWT)",
    attributes: [("Email", "one@example.com")],
  );

  await shareAndFinishEudiDisclosure(tester);

  await verifyMostRecentActivityLog(
    tester,
    expectedCredentials: [
      (
        credentialName: "Email Credential (SD-JWT)",
        issuerName: "Test Issuer",
        attributes: [("Email", "one@example.com")],
      ),
    ],
  );
}

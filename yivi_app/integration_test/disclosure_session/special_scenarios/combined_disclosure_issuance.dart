import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_flow.dart";
import "package:yivi_core/src/screens/session/result/issuance_success_screen.dart";
import "package:yivi_core/src/screens/session/session_screen.dart";

import "../../helpers/helpers.dart";
import "../../helpers/issuance_helpers.dart";
import "../../irma_binding.dart";
import "../../util.dart";
import "../disclosure_helpers.dart";

Future<void> combinedDisclosureIssuanceSessionTest(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  await pumpAndUnlockApp(tester, irmaBinding.repository);
  await issueEmailAddress(tester, irmaBinding);

  // Email address
  // And receiving the  irma-demo.sidn-pbdf.uniqueid credential
  const sessionRequest = '''
        {
          "@context": "https://irma.app/ld/request/issuance/v2",
          "credentials": [{
              "credential" : "irma-demo.sidn-pbdf.uniqueid",
              "attributes": {
                "uniqueid": "1234",
                "organization": "E-mail guild"
              }
            }],
          "disclose": [
            [
              [ "irma-demo.sidn-pbdf.email.email" ]
            ]
          ]
        }
      ''';

  await irmaBinding.repository.startTestSession(sessionRequest);

  // One screen for both: what is shared, and the card that is received.
  await tester.waitFor(find.byType(DisclosureFlow, skipOffstage: false));
  expect(
    find.textContaining("Do you want to share this data with "),
    findsOneWidget,
  );
  expect(find.text("YOU GET THIS IN RETURN"), findsOneWidget);
  expect(find.text("Demo Login data"), findsWidgets);
  expect(find.text("1234"), findsOneWidget);
  // The staging requestor is not registered with Yivi: "Share anyway", which
  // tapShare confirms.
  expect(find.text("Share anyway"), findsOneWidget);

  await tapShare(tester);

  final successScreenFinder = find.byType(IssuanceSuccessScreen);
  expect(successScreenFinder, findsOneWidget);

  await tester.tapAndSettle(find.text("OK"));

  expect(find.byType(SessionScreen), findsNothing);
}

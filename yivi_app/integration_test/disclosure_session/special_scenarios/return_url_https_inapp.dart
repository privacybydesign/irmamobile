import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/screens/session/session_screen.dart";

import "../../helpers/helpers.dart";
import "../../helpers/issuance_helpers.dart";
import "../../irma_binding.dart";
import "../../util.dart";
import "../disclosure_helpers.dart";

const _returnUrl = "https://example.com/done?inapp=true";

Future<void> returnUrlHttpsInAppTest(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding, {
  required List<String> externalLaunches,
  required List<String> inAppLaunches,
}) async {
  await pumpAndUnlockApp(tester, irmaBinding.repository);

  await issueEmailAddress(tester, irmaBinding);
  await tester.tapAndSettle(find.text("OK"));

  const sessionRequest =
      '''
       {
          "@context": "https://irma.app/ld/request/disclosure/v2",
          "disclose": [
            [
              [ "irma-demo.sidn-pbdf.email.email" ]
            ]
          ],
          "clientReturnUrl": "$_returnUrl"
       }
      ''';

  // Same-device: the browser that started the session is on this phone, so the
  // in-app client return URL is opened here on success.
  await irmaBinding.repository.startTestSession(
    sessionRequest,
    continueOnSecondDevice: false,
  );
  await waitForRequest(tester);

  await tapShare(tester);
  await tester.pumpAndSettle();

  // The done screen first: what was shared, and "Back to {host}" as its
  // button. Nothing opens before the user taps it.
  final back = find.byKey(const Key("ok_button"));
  await tester.waitFor(back);
  expect(
    find.descendant(of: back, matching: find.text("Go back to example.com")),
    findsOneWidget,
  );
  expect(externalLaunches, isEmpty);
  expect(inAppLaunches, isEmpty);
  await tester.tapAndSettle(back);

  expect(inAppLaunches, [_returnUrl]);
  expect(externalLaunches, isEmpty);
  expect(find.byType(SessionScreen), findsNothing);
}

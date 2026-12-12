import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/log_entry.dart";
import "package:yivi_core/src/models/session_state.dart";
import "package:yivi_core/src/screens/session/issuance/issuance_permission.dart";
import "package:yivi_core/src/screens/session/models/session_outcome.dart";
import "package:yivi_core/src/screens/session/result/disclosure_feedback_screen.dart";
import "package:yivi_core/src/screens/session/result/issuance_success_screen.dart";
import "package:yivi_core/src/widgets/bars/bottom_bar_base.dart";
import "package:yivi_core/src/widgets/buttons/close_button.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";
import "package:yivi_core/src/widgets/feedback/dialog.dart";
import "package:yivi_core/src/widgets/layout/legacy_material_bridge.dart";

import "helpers/credential_factory.dart";
import "missing_data_fixtures.dart" show testParty;
import "support/onboarding_v2_harness.dart";

// An iPhone 17 Pro on its side: the notch side's safe area left and right,
// the home indicator below.
const _phone = Size(874, 402);
const _insets = FakeViewPadding(left: 62, right: 62, bottom: 21);

void main() {
  late IrmaRepository repo;

  setUp(() async {
    // The app's bridge to Go says it is ready, also after a test is over.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel("irma.app/irma_mobile_bridge"),
          (_) async => null,
        );
    repo = IrmaRepository(
      client: RecordingBridge(),
      preferences: await freshPreferences(),
    );
  });
  tearDown(() => repo.close());

  Future<void> pump(WidgetTester tester, Widget home) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _phone
      ..padding = _insets;
    addTearDown(tester.view.reset);
    await pumpHome(
      tester,
      repo: repo,
      home: LegacyMaterialBridge(child: home),
    );
    await settle(tester);
    await tester.pumpAndSettle();
  }

  final ticket = testCredential(
    type: "pbdf.pbdf.ticket",
    hash: "ticket",
    name: "Ticket",
    attributes: [stringAttr("seat", "12A")],
  );

  group("issuance permission", () {
    final panel = find.byKey(const Key("issuance_panel"));
    final column = find.byKey(const Key("issuance_scroll_view"));

    testWidgets("the card, the title and the button in the panel, "
        "the values at the right", (tester) async {
      await pump(
        tester,
        IssuancePermission(
          issuedCredentials: [ticket],
          onDismiss: () {},
          onGivePermission: () {},
        ),
      );
      final question = find.byKey(const Key("issuance_title"));
      expect(find.descendant(of: panel, matching: question), findsOneWidget);
      expect(find.descendant(of: column, matching: find.text("12A")), findsOne);
      // No bottom bar: the button is at the bottom of the panel.
      expect(find.byType(BottomBarBase), findsNothing);
      final add = find.byKey(const Key("bottom_bar_primary"));
      expect(find.descendant(of: panel, matching: add), findsOneWidget);
      expect(
        tester.getRect(add).top,
        greaterThan(tester.getRect(question).bottom),
      );
      // No Cancel: the close button declines.
      expect(find.byKey(const Key("bottom_bar_secondary")), findsNothing);
      // The values at most 420 wide.
      expect(
        tester.getRect(find.byKey(const Key("issuance_card_0"))).width,
        lessThanOrEqualTo(420),
      );
      // Close in the corner, beside the column, clear of the rounded corner.
      final close = tester.getRect(find.byType(YiviCloseButton));
      expect(close.right, 874 - 24);
      expect(close.top, 24);
    });

    testWidgets("success: the card and OK at the left, the words at the "
        "right", (tester) async {
      await pump(
        tester,
        IssuanceSuccessScreen(credentials: [ticket], onDismiss: () {}),
      );
      final panel = find.byKey(const Key("result_panel"));
      expect(
        find.descendant(of: panel, matching: find.byType(CredentialCardArt)),
        findsOneWidget,
      );
      final card = tester.getRect(find.byType(CredentialCardArt).first);
      final title = tester.getRect(find.text("Success"));
      expect(title.left, greaterThan(card.right));
      final ok = tester.getRect(find.byKey(const Key("ok_button")));
      expect(ok.right, lessThan(title.left));
      expect(ok.top, greaterThan(card.bottom));
    });
  });

  testWidgets("shared: their logo with the check and Done left, the words "
      "right", (tester) async {
    await pump(
      tester,
      DisclosureFeedbackScreen(
        requestor: testParty("Webshop"),
        isSignatureSession: false,
        // On another device: with Done.
        next: const OtherDevice(),
        shared: [
          SelectableCredentialInstance(
            credentialId: "email",
            hash: "hash-email",
            name: "Email address",
            issuer: testParty("Yivi"),
            format: CredentialFormat.idemix,
            attributes: [stringAttr("email", "s@werk.example")],
            revoked: false,
            revocationSupported: false,
          ),
        ],
        onDismiss: () {},
      ),
    );
    final hero = tester.getRect(find.byKey(const Key("share_done_handover")));
    final check = tester.getRect(find.byKey(const Key("share_done_check")));
    final title = tester.getRect(find.byKey(const Key("share_done_title")));
    final ok = tester.getRect(find.byKey(const Key("ok_button")));
    // The check on the logo, in the left column.
    expect(hero.contains(check.center), isTrue);
    // The words in the right column; the button at the foot of the left
    // one, under the logo.
    expect(title.left, greaterThan(hero.right));
    expect(ok.right, lessThan(title.left));
    expect(ok.top, greaterThan(check.bottom));
  });

  testWidgets("a dialog: wider, its buttons side by side, the first right", (
    tester,
  ) async {
    await pump(
      tester,
      const YiviDialog(
        title: "Share with a party Yivi doesn't know?",
        message: "They get the data on this page.",
        actions: [
          SizedBox(key: Key("safe"), height: 48, child: Text("Don't share")),
          SizedBox(key: Key("risky"), height: 48, child: Text("Share anyway")),
        ],
      ),
    );
    final safe = tester.getRect(find.byKey(const Key("safe")));
    final risky = tester.getRect(find.byKey(const Key("risky")));
    expect(safe.top, risky.top);
    expect(safe.left, greaterThan(risky.right));
  });
}

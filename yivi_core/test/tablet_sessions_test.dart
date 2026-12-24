import "package:flutter_riverpod/misc.dart" show Override;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/screens/session/call_info_screen.dart";
import "package:yivi_core/src/screens/session/issuance/issuance_permission.dart";
import "package:yivi_core/src/screens/session/layout/session_layout.dart";
import "package:yivi_core/src/screens/session/result/issuance_success_screen.dart";
import "package:yivi_core/src/widgets/bars/action_bar.dart";
import "package:yivi_core/src/widgets/layout/legacy_material_bridge.dart";
import "package:yivi_core/src/widgets/sheet/form_sheet_frame.dart";
import "package:yivi_core/src/widgets/sheet/sheet.dart";

import "helpers/credential_factory.dart";
import "support/devices.dart";
import "support/onboarding_v2_harness.dart";
import "support/session_card.dart";

// A 13" iPad held upright: a request's page is one card in the middle.

void main() {
  late IrmaRepository repo;

  setUp(() async {
    repo = IrmaRepository(
      client: RecordingBridge(),
      preferences: await freshPreferences(),
    );
  });
  tearDown(() => repo.close());

  Future<void> pump(
    WidgetTester tester,
    Size size,
    Widget home, {
    List<Override> overrides = const [],
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await pumpHome(
      tester,
      repo: repo,
      overrides: overrides,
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
    Widget screen() => IssuancePermission(
      issuedCredentials: [ticket],
      onDismiss: () {},
      onGivePermission: () {},
    );

    testWidgets("tablet: one card in the middle, the values under the "
        "title, the button inside the card", (tester) async {
      await pump(tester, ipadPro13, screen());

      expect(find.byType(SidewaysLayout), findsNothing);
      final card = expectSessionCard(
        tester,
        ipadPro13,
        button: find.byKey(const Key("bottom_bar_primary")),
      );
      final question = tester.getRect(find.byKey(const Key("issuance_title")));
      final values = tester.getRect(find.byKey(const Key("issuance_card_0")));
      final add = tester.getRect(find.byKey(const Key("bottom_bar_primary")));
      final middle = ipadPro13.width / 2;
      expect(values.top, greaterThan(question.bottom));
      expect(values.left, greaterThanOrEqualTo(card.left));
      expect(values.right, lessThanOrEqualTo(card.right));
      expect(values.center.dx, closeTo(middle, 1));
      // The way on at the card's foot, in the middle; no bar at the bottom
      // of the screen and no Cancel (the close button declines).
      expect(add.center.dx, closeTo(middle, 1));
      expect(add.top, greaterThan(values.bottom));
      expect(find.byType(ActionBar), findsNothing);
      expect(find.byKey(const Key("bottom_bar_secondary")), findsNothing);
    });

    testWidgets("phone: one column, the button in the bottom bar", (
      tester,
    ) async {
      await pump(tester, iphone14, screen());

      expect(find.byType(SidewaysLayout), findsNothing);
      final question = tester.getRect(find.byKey(const Key("issuance_title")));
      final values = tester.getRect(find.byKey(const Key("issuance_card_0")));
      expect(values.top, greaterThan(question.bottom));
    });
  });

  // The call is a result screen too ([SessionResult]).
  for (final (name, screen, button) in [
    (
      "the call",
      const CallInfoScreen(otherParty: "Gemeente", address: "+31201234567"),
      find.byKey(const Key("bottom_bar_primary")),
    ),
    (
      "a result",
      IssuanceSuccessScreen(credentials: [ticket], onDismiss: () {}),
      find.byKey(const Key("ok_button")),
    ),
  ]) {
    testWidgets("$name, tablet: one card in the middle, the words under "
        "the picture, the button inside the card", (tester) async {
      await pump(tester, ipadPro13, screen);

      expect(find.byType(SidewaysLayout), findsNothing);
      expect(find.byKey(const Key("result_panel")), findsNothing);
      final card = expectSessionCard(tester, ipadPro13, button: button);
      // As high as its content: well shorter than the window.
      expect(card.height, lessThan(ipadPro13.height - 200));
      expect(find.byType(ActionBar), findsNothing);
    });
  }

  testWidgets("a Yivi sheet is a centred dialog on tablet", (tester) async {
    await pump(
      tester,
      ipadPro13,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showTitledSheet(
                context: context,
                titleKey: "share.pick.title",
                child: const SizedBox(height: 200, child: Text("options")),
              ),
              child: const Text("open"),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text("open"));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsNothing);
    final options = tester.getRect(find.text("options"));
    // The app's sheet of 572 on a tablet.
    final width = FormSheetFrame.sheetWidth(ipadPro13.width);
    expect(width, 572);
    expect(options.left, greaterThan((ipadPro13.width - width) / 2 - 1));
    expect(options.right, lessThan((ipadPro13.width + width) / 2 + 1));
  });
}

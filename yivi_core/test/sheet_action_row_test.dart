import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/widgets/buttons/pill_buttons.dart";
import "package:yivi_core/src/widgets/sheet/sheet_actions.dart";

import "support/devices.dart";
import "support/pump_translated.dart";
import "support/test_app.dart";

Widget _wrap(Widget child) => testApp(
  Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

void main() {
  group("SheetActionRow", () {
    // A phone held upright: sideways the row puts its button at the right
    // (see the landscape tests).
    setUp(() {
      final view =
          TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
      view
        ..physicalSize = iphone14
        ..devicePixelRatio = 1;
    });
    tearDown(
      () => TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
        ..resetPhysicalSize()
        ..resetDevicePixelRatio(),
    );

    testWidgets("two buttons are equally wide and equally tall", (
      tester,
    ) async {
      var cancelled = 0, added = 0;
      await pumpTranslated(
        tester,
        _wrap(
          SheetActionRow(
            secondaryLabel: "Cancel",
            onSecondary: () => cancelled++,
            primaryLabel: "Add",
            onPrimary: () => added++,
          ),
        ),
      );
      final secondary = tester.getSize(find.byType(PillButton));
      final primary = tester.getSize(find.byType(PrimaryPillButton));
      expect(secondary.width, primary.width);
      expect(secondary.height, SheetActionRow.height);
      expect(primary.height, SheetActionRow.height);

      await tester.tap(find.byType(PillButton));
      await tester.tap(find.byType(PrimaryPillButton));
      expect((cancelled, added), (1, 1));
    });

    testWidgets("a label too long for one line shows its short label; one "
        "that fits shows itself", (tester) async {
      await pumpTranslated(
        tester,
        _wrap(
          const SheetActionRow(
            primaryLabel:
                "Ga terug naar Gemeente Groot-Ammers-Nieuwpoort-Liesveld",
            primaryShortLabel: "Ga terug naar het verzoek",
          ),
        ),
      );
      expect(find.text("Ga terug naar het verzoek"), findsOneWidget);
      expect(find.textContaining("Liesveld"), findsNothing);

      await pumpTranslated(
        tester,
        _wrap(
          const SheetActionRow(
            primaryLabel: "Ga terug naar Yivi",
            primaryShortLabel: "Ga terug naar het verzoek",
          ),
        ),
      );
      expect(find.text("Ga terug naar Yivi"), findsOneWidget);
    });

    testWidgets("a label that wraps makes both taller, not one", (
      tester,
    ) async {
      await pumpTranslated(
        tester,
        _wrap(
          SheetActionRow(
            secondaryLabel: "Cancel",
            onSecondary: () {},
            primaryLabel: "Add Personal data to my Yivi-app",
            onPrimary: () {},
          ),
        ),
      );
      final secondary = tester.getSize(find.byType(PillButton));
      final primary = tester.getSize(find.byType(PrimaryPillButton));
      expect(primary.height, greaterThan(SheetActionRow.height));
      expect(secondary.height, primary.height);
    });

    testWidgets("a single button takes the whole width", (tester) async {
      await pumpTranslated(
        tester,
        _wrap(SheetActionRow(primaryLabel: "Back", onPrimary: () {})),
      );
      // 400 wide test screen, 16 padding on both sides.
      expect(
        tester.getSize(find.byType(PrimaryPillButton)).width,
        tester.view.physicalSize.width / tester.view.devicePixelRatio - 32,
      );
    });
  });
}

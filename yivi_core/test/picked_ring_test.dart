import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/theme/yivi_palette.dart";
import "package:yivi_core/src/widgets/surfaces/pick_mark.dart";
import "package:yivi_core/src/widgets/surfaces/picked_ring.dart";

import "support/pump_translated.dart";
import "support/test_app.dart";

void main() {
  Future<void> pump(WidgetTester tester, Widget child) =>
      pumpTranslated(tester, testApp(Center(child: child)));

  testWidgets("the ring: 2 of red, 3 off what it marks, following its "
      "corners, without taking room", (tester) async {
    for (final selected in [true, false]) {
      await pump(
        tester,
        PickedRing(
          selected: selected,
          radius: BorderRadius.circular(12),
          child: const SizedBox(width: 100, height: 60),
        ),
      );
      final ring = find.byType(PickedRing);
      expect(tester.getSize(ring), const Size(100, 60));
      const at = Rect.fromLTWH(0, 0, 100, 60);
      RRect out(double by) => RRect.fromRectAndRadius(
        at.inflate(by),
        const Radius.circular(12) + Radius.circular(by),
      );
      expect(
        ring,
        paints..drrect(
          outer: out(5),
          inner: out(3),
          color: selected ? YiviPalette.light.primary : Colors.transparent,
        ),
      );
    }
  });

  testWidgets("the mark: a radio, or a round checkbox with a tick", (
    tester,
  ) async {
    BoxDecoration look() =>
        tester
                .widget<Container>(
                  find.descendant(
                    of: find.byType(PickMark),
                    matching: find.byType(Container),
                  ),
                )
                .decoration!
            as BoxDecoration;
    const palette = YiviPalette.light;

    await pump(tester, const PickMark(selected: true));
    expect(tester.getSize(find.byType(PickMark)), const Size(22, 22));
    expect(look().border, Border.all(color: palette.link, width: 6.5));
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    await pump(tester, const PickMark(selected: false));
    expect(look().border, Border.all(color: palette.faint, width: 1.5));

    await pump(tester, const PickMark(selected: true, tick: true));
    expect(look().color, palette.link);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await pump(tester, const PickMark(selected: false, tick: true));
    expect(look().border, Border.all(color: palette.faint, width: 1.5));
  });
}

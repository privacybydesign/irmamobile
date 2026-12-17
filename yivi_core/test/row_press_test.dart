import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/widgets/surfaces/row_highlight.dart";

void main() {
  Color fill(WidgetTester tester) => tester
      .widget<ColoredBox>(
        find.descendant(
          of: find.byType(RowPress),
          matching: find.byType(ColoredBox),
        ),
      )
      .color;

  testWidgets("a row is grey at once, 40 ms after the finger comes down, "
      "and fades out when it lifts", (tester) async {
    var taps = 0;
    final lit = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(highlightColor: const Color(0x2E000000)),
        // In a list, where a tap has to be told from a scroll first.
        home: ListView(
          children: [
            RowPress(
              onTap: () => taps++,
              onHighlightChanged: lit.add,
              child: const SizedBox(height: 60),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    expect(fill(tester).a, 0);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(RowPress)),
    );
    await tester.pump(const Duration(milliseconds: 30));
    expect(fill(tester).a, 0);
    await tester.pump(const Duration(milliseconds: 15));
    // All of it, no fade in.
    expect(fill(tester), const Color(0x2E000000));
    expect(lit, [true]);
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(fill(tester).a, inExclusiveRange(0, 0x2E / 255));
    await tester.pumpAndSettle();
    expect(fill(tester).a, 0);
    expect(lit, [true, false]);
    expect(taps, 1);
  });

  testWidgets("a quick tap still flashes; a touch that moves away does not "
      "tap", (tester) async {
    var taps = 0;
    final lit = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: ListView(
          children: [
            RowPress(
              onTap: () => taps++,
              onHighlightChanged: lit.add,
              child: const SizedBox(height: 60),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    await tester.tap(find.byType(RowPress));
    await tester.pumpAndSettle();
    expect(lit, [true, false]);
    expect(taps, 1);

    lit.clear();
    await tester.drag(find.byType(RowPress), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(lit.where((l) => l).length, lit.where((l) => !l).length);

    // Back to the top, where the row is.
    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();

    // Held a moment, then scrolled: lit, and dark again as it moves away.
    lit.clear();
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(RowPress)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(lit, [true]);
    await gesture.moveBy(const Offset(0, -60));
    await tester.pump();
    expect(lit, [true, false]);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(lit, [true, false]);
    expect(taps, 1);
  });

  testWidgets("without a tap it is only its child", (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: RowPress(onTap: null, child: SizedBox(height: 60)),
      ),
    );
    expect(
      find.descendant(
        of: find.byType(RowPress),
        matching: find.byType(GestureDetector),
      ),
      findsNothing,
    );
  });
}

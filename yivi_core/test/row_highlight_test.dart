import "package:flutter/gestures.dart" show kPressTimeout;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/widgets/surfaces/inset_group.dart";
import "package:yivi_core/src/widgets/surfaces/list_row.dart";
import "package:yivi_core/src/widgets/surfaces/row_highlight.dart";

import "support/row_lines.dart";

void main() {
  Future<void> pumpGroup(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: InsetGroup(
          children: [
            for (final name in ["One", "Two", "Three", "Four"])
              ListRow(title: name, onTap: () {}),
          ],
        ),
      ),
    ),
  );

  testWidgets("a pressed row hides the lines next to it, a released one "
      "shows them again", (tester) async {
    await pumpGroup(tester);
    expect(lineOpacities(tester), [1, 1, 1]);

    final press = await tester.startGesture(tester.getCenter(find.text("Two")));
    await tester.pump(kPressTimeout);
    await tester.pump(RowHighlight.fade);
    // The lines above and below "Two"; the one under "Three" stays.
    expect(lineOpacities(tester), [0, 0, 1]);

    await press.up();
    await tester.pumpAndSettle();
    expect(lineOpacities(tester), [1, 1, 1]);
  });

  testWidgets("the first row hides only the line below it", (tester) async {
    await pumpGroup(tester);

    final press = await tester.startGesture(tester.getCenter(find.text("One")));
    await tester.pump(kPressTimeout);
    expect(lineOpacities(tester), [0, 1, 1]);

    // A press that turns into a drag puts the highlight out: the line
    // comes back.
    await press.moveBy(const Offset(0, 60));
    await tester.pump();
    await press.cancel();
    await tester.pumpAndSettle();
    expect(lineOpacities(tester), [1, 1, 1]);
  });
}

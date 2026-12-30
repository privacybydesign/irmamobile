import "dart:ui" show CheckedState;

import "package:flutter/semantics.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/screens/more/widgets/radio_tiles_card.dart";

import "support/test_app.dart";

// One of several options: a screen reader lands on the option itself and
// hears whether it is the chosen one, as with a radio button.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    "an option says whether it is the chosen one, and can be picked",
    (tester) async {
      final handle = tester.ensureSemantics();
      int? picked;
      await tester.pumpWidget(
        testApp(
          Scaffold(
            body: RadioTilesCard(
              options: const ["Light", "Dark"],
              defaultSelectedIndex: 0,
              onChanged: (i) => picked = i,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      SemanticsData of(String label) =>
          tester.getSemantics(find.bySemanticsLabel(label)).getSemanticsData();

      expect(of("Light").flagsCollection.isChecked, CheckedState.isTrue);
      expect(of("Dark").flagsCollection.isChecked, CheckedState.isFalse);
      for (final label in ["Light", "Dark"]) {
        expect(of(label).flagsCollection.isInMutuallyExclusiveGroup, isTrue);
        expect(of(label).hasAction(SemanticsAction.tap), isTrue);
      }

      tester.semantics.tap(find.semantics.byLabel("Dark"));
      await tester.pumpAndSettle();
      expect(picked, 1);
      expect(of("Dark").flagsCollection.isChecked, CheckedState.isTrue);
      expect(of("Light").flagsCollection.isChecked, CheckedState.isFalse);
      handle.dispose();
    },
  );
}

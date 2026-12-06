import "dart:convert";
import "dart:io";

import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/theme/yivi_palette.dart";
import "package:yivi_core/src/widgets/surfaces/inset_group.dart";
import "package:yivi_core/src/widgets/surfaces/list_row.dart";
import "package:yivi_core/src/widgets/text/section_header.dart";

import "support/pump_translated.dart";
import "support/test_app.dart";

void main() {
  for (final brightness in Brightness.values) {
    testWidgets("a section heading: as written, the palette's style, a header "
        "(${brightness.name})", (tester) async {
      final handle = tester.ensureSemantics();
      await pumpTranslated(
        tester,
        testApp(
          const Scaffold(body: SectionHeader("Good to know")),
          brightness: brightness,
        ),
      );
      final text = tester.widget<Text>(find.text("Good to know"));
      final palette = YiviPalette.forBrightness(brightness);
      expect(text.style, palette.sectionHeader);
      expect(text.style?.color, palette.secondaryText);
      expect(find.text("GOOD TO KNOW"), findsNothing);
      expect(
        tester.getSemantics(find.text("Good to know")),
        isSemantics(isHeader: true, label: "Good to know"),
      );
      handle.dispose();
    });
  }

  // The heading starts where the text in the group's rows starts, 32 below
  // what is above it and 6 above its own group.
  for (final fullWidth in [false, true]) {
    testWidgets("a group's heading lines up with its rows, 6 above the group"
        "${fullWidth ? " (a band)" : ""}", (tester) async {
      await pumpTranslated(
        tester,
        testApp(
          Scaffold(
            body: Padding(
              padding: EdgeInsets.symmetric(horizontal: fullWidth ? 0 : 16),
              child: Column(
                children: [
                  const SizedBox(key: Key("above"), height: 40),
                  InsetGroup(
                    key: const Key("group"),
                    header: "Other",
                    fullWidth: fullWidth,
                    children: const [ListRow(title: "Language")],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final head = tester.getRect(find.text("Other"));
      final row = tester.getRect(find.text("Language"));
      final group = tester.getRect(
        find
            .descendant(
              of: find.byKey(const Key("group")),
              matching: find.byType(Material),
            )
            .first,
      );
      final above = tester.getRect(find.byKey(const Key("above")));
      expect(head.left, row.left);
      expect(head.left - group.left, ListRow.side);
      expect(group.top - head.bottom, 6);
      expect(head.top - above.bottom, 32);
    });
  }

  // The headings come from the translations as they are shown: nothing
  // turns them into capitals, so no translation is written in capitals
  // either (abbreviations such as "SD-JWT VC" aside).
  test("no translation is written in capitals", () {
    final caps = RegExp(r"^[^a-z]*[A-Z]{2,}[^a-z]* [^a-z]*[A-Z]{2,}[^a-z]*$");
    for (final lang in ["en", "nl", "de", "fr"]) {
      final found = <String>[];
      void walk(Object? v) {
        if (v is Map) v.values.forEach(walk);
        if (v is String && caps.hasMatch(v) && !v.contains("JWT")) {
          found.add(v);
        }
      }

      walk(jsonDecode(File("assets/locales/$lang.json").readAsStringSync()));
      expect(found, isEmpty, reason: lang);
    }
  });
}

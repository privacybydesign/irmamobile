import "dart:convert";
import "dart:io";

import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/theme/yivi_palette.dart";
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
      expect(find.text("GOOD TO KNOW"), findsNothing);
      expect(
        tester.getSemantics(find.text("Good to know")),
        isSemantics(isHeader: true, label: "Good to know"),
      );
      handle.dispose();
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

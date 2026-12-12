import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_words.dart";

import "support/test_app.dart";

/// "Another card of this type", in each of the app's languages, at the
/// start of a link and in the middle of a sentence.
void main() {
  Future<List<String>> another(
    WidgetTester tester,
    Locale locale,
    List<String> names,
  ) async {
    late BuildContext context;
    await pumpTestApp(
      tester,
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
      locale: locale,
    );
    return [
      for (final name in names) ...[
        anotherOf(context, name),
        anotherOf(context, name, midSentence: true),
      ],
    ];
  }

  const names = ["E-mailadres", "ID card", "Identiteitskaart", "Foo"];

  testWidgets("English", (tester) async {
    expect(await another(tester, const Locale("en", "US"), names), [
      "another e-mailadres",
      "another e-mailadres",
      "another ID card",
      "another ID card",
      "another identiteitskaart",
      "another identiteitskaart",
      "another foo",
      "another foo",
    ]);
  });

  testWidgets("Dutch guesses de or het", (tester) async {
    expect(await another(tester, const Locale("nl", "NL"), names), [
      "Ander e-mailadres",
      "ander e-mailadres",
      "Ander(e) ID card",
      "ander(e) ID card",
      "Andere identiteitskaart",
      "andere identiteitskaart",
      "Ander(e) foo",
      "ander(e) foo",
    ]);
  });

  testWidgets("German", (tester) async {
    expect(await another(tester, const Locale("de", "DE"), names), [
      "Andere Karte „E-mailadres“",
      "Andere Karte „E-mailadres“",
      "Andere Karte „ID card“",
      "Andere Karte „ID card“",
      "Andere Karte „Identiteitskaart“",
      "Andere Karte „Identiteitskaart“",
      "Andere Karte „Foo“",
      "Andere Karte „Foo“",
    ]);
  });

  testWidgets("French", (tester) async {
    expect(await another(tester, const Locale("fr", "FR"), names), [
      "une autre carte « E-mailadres »",
      "une autre carte « E-mailadres »",
      "une autre carte « ID card »",
      "une autre carte « ID card »",
      "une autre carte « Identiteitskaart »",
      "une autre carte « Identiteitskaart »",
      "une autre carte « Foo »",
      "une autre carte « Foo »",
    ]);
  });
}

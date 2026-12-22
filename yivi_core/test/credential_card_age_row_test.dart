import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/schemaless/schemaless_events.dart"
    as schemaless;
import "package:yivi_core/src/widgets/credential_card/models/credential_card_status.dart";
import "package:yivi_core/src/widgets/credential_card/yivi_credential_card.dart";
import "package:yivi_core/src/widgets/credential_card/yivi_credential_card_attribute_list.dart";

import "helpers/document_flow_test_app.dart";

// WCAG 1.4.3 AA for normal text.
const _minTextContrast = 4.5;

// Added to both luminances in the WCAG contrast ratio.
const _luminanceOffset = 0.05;

double _contrast(Color a, Color b) {
  final [lighter, darker] = [a, b].map((c) => c.computeLuminance()).toList()
    ..sort((x, y) => y.compareTo(x));
  return (lighter + _luminanceOffset) / (darker + _luminanceOffset);
}

enum _Answer { yes, no }

schemaless.Attribute _text(String claim, String name, String value) =>
    schemaless.Attribute(
      claimPath: [claim],
      displayName: name,
      value: schemaless.AttributeValue(
        type: schemaless.AttributeType.string,
        string: value,
      ),
    );

schemaless.Attribute _age(int age, _Answer answer) => schemaless.Attribute(
  claimPath: ["over$age"],
  displayName: "Over $age",
  value: schemaless.AttributeValue(
    type: schemaless.AttributeType.string,
    string: answer.name,
  ),
);

Future<void> _pump(WidgetTester tester, Widget child) => pumpDocumentFlow(
  tester,
  Scaffold(body: SingleChildScrollView(child: child)),
);

Future<void> _pumpList(
  WidgetTester tester,
  List<schemaless.Attribute> attributes, {
  AgeDisplay ageDisplay = AgeDisplay.collapsed,
  List<schemaless.Attribute>? compareTo,
  String? credentialId,
  bool disclosure = false,
}) async {
  await _pump(
    tester,
    YiviCredentialCardAttributeList(
      attributes,
      ageDisplay: ageDisplay,
      compareTo: compareTo,
      credentialId: credentialId,
      disclosure: disclosure,
      namespaced: credentialId != null,
    ),
  );
}

final _mixedAges = [
  _age(12, .yes),
  _age(16, .yes),
  _age(18, .yes),
  _age(21, .yes),
  _age(65, .no),
  _age(75, .no),
];

void main() {
  testWidgets("the highest age that is true and the lowest that is false", (
    tester,
  ) async {
    await _pumpList(tester, _mixedAges);

    expect(find.text("Age"), findsOneWidget);
    expect(find.text("21 or older, not older than 65"), findsOneWidget);
    // The 18 attribute is part of the row, not a row of its own.
    expect(find.text("Over 18"), findsNothing);
    expect(find.text("Show all ages"), findsOneWidget);
  });

  testWidgets("only true ages give the highest, only false the lowest", (
    tester,
  ) async {
    await _pumpList(tester, [_age(12, .yes), _age(18, .yes)]);
    expect(find.text("18 or older"), findsOneWidget);

    await _pumpList(tester, [_age(18, .no), _age(21, .no)]);
    expect(find.text("Not older than 18"), findsOneWidget);
  });

  testWidgets("boolean values count the same as yes and no", (tester) async {
    schemaless.Attribute boolAge(int age, _Answer answer) =>
        schemaless.Attribute(
          claimPath: ["over$age"],
          displayName: "Over $age",
          value: schemaless.AttributeValue(
            type: schemaless.AttributeType.boolean,
            boolValue: answer == .yes,
          ),
        );

    await _pumpList(tester, [boolAge(18, .yes), boolAge(21, .no)]);

    expect(find.text("18 or older, not older than 21"), findsOneWidget);
  });

  testWidgets("Show all ages adds one chip per age under the summary, in "
      "order", (tester) async {
    await _pumpList(tester, _mixedAges);

    await tester.tap(find.text("Show all ages"));
    await tester.pumpAndSettle();

    for (final label in ["✓ 12", "✓ 16", "✓ 18", "✓ 21", "– 65", "– 75"]) {
      expect(find.text(label), findsOneWidget);
    }
    // The summary stays, and a label says what the chips are about.
    expect(find.text("21 or older, not older than 65"), findsOneWidget);
    expect(find.text("At least"), findsOneWidget);
    expect(
      tester.getTopLeft(find.text("✓ 12")).dx,
      lessThan(tester.getTopLeft(find.text("✓ 16")).dx),
    );

    await tester.tap(find.text("Hide ages"));
    await tester.pumpAndSettle();
    expect(find.text("✓ 12"), findsNothing);
    expect(find.text("21 or older, not older than 65"), findsOneWidget);
  });

  testWidgets("a chip says in words whether the holder is over that age", (
    tester,
  ) async {
    await _pumpList(tester, _mixedAges);
    await tester.tap(find.text("Show all ages"));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel("21 or older: yes"), findsOneWidget);
    expect(find.bySemanticsLabel("65 or older: no"), findsOneWidget);
  });

  testWidgets("chip text is legible on the chip surface", (tester) async {
    await _pumpList(tester, _mixedAges);
    await tester.tap(find.text("Show all ages"));
    await tester.pumpAndSettle();

    for (final label in ["✓ 21", "– 65"]) {
      final text = tester.widget<Text>(find.text(label));
      final chip = tester
          .element(find.text(label))
          .findAncestorWidgetOfExactType<Container>()!;
      final surface = (chip.decoration! as BoxDecoration).color!;

      expect(
        _contrast(text.style!.color!, surface),
        greaterThanOrEqualTo(_minTextContrast),
        reason: label,
      );
    }
  });

  testWidgets("the toggle tells assistive technology whether it is open", (
    tester,
  ) async {
    await _pumpList(tester, _mixedAges);

    expect(
      tester.getSemantics(find.text("Show all ages")),
      matchesSemantics(
        isButton: true,
        hasExpandedState: true,
        isExpanded: false,
        hasTapAction: true,
        isFocusable: true,
        hasFocusAction: true,
        label: "Show all ages",
      ),
    );

    await tester.tap(find.text("Show all ages"));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text("Hide ages")),
      matchesSemantics(
        isButton: true,
        hasExpandedState: true,
        isExpanded: true,
        hasTapAction: true,
        isFocusable: true,
        hasFocusAction: true,
        label: "Hide ages",
      ),
    );
  });

  testWidgets("a single age has nothing to expand into", (tester) async {
    await _pumpList(tester, [_age(18, .yes)]);

    expect(find.text("18 or older"), findsOneWidget);
    expect(find.text("Show all ages"), findsNothing);
  });

  testWidgets("the row sits where the first age was, among other attributes", (
    tester,
  ) async {
    await _pumpList(tester, [
      _text("name", "Name", "Anna"),
      _age(18, .yes),
      _text("city", "City", "Utrecht"),
      _age(21, .no),
    ]);

    final name = tester.getTopLeft(find.text("Name")).dy;
    final age = tester.getTopLeft(find.text("Age")).dy;
    final city = tester.getTopLeft(find.text("City")).dy;
    expect(name, lessThan(age));
    expect(age, lessThan(city));
    expect(find.text("18 or older, not older than 21"), findsOneWidget);
  });

  testWidgets("per attribute is the default: one row per age", (tester) async {
    await _pumpList(tester, _mixedAges, ageDisplay: AgeDisplay.perAttribute);

    expect(find.text("Over 18"), findsOneWidget);
    expect(find.text("Over 75"), findsOneWidget);
    expect(find.text("Age"), findsNothing);
  });

  testWidgets("a comparison against another credential keeps every row", (
    tester,
  ) async {
    await _pumpList(tester, _mixedAges, compareTo: _mixedAges);

    expect(find.text("Over 18"), findsOneWidget);
    expect(find.text("Age"), findsNothing);
  });

  testWidgets("a credential card shows one age row", (tester) async {
    await _pump(
      tester,
      YiviCredentialCard(
        credentialName: "Personal data",
        issuerName: "Issuer",
        attributes: _mixedAges,
        status: CredentialCardStatus(
          revoked: false,
          batchInstanceCountsRemaining: const {},
        ),
        compact: false,
        hideFooter: true,
      ),
    );

    expect(find.text("21 or older, not older than 65"), findsOneWidget);
    expect(find.text("Over 18"), findsNothing);
  });

  testWidgets("ages inside a group fold into a row of that group", (
    tester,
  ) async {
    schemaless.Attribute nested(
      List<dynamic> path,
      String name,
      String value,
    ) => schemaless.Attribute(
      claimPath: path,
      displayName: name,
      value: schemaless.AttributeValue(
        type: schemaless.AttributeType.string,
        string: value,
      ),
    );

    await _pumpList(tester, [
      _text("name", "Name", "Anna"),
      nested(["age_equal_or_over", "over18"], "Over 18", "yes"),
      nested(["age_equal_or_over", "over65"], "Over 65", "no"),
    ]);

    expect(find.text("18 or older, not older than 65"), findsOneWidget);
    expect(find.text("Over 18"), findsNothing);
  });

  group("proof of age (age_over_NN)", () {
    schemaless.Attribute ageOver(int age, bool over) => schemaless.Attribute(
      claimPath: ["eu.europa.ec.av.1", "age_over_$age"],
      displayName: "Age over $age",
      value: schemaless.AttributeValue(
        type: schemaless.AttributeType.boolean,
        boolValue: over,
      ),
    );

    testWidgets("shows only the highest age reached", (tester) async {
      await _pumpList(tester, [
        ageOver(13, true),
        ageOver(18, true),
        ageOver(21, true),
        ageOver(65, false),
        ageOver(67, false),
      ], credentialId: "eu.europa.ec.av.1");

      expect(find.text("Age"), findsOneWidget);
      expect(find.text("21 or older"), findsOneWidget);
      expect(
        find.textContaining("not older", findRichText: true),
        findsNothing,
      );
      expect(find.text("Show all ages"), findsNothing);
      expect(find.text("Age over 18"), findsNothing);
    });

    testWidgets("shows the lowest age not reached when none is", (
      tester,
    ) async {
      await _pumpList(tester, [
        ageOver(18, false),
        ageOver(13, false),
      ], credentialId: "eu.europa.ec.av.1");

      expect(find.text("Not older than 13"), findsOneWidget);
    });

    testWidgets("a comparison keeps every age on its own row", (tester) async {
      final ages = [ageOver(18, true), ageOver(21, false)];
      await _pumpList(
        tester,
        ages,
        compareTo: ages,
        credentialId: "eu.europa.ec.av.1",
      );

      expect(find.text("Age over 18"), findsOneWidget);
      expect(find.text("Age over 21"), findsOneWidget);
    });

    testWidgets("sharing shows every age that is shared", (tester) async {
      await _pumpList(
        tester,
        [ageOver(18, true), ageOver(65, false)],
        credentialId: "eu.europa.ec.av.1",
        disclosure: true,
      );

      expect(find.text("Age over 18"), findsOneWidget);
      expect(find.text("Age over 65"), findsOneWidget);
    });

    testWidgets("IRMA ages keep their own row", (tester) async {
      await _pumpList(tester, _mixedAges);
      expect(find.text("21 or older, not older than 65"), findsOneWidget);
    });
  });
}

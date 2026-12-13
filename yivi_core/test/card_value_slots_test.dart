import "package:flutter_svg/flutter_svg.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/credential_store.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/card_art_support.dart";
import "package:yivi_core/src/widgets/credential_card/credential_type_thumbnail.dart";

import "helpers/credential_factory.dart";
import "support/ids.dart";

// The card of a type the user is about to add shows each value as an empty
// slot with a dashed edge, worked out from the template alone.

/// The x and width of each slot (a dashed rect) in [svg].
List<({double x, double width})> _slots(String svg) => [
  for (final m in RegExp(
    r'<rect x="([\d.\-]+)" y="[\d.\-]+" width="([\d.]+)"[^>]*stroke-dasharray',
  ).allMatches(svg))
    (x: double.parse(m[1]!), width: double.parse(m[2]!)),
];

void main() {
  group("drawValueSlots", () {
    test("a text of values: a dashed slot per value, in its colour", () {
      const template =
          '<svg><text x="62" y="47.5" font-size="16" fill="#FFFFFF">'
          "<tspan>{{firstName}}</tspan> <tspan>{{lastName}}</tspan></text>"
          "</svg>";
      final values = {
        "firstName": valueSlotMark("firstName"),
        "lastName": valueSlotMark("lastName"),
      };
      final out = drawValueSlots(fillSvgTemplate(template, values));
      final slots = _slots(out);
      expect(slots, hasLength(2));
      expect(slots.first.x, 62);
      // Side by side, with a gap.
      expect(slots[1].x, greaterThan(slots[0].x + slots[0].width));
      expect(out, contains('stroke="#FFFFFF"'));
      expect(out, contains('stroke-dasharray="3.2 2.6"'));
      expect(out, isNot(contains("<text")));
      expect(out, isNot(contains("")));
      // A line without labels stays short: at most six times the size.
      final end = slots.last.x + slots.last.width;
      expect(end - 62, lessThanOrEqualTo(16 * 6 + 16 * 0.35 + 0.01));
    });

    test("a labelled value: about as long as its label", () {
      const template =
          '<svg><text x="20" y="164" font-size="10.5" fill="#FFE2CF">'
          "{{label.gender}}</text>"
          '<text x="20" y="182" font-size="14.5" fill="#FFFFFF">{{gender}}'
          "</text></svg>";
      final values = {
        "label.gender": "Geslacht",
        "gender": valueSlotMark("gender"),
      };
      final out = drawValueSlots(
        fillSvgTemplate(template, values),
        labels: valueSlotLabels(template, values),
      );
      expect(out, contains("Geslacht"));
      final label = 8 * 10.5 * 0.55;
      final slot = _slots(out).single;
      expect(slot.width, inInclusiveRange(label * 0.7 - 0.01, label + 0.01));
    });

    test("text-anchor end: the slot ends at x", () {
      const template =
          '<svg><text x="300" y="40" font-size="10" text-anchor="end" '
          'fill="#000000">{{number}}</text></svg>';
      final out = drawValueSlots(
        fillSvgTemplate(template, {"number": valueSlotMark("number")}),
      );
      final slot = _slots(out).single;
      expect(slot.x + slot.width, closeTo(300, 0.02));
    });

    test("a mark in a text with other words: the words stay", () {
      const template =
          '<svg><text x="0" y="10" fill="#000">Nr. {{number}}</text></svg>';
      final out = drawValueSlots(
        fillSvgTemplate(template, {"number": valueSlotMark("number")}),
      );
      expect(out, contains(">Nr. </text>"));
      expect(_slots(out), isEmpty);
    });

    test("a photo: a dashed block in its place", () {
      const template =
          '<svg><image href="{{photo}}" x="20" y="72" width="66" '
          'height="84"/></svg>';
      final out = drawValueSlots(
        fillSvgTemplate(template, {"photo": valueSlotMark("photo")}),
      );
      expect(out, isNot(contains("<image")));
      expect(
        out,
        contains('<rect x="20" y="72" width="66" height="84" rx="6"'),
      );
      expect(out, contains("stroke-dasharray"));
    });

    test("a template without marks is left as it is", () {
      const svg = '<svg><text fill="#000">Jan</text></svg>';
      expect(drawValueSlots(svg), svg);
    });
  });

  testWidgets("CredentialTypeCard: labels and dashed slots, no values", (
    tester,
  ) async {
    final type = CredentialDescriptor(
      credentialId: pbdfPersonalData,
      name: "Persoonsgegevens",
      issuer: TrustedParty(
        id: "gemeente",
        name: "Gemeente",
        url: null,
        parent: null,
        verified: true,
      ),
      category: null,
      attributes: [
        for (final id in [
          "fullname",
          "dateofbirth",
          "gender",
          "cityofbirth",
          "nationality",
        ])
          stringAttr(id, null),
      ],
      issueURL: null,
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: CredentialTypeCard(descriptor: type, width: 312)),
      ),
    );
    final picture = tester.widget<SvgPicture>(find.byType(SvgPicture));
    final svg = (picture.bytesLoader as SvgStringLoader).provideSvg(null);
    // The labels, under which the slots are.
    expect(svg, contains(">dateofbirth</text>"));
    expect(_slots(svg), hasLength(5));
    expect(svg, isNot(contains("")));
    expect(svg, isNot(contains("{{")));
  });
}

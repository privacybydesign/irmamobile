import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/card_art_support.dart";

// A card's hidden values become a smear; the real value never goes into the
// picture.

void main() {
  group("obscureHiddenValues", () {
    test("a value in a text: a faint smear in the text's colour", () {
      final svg = fillSvgTemplate(
        '<svg><text x="20" y="40" font-size="20" fill="#FFFFFF">'
        "<tspan>{{street}}</tspan> <tspan>{{houseNumber}}</tspan></text></svg>",
        {"street": "Meander", "houseNumber": hiddenValueMark("501")},
      );
      final out = obscureHiddenValues(svg);
      expect(out, contains("Meander"));
      expect(out, isNot(contains("501")));
      expect(out, contains('stroke="#FFFFFF"'));
      expect(out, contains('stroke-width="16.0"'));
      // At least four letters long, whatever the value's length.
      expect(out, contains(">oooo</tspan>"));
      expect(out, isNot(contains("\uE000")));
    });

    test("a photo: a faint block in its place", () {
      final svg = fillSvgTemplate(
        '<svg><image href="{{photo}}" x="20" y="72" width="66" height="84"/>'
        "</svg>",
        {"photo": hiddenValueMark("data:image/png;base64,AAAA")},
      );
      final out = obscureHiddenValues(svg);
      expect(out, isNot(contains("<image")));
      expect(out, isNot(contains("base64")));
      expect(
        out,
        contains(
          '<rect x="20" y="72" width="66" height="84" rx="6" '
          'fill="#8A8F98" fill-opacity="0.35"/>',
        ),
      );
    });

    test("a template without hidden values is left as it is", () {
      const svg = '<svg><text fill="#000">Jan</text></svg>';
      expect(obscureHiddenValues(svg), svg);
    });
  });
}

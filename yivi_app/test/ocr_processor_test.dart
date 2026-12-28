import "dart:ui";

import "package:flutter_test/flutter_test.dart";
import "package:yivi/ocr_processor.dart";

// ICAO 9303 specimens, with ML Kit's spacing.
const _td1 = [
  "I<UTOD231458907<<<<<<<<<<<<<<<",
  "7408122F1204159UTO<<<<<<<<<<<6",
  "ERIKSSON<<ANNA<MARIA<<<<<<<<<<",
];
const _td3 = [
  "P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<",
  "L898902C36UTO7408122F1204159ZE184226B<<<<<10",
];

// The specimen passport without a personal number: 15 fillers before the check digit
// that ends its second line.
const _td3WithoutPersonalNumber = [
  "P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<",
  "L898902C36UTO7408122F1204159<<<<<<<<<<<<<<<8",
];

// Card text that is 30, 36 and 44 characters long once ML Kit's spaces are removed:
// the lengths of MRZ lines.
const _cardText30 = "De houder is verplicht het document";
const _cardText36 = "de Staat der Nederlanden. Auteursrechten";
const _cardText44 = "ongeldig en is strafbaar. Een nieuw document wordt.";

List<String>? _read(List<String> lines) =>
    GoogleMLKitOcrProcessor.mrzLinesFromText(lines.join("\n"));

/// Text as ML Kit returns it with the corners of the box around it: [text] at
/// character [column] of row [row], in the pitch of an MRZ.
(String, List<Offset>) _piece(String text, {required int row, int column = 0}) {
  const pitch = 17.0;
  final box = Rect.fromLTWH(
    160 + column * pitch,
    1000 + row * 2.5 * pitch,
    text.length * pitch,
    30,
  );
  return (text, [box.topLeft, box.topRight, box.bottomRight, box.bottomLeft]);
}

void main() {
  test("ignores card text that has the length of an MRZ line", () {
    expect(
      _read([
        "geboorteplaats / place of birth",
        _cardText30,
        _cardText36,
        _cardText44,
        ..._td1,
      ]),
      _td1,
    );
  });

  test("reads a passport among other text", () {
    expect(_read([_cardText44, "UTOPIA", ..._td3]), _td3);
  });

  test("repairs a line with a miscounted run of fillers", () {
    expect(_read([_td1[0], "7408122F1204159UTO<<<<<<<<<<6", _td1[2]]), _td1);
  });

  test("turns fillers ML Kit read as other characters back into '<'", () {
    expect(_read([_td1[0], _td1[1], "ERIKSSON«(ANNA<MARIA««««««««««"]), _td1);
  });

  test("keeps the bottom lines when more upper case lines match", () {
    expect(_read(["IDENTITEITSKAARTNEDERLANDABCDE", ..._td1]), _td1);
  });

  group("a passport of which ML Kit broke the lines off in the fillers", () {
    final [names, data] = _td3WithoutPersonalNumber;
    final pieces = [
      _piece("UTOPIA", row: -6),
      _piece("Eriksson", row: -4),
      // The first fillers of each run, and then nothing.
      _piece(names.substring(0, 30), row: 0),
      _piece(data.substring(0, 31), row: 1),
      // The end of the second line, as text of its own.
      _piece(data.substring(41), row: 1, column: 41),
    ];
    final text = [for (final (text, _) in pieces) text].join("\n");

    test("is no MRZ as text alone", () {
      // Two lines of 30 characters: the length of an ID card's lines, which has
      // three.
      expect(GoogleMLKitOcrProcessor.mrzLinesFromText(text), [
        names.substring(0, 30),
        data.substring(0, 30),
      ]);
    });

    test("is put back together from its pieces", () {
      expect(
        GoogleMLKitOcrProcessor.mrzLinesFromPieces(pieces),
        _td3WithoutPersonalNumber,
      );
    });

    test("is read", () {
      expect(
        GoogleMLKitOcrProcessor.mrzLines(text, pieces),
        _td3WithoutPersonalNumber,
      );
    });
  });

  test("takes the lines as ML Kit read them when they are a whole MRZ", () {
    // Pieces that would give another answer, to see that they are not looked at.
    final pieces = [
      for (final (row, line) in _td3.indexed) _piece(line, row: row),
    ];
    expect(GoogleMLKitOcrProcessor.mrzLines(_td1.join("\n"), pieces), _td1);
  });

  test("reads lines that ML Kit read whole from their pieces as well", () {
    expect(
      GoogleMLKitOcrProcessor.mrzLinesFromPieces([
        _piece("UTOPIA", row: -6),
        for (final (row, line) in _td1.indexed) _piece(line, row: row),
      ]),
      _td1,
    );
  });

  test("reads a driving licence, which has one line", () {
    const licence = "D1NLD15094962111659VW87Z78NB84";
    expect(GoogleMLKitOcrProcessor.mrzLines(licence, []), [licence]);
    expect(GoogleMLKitOcrProcessor.mrzLines("", [_piece(licence, row: 0)]), [
      licence,
    ]);
  });

  test("measures glare on the bottom MRZ lines only", () {
    const card = Rect.fromLTRB(10, 100, 300, 120);
    const line1 = Rect.fromLTRB(10, 400, 300, 420);
    const line2 = Rect.fromLTRB(10, 430, 300, 450);
    const line3 = Rect.fromLTRB(10, 460, 300, 480);
    expect(
      GoogleMLKitOcrProcessor.mrzLineBoxes([
        (_td1[2], line3),
        (_cardText30, card),
        (_td1[0], line1),
        ("IDENTITEITSKAART NEDERLAND ABCDE", card),
        (_td1[1], line2),
      ]),
      [line1, line2, line3],
    );
  });

  test("measures glare on the two lines of a passport MRZ only", () {
    // An upper case line above the MRZ, long enough to count as a candidate: a
    // reflection on it must not show the hint for a clean MRZ.
    const heading = Rect.fromLTRB(10, 300, 300, 320);
    const line1 = Rect.fromLTRB(10, 400, 300, 420);
    const line2 = Rect.fromLTRB(10, 430, 300, 450);
    expect(
      GoogleMLKitOcrProcessor.mrzLineBoxes([
        ("REISPASPOORT PASSPORT PASSEPORT", heading),
        (_td3[0], line1),
        (_td3[1], line2),
      ]),
      [line1, line2],
    );
  });

  test("returns nothing without an MRZ", () {
    expect(_read([_cardText30, _cardText36, "1,86 m"]), isNull);
  });
}

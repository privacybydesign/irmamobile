import "package:flutter_test/flutter_test.dart";
import "package:mrz_parser/mrz_parser.dart";
import "package:yivi_core/src/util/mrz_reading.dart";

// ICAO 9303 specimens. TD1 document number D23145890, TD3 document number L898902C3.
const _td1 = [
  "I<UTOD231458907<<<<<<<<<<<<<<<",
  "7408122F1204159UTO<<<<<<<<<<<6",
  "ERIKSSON<<ANNA<MARIA<<<<<<<<<<",
];
const _td3 = [
  "P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<",
  "L898902C36UTO7408122F1204159ZE184226B<<<<<10",
];

/// Replaces the character at [index] of line [line] in [lines].
List<String> _misread(List<String> lines, int line, int index, String char) {
  final l = lines[line];
  return [...lines]
    ..[line] = l.substring(0, index) + char + l.substring(index + 1);
}

void main() {
  group("fixMrzLineLength", () {
    test("removes a filler OCR read twice", () {
      expect(fixMrzLineLength("ERIKSSON<<ANNA<MARIA<<<<<<<<<<<", 30), _td1[2]);
    });

    test("adds fillers OCR dropped", () {
      expect(fixMrzLineLength("7408122F1204159UTO<<<<<<<<<6", 30), _td1[1]);
    });

    test("leaves a line alone that is more than 3 characters off", () {
      const line = "7408122F1204159UTO<<<<<<6";
      expect(fixMrzLineLength(line, 30), line);
    });

    test("leaves a line alone that has no run of fillers", () {
      const line = "D1NLD15094962111659VV72K1KD54X";
      expect(fixMrzLineLength(line, 29), line);
    });

    test("does not shrink a run away entirely", () {
      const line = "ABCDEFGHIJKLMN<<OPQRSTUVWXYZ0123";
      expect(fixMrzLineLength(line, 30), line);
    });

    test("adjusts the last run when two are equally long", () {
      expect(fixMrzLineLength("AAAA<<<BBBB<<<CCCC<", 18), "AAAA<<<BBBB<<CCCC<");
    });
  });

  group("fixMrzLineLengths", () {
    test("fixes an ID card frame and drops the noise around it", () {
      final lines = [
        "AB12",
        _td1[0],
        "7408122F1204159UTO<<<<<<<<<<<<6",
        "ERIKSSON<<ANNA<MARIA<<<<<<<<<",
      ];
      expect(fixMrzLineLengths(lines), _td1);
    });

    test("fixes a passport frame to 44 characters", () {
      final lines = ["P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<<", _td3[1]];
      expect(fixMrzLineLengths(lines), _td3);
    });

    test("drops lines that cannot be brought to length", () {
      final lines = [_td1[0], "7408122F1204159UTOX6", _td1[2]];
      expect(fixMrzLineLengths(lines), [_td1[0], _td1[2]]);
    });

    test("returns nothing when no line is long enough to be MRZ", () {
      expect(fixMrzLineLengths(["AB12", "<<<"]), isEmpty);
    });
  });

  // The scanner hands the OCR lines to the parser as they are. A document number
  // that does not match its check digit is then refused. Guessing which character
  // was misread can produce another number that passes every check, and the chip
  // refuses the key derived from it.
  group("a misread document number", () {
    test("is refused on an ID card", () {
      expect(IdCardMrzParser().tryParse(_td1), isNotNull);
      // D2314S890 and D2314589O for D23145890.
      expect(IdCardMrzParser().tryParse(_misread(_td1, 0, 10, "S")), isNull);
      expect(IdCardMrzParser().tryParse(_misread(_td1, 0, 13, "O")), isNull);
    });

    test("is refused on a passport", () {
      expect(PassportMrzParser().tryParse(_td3), isNotNull);
      // LB98902C3 for L898902C3. Not O for 0: that one the parser turns back itself
      // on a passport.
      expect(PassportMrzParser().tryParse(_misread(_td3, 1, 1, "B")), isNull);
    });
  });

  group("MrzReadingConfirmation", () {
    final td1 = IdCardMrzParser().parse(_td1);
    final td3 = PassportMrzParser().parse(_td3);

    test("needs two matching readings", () {
      final confirmation = MrzReadingConfirmation();
      expect(confirmation.confirm(td1), isNull);
      expect(confirmation.confirm(td1), td1);
    });

    test("starts over when a different reading comes in", () {
      final confirmation = MrzReadingConfirmation();
      expect(confirmation.confirm(td1), isNull);
      expect(confirmation.confirm(td3), isNull);
      expect(confirmation.confirm(td1), isNull);
      expect(confirmation.confirm(td1), td1);
    });

    test("ignores the names line, which has no check digit", () {
      final otherNames = IdCardMrzParser().parse([
        _td1[0],
        _td1[1],
        "ERIKSSON<<ANNE<MARIA<<<<<<<<<<",
      ]);
      final confirmation = MrzReadingConfirmation();
      expect(confirmation.confirm(td1), isNull);
      expect(confirmation.confirm(otherNames), otherNames);
    });

    test("needs two new readings after a reset", () {
      final confirmation = MrzReadingConfirmation();
      expect(confirmation.confirm(td1), isNull);
      confirmation.reset();
      expect(confirmation.confirm(td1), isNull);
      expect(confirmation.confirm(td1), td1);
    });

    test("needs a fresh pair after a confirmation", () {
      final confirmation = MrzReadingConfirmation();
      confirmation.confirm(td1);
      confirmation.confirm(td1);
      expect(confirmation.confirm(td1), isNull);
    });
  });
}

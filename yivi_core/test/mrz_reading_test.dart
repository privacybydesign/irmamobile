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

/// ICAO 9303 check digit of [field].
String _checkDigit(String field) {
  const weights = [7, 3, 1];
  var sum = 0;
  for (var i = 0; i < field.length; i++) {
    final c = field.codeUnitAt(i);
    final value = switch (c) {
      >= 0x30 && <= 0x39 => c - 0x30,
      >= 0x41 && <= 0x5A => c - 0x41 + 10,
      _ => 0,
    };
    sum += value * weights[i % 3];
  }
  return "${sum % 10}";
}

/// A made-up ID card (TD1) with document number [number], issued by the
/// Netherlands to a holder of [nationality].
List<String> _dutchCard(String number, {String nationality = "NLD"}) {
  final first = "I<NLD$number${_checkDigit(number)}".padRight(30, "<");
  const birth = "650310";
  const expiry = "310802";
  final second =
      "$birth${_checkDigit(birth)}F$expiry${_checkDigit(expiry)}"
              "$nationality"
          .padRight(29, "<");
  final composite =
      first.substring(5) +
      second.substring(0, 7) +
      second.substring(8, 15) +
      second.substring(18);
  return [
    first,
    "$second${_checkDigit(composite)}",
    "JANSSEN<<ROOS".padRight(30, "<"),
  ];
}

/// A made-up Dutch passport (TD3) with document number [number].
List<String> _dutchPassport(String number) {
  final a = "$number${_checkDigit(number)}";
  const birth = "650310";
  const expiry = "310802";
  final b = "$birth${_checkDigit(birth)}";
  final c = "$expiry${_checkDigit(expiry)}";
  final d = "${"<" * 14}${_checkDigit("<" * 14)}";
  return [
    "P<NLDJANSSEN<<ROOS".padRight(44, "<"),
    "${a}NLD${b}F$c$d${_checkDigit(a + b + c + d)}",
  ];
}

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

  group("readDutchDocumentNumber", () {
    // Made-up numbers in the Dutch format. The first 0 of each is character 3.
    const number = "NX0B815K7";
    final card = _dutchCard(number);
    final passport = _dutchPassport(number);

    test("the made-up documents are valid as printed", () {
      expect(IdCardMrzParser().parse(card).documentNumber, number);
      expect(PassportMrzParser().parse(passport).documentNumber, number);
      expect(readDutchDocumentNumber(card), card);
      expect(readDutchDocumentNumber(passport), passport);
    });

    test("reads an O in the number of a Dutch ID card as a 0", () {
      final read = _misread(card, 0, 7, "O");
      expect(IdCardMrzParser().tryParse(read), isNull);

      final lines = readDutchDocumentNumber(read);
      expect(lines, card);
      expect(IdCardMrzParser().parse(lines).documentNumber, number);
    });

    test("reads an O in the number of a Dutch passport as a 0", () {
      final read = _misread(passport, 1, 2, "O");

      final lines = readDutchDocumentNumber(read);
      expect(lines, passport);
      expect(PassportMrzParser().parse(lines).documentNumber, number);
    });

    test("reads every O in the number as a 0", () {
      final twoZeros = _dutchCard("NX0B81502");
      final read = _misread(_misread(twoZeros, 0, 7, "O"), 0, 12, "O");
      expect(readDutchDocumentNumber(read), twoZeros);
    });

    test("leaves an O outside the number alone", () {
      // The names line has ROOS in it, and the check digit follows the number.
      final lines = readDutchDocumentNumber(_misread(card, 0, 7, "O"));
      expect(lines[2], card[2]);

      final checkDigitRead = _misread(card, 0, 14, "O");
      expect(readDutchDocumentNumber(checkDigitRead), checkDigitRead);
    });

    test("does not make another misread fit", () {
      // The 8 read as a B, which has nothing to do with this rule.
      final read = _misread(card, 0, 9, "B");
      expect(readDutchDocumentNumber(read), read);
      expect(IdCardMrzParser().tryParse(readDutchDocumentNumber(read)), isNull);
    });

    test("leaves a document of another state as read", () {
      final card = _misread(_td1, 0, 13, "O");
      final passport = _misread(_td3, 1, 5, "O");
      expect(readDutchDocumentNumber(card), card);
      expect(readDutchDocumentNumber(passport), passport);
    });

    test("leaves a Dutch residence permit as read", () {
      // Issued by the Netherlands to someone who is not a national. Its number
      // may have an O.
      final permit = _dutchCard("NXOB815K7", nationality: "UTO");
      expect(IdCardMrzParser().parse(permit).documentNumber, "NXOB815K7");
      expect(readDutchDocumentNumber(permit), permit);
    });

    test("leaves lines of another layout as read", () {
      const licence = ["D1NLD15094962111659VW87Z78NB84"];
      expect(readDutchDocumentNumber(licence), licence);
      expect(readDutchDocumentNumber(const []), isEmpty);
      // Two lines of an ID card are not an MRZ yet.
      final incomplete = _misread(card, 0, 7, "O").sublist(0, 2);
      expect(readDutchDocumentNumber(incomplete), incomplete);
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

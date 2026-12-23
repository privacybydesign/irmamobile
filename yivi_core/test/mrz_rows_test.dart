import "dart:math";
import "dart:ui";

import "package:flutter_test/flutter_test.dart";
import "package:mrz_parser/mrz_parser.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/mrz/mrz_reading.dart";
import "package:yivi_core/src/util/mrz_rows.dart";

// A made-up passport without a personal number: 15 fillers before the last check
// digit of the second line, 11 at the end of the first.
const _names = "P<NLDDE<BRUIJN<<WILLEKE<LISELOTTE<<<<<<<<<<<";
final _data = _secondLine("XR1001R58", "650310", "F", "310309");

const _pitch = 17.0;
const _left = 160.0;
const _namesTop = 1000.0;
// The rows of an MRZ are 2.5 character widths apart.
const _dataTop = _namesTop + 2.5 * _pitch;

String _checkDigit(String field) {
  const weights = [7, 3, 1];
  var sum = 0;
  for (var i = 0; i < field.length; i++) {
    final c = field.codeUnitAt(i);
    final value = field[i] == "<"
        ? 0
        : c >= 65
        ? c - 55
        : c - 48;
    sum += value * weights[i % 3];
  }
  return "${sum % 10}";
}

String _secondLine(String number, String birth, String sex, String expiry) {
  final n = number + _checkDigit(number);
  final b = birth + _checkDigit(birth);
  final e = expiry + _checkDigit(expiry);
  const personal = "<<<<<<<<<<<<<<<";
  return "$n"
      "NLD$b$sex$e$personal${_checkDigit(n + b + e + personal)}";
}

List<Offset> _corners(Rect box) => [
  box.topLeft,
  box.topRight,
  box.bottomRight,
  box.bottomLeft,
];

/// Characters [from] up to [to] of [line] as OCR would return them: the text and
/// the corners of the box around it, [wider] pixels too wide.
(String, List<Offset>) _piece(
  String line,
  int from,
  int to, {
  required double top,
  double wider = 0,
  double height = 30,
}) => (
  line.substring(from, to),
  _corners(
    Rect.fromLTWH(
      _left + from * _pitch,
      top,
      (to - from) * _pitch + wider,
      height,
    ),
  ),
);

/// [pieces] as OCR would return them of a frame turned by [degrees].
List<(String, List<Offset>)> _turned(
  List<(String, List<Offset>)> pieces,
  double degrees,
) {
  final angle = degrees * pi / 180;
  return [
    for (final (text, corners) in pieces)
      (
        text,
        [
          for (final c in corners)
            Offset(
              c.dx * cos(angle) - c.dy * sin(angle),
              c.dx * sin(angle) + c.dy * cos(angle),
            ),
        ],
      ),
  ];
}

/// [pieces] of one row, turned by [degrees] around the start of the row at [top].
List<(String, List<Offset>)> _rowTurned(
  List<(String, List<Offset>)> pieces,
  double degrees, {
  required double top,
}) {
  const start = Offset(_left, 0);
  final pivot = start + Offset(0, top);
  return [
    for (final (text, corners) in _turned([
      for (final (text, corners) in pieces)
        (text, [for (final c in corners) c - pivot]),
    ], degrees))
      (text, [for (final c in corners) c + pivot]),
  ];
}

/// The passport as OCR reads it at a normal distance: every run cut short, and the
/// check digit that ends the second line as text of its own.
List<(String, List<Offset>)> get _passportInPieces => [
  _piece(_names, 0, 34, top: _namesTop),
  _piece(_data, 0, 30, top: _dataTop),
  _piece(_data, 40, 44, top: _dataTop - 2),
];

void main() {
  test("the made-up passport is a valid MRZ", () {
    expect(_names, hasLength(44));
    expect(_data, hasLength(44));
    expect(PassportMrzParser().tryParse([_names, _data]), isNotNull);
  });

  group("joinMrzRowPieces", () {
    test("returns rows that were read whole as they are, top to bottom", () {
      expect(
        joinMrzRowPieces([
          _piece(_data, 0, 44, top: _dataTop),
          _piece(_names, 0, 44, top: _namesTop),
        ]),
        [_names, _data],
      );
    });

    test("removes the spaces OCR puts in a row", () {
      final (text, corners) = _piece(_data, 0, 44, top: _dataTop);
      expect(
        joinMrzRowPieces([
          ("${text.substring(0, 10)} ${text.substring(10)}", corners),
        ]),
        [_data],
      );
    });

    test("joins what was read before and after a run of fillers", () {
      expect(
        joinMrzRowPieces([
          _piece(_names, 0, 44, top: _namesTop),
          // The check digit at the end is read as text of its own.
          _piece(_data, 41, 44, top: _dataTop + 3),
          _piece(_data, 0, 31, top: _dataTop),
        ]),
        [_names, _data],
      );
    });

    test("joins a row read in three pieces", () {
      expect(
        joinMrzRowPieces([
          _piece(_data, 0, 10, top: _dataTop),
          _piece(_data, 10, 30, top: _dataTop),
          _piece(_data, 42, 44, top: _dataTop),
        ]),
        [_data],
      );
    });

    test("fills a row that ends in fillers up to the row below it", () {
      expect(
        joinMrzRowPieces([
          _piece(_names, 0, 35, top: _namesTop),
          _piece(_data, 0, 44, top: _dataTop),
        ]),
        [_names, _data],
      );
    });

    test("puts a passport back together of which every run was cut short", () {
      expect(joinMrzRowPieces(_passportInPieces), [_names, _data]);
    });

    test("does the same for a passport that is held askew", () {
      for (final degrees in [-12.0, -3.0, 3.0, 12.0]) {
        expect(joinMrzRowPieces(_turned(_passportInPieces, degrees)), [
          _names,
          _data,
        ], reason: "$degrees degrees");
      }
    });

    test("does the same in a frame that is on its side or upside down", () {
      for (final degrees in [90.0, 180.0, 270.0]) {
        expect(joinMrzRowPieces(_turned(_passportInPieces, degrees)), [
          _names,
          _data,
        ], reason: "$degrees degrees");
      }
    });

    test("keeps the rows of an ID card apart when it is held askew", () {
      // Upright boxes around rows this askew overlap each other.
      const lines = [
        "I<NLDXR1001R58<<<<<<<<<<<<<<<<",
        "6503101F3103096NLD<<<<<<<<<<<8",
        "DE<BRUIJN<<WILLEKE<LISELOTTE<<",
      ];
      final pieces = [
        for (final (i, line) in lines.indexed)
          _piece(line, 0, 30, top: _namesTop + i * 2.5 * _pitch),
      ];
      expect(joinMrzRowPieces(_turned(pieces, 8)), lines);
    });

    test(
      "joins a check digit that is smaller than its row and off its middle",
      () {
        expect(
          joinMrzRowPieces([
            _piece(_names, 0, 44, top: _namesTop),
            // Its middle is above that of the row it belongs to.
            _piece(_data, 43, 44, top: _dataTop + 2, height: 12),
            _piece(_data, 0, 31, top: _dataTop),
          ]),
          [_names, _data],
        );
      },
    );

    test("fills a row up to the next when something small lies in between", () {
      expect(
        joinMrzRowPieces([
          _piece(_names, 0, 35, top: _namesTop),
          ("«", _corners(const Rect.fromLTWH(900, _namesTop + 32, 10, 8))),
          _piece(_data, 0, 44, top: _dataTop),
        ]),
        [_names, "«", _data],
      );
    });

    test("joins rows that do not run parallel, as seen from an angle", () {
      expect(
        joinMrzRowPieces([
          ..._rowTurned(
            [_piece(_names, 0, 34, top: _namesTop)],
            -0.75,
            top: _namesTop,
          ),
          ..._rowTurned(
            [
              _piece(_data, 0, 30, top: _dataTop),
              _piece(_data, 40, 44, top: _dataTop),
            ],
            0.75,
            top: _dataTop,
          ),
        ]),
        [_names, _data],
      );
    });

    test("leaves text apart that lies over other text", () {
      expect(
        joinMrzRowPieces([
          _piece(_data, 0, 30, top: _dataTop),
          _piece(_data, 20, 44, top: _dataTop),
        ]),
        [_data.substring(0, 30), _data.substring(20, 44)],
      );
    });

    test("leaves a filler or two too many for the length repair to settle", () {
      // Boxes are a little wider than the text, so holes come out a character off.
      final rows = joinMrzRowPieces([
        _piece(_names, 0, 34, top: _namesTop, wider: 12),
        _piece(_data, 0, 30, top: _dataTop, wider: 12),
        _piece(_data, 40, 44, top: _dataTop, wider: 24),
      ]);
      expect(rows, isNot([_names, _data]));
      expect(fixMrzLineLengths(rows), [_names, _data]);
    });

    test("adds no letter or digit: a lost check digit stays lost", () {
      final rows = joinMrzRowPieces([
        _piece(_names, 0, 44, top: _namesTop),
        _piece(_data, 0, 30, top: _dataTop),
      ]);
      expect(rows.last, "${_data.substring(0, 30)}${"<" * 14}");
      expect(PassportMrzParser().tryParse(fixMrzLineLengths(rows)), isNull);
    });

    test("leaves text side by side apart when the hole is not in fillers", () {
      expect(
        joinMrzRowPieces([
          ("NEDERLANDSE", _corners(const Rect.fromLTWH(100, 500, 187, 30))),
          ("AMSTERDAM", _corners(const Rect.fromLTWH(600, 500, 153, 30))),
        ]),
        ["NEDERLANDSE", "AMSTERDAM"],
      );
    });

    test("does not fill a row that ends in a letter or a digit", () {
      expect(
        joinMrzRowPieces([
          _piece(_names, 0, 33, top: _namesTop),
          _piece(_data, 0, 44, top: _dataTop),
        ]),
        [_names.substring(0, 33), _data],
      );
    });

    test("does not fill a row up to one that starts elsewhere", () {
      final (text, corners) = _piece(_names, 0, 35, top: _namesTop);
      expect(
        joinMrzRowPieces([
          (text, [for (final c in corners) c - const Offset(5 * _pitch, 0)]),
          _piece(_data, 0, 44, top: _dataTop),
        ]),
        [_names.substring(0, 35), _data],
      );
    });

    test("does not fill a row up to one further away than the next row", () {
      expect(
        joinMrzRowPieces([
          _piece(_names, 0, 35, top: _namesTop - 10 * _pitch),
          _piece(_data, 0, 44, top: _dataTop),
        ]),
        [_names.substring(0, 35), _data],
      );
    });

    test("returns nothing for no text", () {
      expect(joinMrzRowPieces([]), isEmpty);
      expect(
        joinMrzRowPieces([("  ", _corners(const Rect.fromLTWH(0, 0, 10, 10)))]),
        isEmpty,
      );
    });
  });
}

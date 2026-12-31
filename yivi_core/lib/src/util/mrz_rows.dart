import "dart:math";
import "dart:ui";

/// A piece of text OCR read, with the corners of the box around it.
typedef _Piece = ({String text, List<Offset> corners});

/// Whether [character] is read as a filler: everything that is not a letter or a
/// digit. OCR reads the '<' of an MRZ as '«', '(' and the like.
bool _isFiller(String character) => !RegExp(r"[A-Za-z0-9]").hasMatch(character);

double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

Offset _centre(List<Offset> corners) =>
    corners.reduce((a, b) => a + b) / corners.length.toDouble();

/// The rows of an MRZ are 2.5 character widths apart (6.35 mm, at 2.54 mm for a
/// character). Rows further apart than this many character widths are not rows of
/// the same MRZ.
const _maxRowDistance = 4.0;

/// How far, in character widths, two rows of an MRZ may start apart.
const _maxIndent = 1.5;

/// Where things are as seen from a line of text: how far along the line, and how
/// far below its top edge. The document is rarely held straight and a frame may be
/// on its side, so nothing is measured along the frame itself.
class _Frame {
  _Frame(List<Offset> corners) : _origin = corners[0] {
    final line = corners[1] - corners[0];
    _along = line / line.distance;
    final down = Offset(-_along.dy, _along.dx);
    final bottom = _dot(corners[3] - corners[0], down);
    // The bottom left corner tells which side is down, also in a mirrored frame.
    _down = bottom < 0 ? -down : down;
    height = bottom.abs();
  }

  final Offset _origin;
  late final Offset _along;
  late final Offset _down;

  /// The height of the line of text itself.
  late final double height;

  double left(List<Offset> points) =>
      points.map((p) => _dot(p - _origin, _along)).reduce(min);

  double right(List<Offset> points) =>
      points.map((p) => _dot(p - _origin, _along)).reduce(max);

  /// How far [point] is below the top edge of the line.
  double depth(Offset point) => _dot(point - _origin, _down);

  /// How far [point] is above or below the middle of the line.
  double offMiddle(Offset point) => (depth(point) - height / 2).abs();
}

/// A row of the MRZ while it is put together from the pieces OCR read of it.
class _Row {
  _Row(this.frame, _Piece piece)
    : text = piece.text,
      points = [...piece.corners],
      left = frame.left(piece.corners),
      right = frame.right(piece.corners);

  final _Frame frame;
  String text;

  /// The corners of every piece in the row.
  final List<Offset> points;
  final double left;
  double right;

  bool get endsInFiller => _isFiller(text[text.length - 1]);

  void add(_Piece piece, {required int fillers}) {
    text += "<" * fillers + piece.text;
    points.addAll(piece.corners);
    right = frame.right(piece.corners);
  }
}

/// Puts the rows of text back together that OCR read in pieces, and returns them top
/// to bottom. [pieces] are the lines of text OCR found in a frame, each with the
/// corners of the box around it: top left, top right, bottom right and bottom left
/// of the text as it reads, wherever that is in the frame.
///
/// OCR gives up in a long run of fillers. It reads the start of the run and skips
/// the rest, and what comes after the run, such as the check digit that ends a
/// passport's second line, comes out as a separate piece of text at the same height.
/// The lines of a passport without a personal number have runs of 15 and more
/// fillers, and were hardly ever read whole.
///
/// The MRZ is printed in a fixed pitch, so the width of what was skipped tells how
/// many characters it held. Two things are filled in with fillers, and only where
/// the text on one side of the hole is a filler already:
///
///  * the hole between two pieces at the same height;
///  * the end of a row that stops short of a row right above or below it, when both
///    start at the same place: the rows of an MRZ are equally long.
///
/// No letter or digit is added, moved or changed, so every field keeps what OCR read
/// and the check digits still decide. The count of fillers may be off by one or two;
/// `fixMrzLineLength` settles that.
List<String> joinMrzRowPieces(Iterable<(String, List<Offset>)> pieces) {
  double length(_Piece piece) => (piece.corners[1] - piece.corners[0]).distance;

  final read = <_Piece>[
    for (final (text, corners) in pieces)
      if (text.replaceAll(" ", "").isNotEmpty &&
          corners.length == 4 &&
          corners[0] != corners[1])
        (text: text.replaceAll(" ", ""), corners: corners),
  ]..sort((a, b) => length(b).compareTo(length(a)));
  if (read.isEmpty) return [];

  // A row is known by its longest piece. The longest pieces come first, so a short
  // piece, such as a lone check digit, is placed by the row it lies in and never
  // the other way around.
  final groups = <({_Frame frame, List<_Piece> pieces})>[];
  for (final piece in read) {
    final centre = _centre(piece.corners);
    ({_Frame frame, List<_Piece> pieces})? row;
    for (final group in groups) {
      final depth = group.frame.depth(centre);
      if (depth > 0 &&
          depth < group.frame.height &&
          (row == null ||
              group.frame.offMiddle(centre) < row.frame.offMiddle(centre))) {
        row = group;
      }
    }
    if (row == null) {
      groups.add((frame: _Frame(piece.corners), pieces: [piece]));
    } else {
      row.pieces.add(piece);
    }
  }

  // Top to bottom, as seen from the longest piece of all.
  final reference = groups.first.frame;
  double depth(({_Frame frame, List<_Piece> pieces}) group) =>
      reference.depth(_centre(group.pieces.first.corners));
  groups.sort((a, b) => depth(a).compareTo(depth(b)));

  final rows = <({List<_Row> rows, double pitch})>[];
  for (final (:frame, pieces: inRow) in groups) {
    inRow.sort(
      (a, b) => frame.left(a.corners).compareTo(frame.left(b.corners)),
    );
    final pitch =
        inRow.fold(
          0.0,
          (width, p) => width + frame.right(p.corners) - frame.left(p.corners),
        ) /
        inRow.fold(0, (count, p) => count + p.text.length);

    final joined = [_Row(frame, inRow.first)];
    for (final piece in inRow.skip(1)) {
      final row = joined.last;
      final hole = ((frame.left(piece.corners) - row.right) / pitch).round();
      if (hole == 0) {
        row.add(piece, fillers: 0);
      } else if (hole > 0 && (row.endsInFiller || _isFiller(piece.text[0]))) {
        row.add(piece, fillers: hole);
      } else {
        // Text side by side or over each other that is not one row of an MRZ.
        joined.add(_Row(frame, piece));
      }
    }
    rows.add((rows: joined, pitch: pitch));
  }

  // How many fillers each row is short of a row right above or below it. Measured
  // before any row is made longer, so one filled row does not fill the next.
  final missing = <_Row, int>{};
  for (var i = 0; i < rows.length; i++) {
    final pitch = rows[i].pitch;
    for (final row in rows[i].rows) {
      if (!row.endsInFiller) continue;
      final frame = row.frame;
      var short = 0;
      for (var j = 0; j < rows.length; j++) {
        if (j == i) continue;
        for (final other in rows[j].rows) {
          if (frame.offMiddle(_centre(other.points)) <
                  _maxRowDistance * pitch &&
              (frame.left(other.points) - row.left).abs() <
                  _maxIndent * pitch) {
            final further = (frame.right(other.points) - row.right) / pitch;
            short = max(short, further.round());
          }
        }
      }
      if (short > 0) missing[row] = short;
    }
  }

  return [
    for (final group in rows)
      for (final row in group.rows) row.text + "<" * (missing[row] ?? 0),
  ];
}

import "package:mrz_parser/mrz_parser.dart";

// The MRZ carries no error-correcting code, only check digits: a weighted sum mod 10
// that detects misreads but cannot locate them. So nothing here changes a field to
// make its check digit fit. A line gets its fillers recounted, which changes no
// field, and a reading is only accepted once a second frame agrees with it. What a
// field can hold by the rules of its format, such as no letter O in the number of a
// Dutch passport or ID card, is for the MRZ parser.

/// Line length of a TD1 MRZ (ID card), which has three lines.
const _td1LineLength = 30;

/// Line lengths of TD2 and TD3 MRZs (travel documents, passports): two lines each.
const _td2LineLength = 36;
const _td3LineLength = 44;

const _mrzLineLengths = [_td1LineLength, _td2LineLength, _td3LineLength];

/// The shortest OCR line that is counted as possibly MRZ.
const minMrzLineLength = 25;

/// How many characters a line may be off its MRZ length and still be repaired.
const _maxLengthRepair = 3;

/// How many lines an MRZ with lines of [lineLength] characters has.
int mrzLineCount(int lineLength) => lineLength == _td1LineLength ? 3 : 2;

/// Fixes the lines within [_maxLengthRepair] characters of the MRZ line length
/// these OCR lines most likely hold (30, 36 or 44, whichever is closest to the
/// median length of the plausible lines) with [fixMrzLineLength], and drops the
/// lines that still do not have it.
List<String> fixMrzLineLengths(List<String> lines) {
  final lengths =
      lines.map((l) => l.length).where((n) => n >= minMrzLineLength).toList()
        ..sort();
  if (lengths.isEmpty) return [];

  final median = lengths[lengths.length ~/ 2];
  final target = _mrzLineLengths.reduce(
    (a, b) => (median - a).abs() <= (median - b).abs() ? a : b,
  );

  return lines
      .map((l) => fixMrzLineLength(l, target))
      .where((l) => l.length == target)
      .toList();
}

/// Brings [line] to [length] by growing or shrinking its longest run of '<'.
///
/// OCR miscounts runs of identical characters, so a line often comes out a filler or
/// two short or long. Fillers carry no data and the long runs sit at the end of a
/// field, so adjusting one puts every check digit back in its fixed position without
/// changing a field. A missing or extra real character still shifts the fields after
/// it, and the check digits then reject the line.
///
/// Returns [line] unchanged when it is more than [_maxLengthRepair] characters off or
/// has no run of two or more fillers.
String fixMrzLineLength(String line, int length) {
  final diff = line.length - length;
  if (diff == 0 || diff.abs() > _maxLengthRepair) return line;

  final runs = RegExp(r"<{2,}").allMatches(line);
  if (runs.isEmpty) return line;
  // On a tie take the last run: the trailing fillers are the longest stretch of
  // identical characters and the ones most often miscounted.
  final run = runs.reduce(
    (a, b) => (b.end - b.start) >= (a.end - a.start) ? b : a,
  );
  final newRunLength = run.end - run.start - diff;
  if (newRunLength < 1) return line;

  return line.substring(0, run.start) +
      "<" * newRunLength +
      line.substring(run.end);
}

/// Accepts an MRZ reading only once two frames produced it.
///
/// A check digit lets about one in ten misreads of its field through. A misread that
/// slips through in one frame rarely repeats identically in another, so requiring two
/// matching frames keeps those from being accepted. A wrong reading would otherwise
/// only show up later, when the chip refuses the key derived from it.
class MrzReadingConfirmation {
  MrzResult? _previous;

  /// Returns [result] when it matches the previous reading, otherwise remembers it
  /// and returns null. After a confirmation the next reading starts a new pair.
  MrzResult? confirm(MrzResult result) {
    final previous = _previous;
    if (previous != null && _sameReading(previous, result)) {
      _previous = null;
      return result;
    }
    _previous = result;
    return null;
  }

  /// Forgets the pending reading. Call this when a new scan starts: a frame from an
  /// earlier scan must not count as one of the two for this one.
  void reset() => _previous = null;

  static bool _sameReading(MrzResult a, MrzResult b) => switch ((a, b)) {
    // Only the fields the chip key is derived from. The names line of an ID card has
    // no check digit, so it varies between frames without meaning anything.
    (final PassportMrzResult a, final PassportMrzResult b) =>
      a.documentNumber == b.documentNumber &&
          a.birthDate == b.birthDate &&
          a.expiryDate == b.expiryDate,
    _ => a == b,
  };
}

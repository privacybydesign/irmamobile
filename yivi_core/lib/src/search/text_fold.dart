// How the searches compare text: lowercase, without diacritics.

/// [query] folded the way the searches compare it: lowercase, without
/// diacritics, trimmed; hyphens kept.
String foldQuery(String query) => foldText(query.trim()).text;

/// [text] folded, with for each folded code unit the original character it
/// came from, so a match in the folded text can be marked in the original.
class FoldedText {
  final String text;
  final List<int> from;
  final List<int> to;

  FoldedText(this.text, this.from, this.to);
}

/// [text] lowercase and without diacritics, everything else kept.
FoldedText foldText(String text) {
  final sb = StringBuffer();
  final from = <int>[];
  final to = <int>[];
  var i = 0;
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    final lower = char.toLowerCase();
    final folded = lower.length == 1
        ? _foldCharacter(lower.codeUnitAt(0))
        : lower;
    sb.write(folded);
    for (var k = 0; k < folded.length; k++) {
      from.add(i);
      to.add(i + char.length);
    }
    i += char.length;
  }
  return FoldedText(sb.toString(), from, to);
}

/// The ASCII form of one lowercased character [code], folded
/// (`é` → `e`, `ß` → `ss`).
String _foldCharacter(int code) => _folded[code] ?? String.fromCharCode(code);

// Latin-1 supplement + a few extras (œ, ß). Covers Dutch/German/French
// diacritics typical of European credential names. Multi-byte chars (e.g.
// curly quotes) are left alone.
const Map<int, String> _folded = {
  0x00e0: "a",
  0x00e1: "a",
  0x00e2: "a",
  0x00e3: "a",
  0x00e4: "a",
  0x00e5: "a",
  0x00e6: "ae",
  0x00e7: "c",
  0x00e8: "e",
  0x00e9: "e",
  0x00ea: "e",
  0x00eb: "e",
  0x00ec: "i",
  0x00ed: "i",
  0x00ee: "i",
  0x00ef: "i",
  0x00f0: "d",
  0x00f1: "n",
  0x00f2: "o",
  0x00f3: "o",
  0x00f4: "o",
  0x00f5: "o",
  0x00f6: "o",
  0x00f8: "o",
  0x00f9: "u",
  0x00fa: "u",
  0x00fb: "u",
  0x00fc: "u",
  0x00fd: "y",
  0x00ff: "y",
  0x00fe: "th",
  0x00df: "ss",
  0x0153: "oe",
};

import "dart:math";

import "package:collection/collection.dart";

import "credential_field_search.dart";

/// A single candidate the search algorithm scores against.
///
/// [name] is the card's name with its instance hint. It and [issuerName] are
/// expected to be pre-normalised via [normaliseForSearch] — lowercased,
/// hyphen-stripped, with Latin-1 diacritics folded to their ASCII form. [hash]
/// is opaque to the algorithm and is used by callers to look the candidate back
/// up after the search.
class SearchEntry {
  final String hash;
  final String name;
  final String issuerName;

  const SearchEntry({
    required this.hash,
    required this.name,
    required this.issuerName,
  });
}

/// The least score a candidate needs to be found: high enough to filter
/// low-confidence fuzzy hits (`yvi` ↔ `yivi`, two typos), low enough that a
/// part of the issuer's name alone ([_containsScore] × [_issuerWeight])
/// still finds the card.
const _relevanceFloor = 0.25;

/// How much the card's name and its issuer's name count.
const _nameWeight = 0.7;
const _issuerWeight = 0.3;

/// The score of a word with the query inside it, not at its start.
const _containsScore = 0.9;

/// The score of a word by the number of typos it is off: none, one, two.
/// With [_issuerWeight], one typo in the issuer's name still passes
/// [_relevanceFloor]; two do not.
const _editScores = [1.0, 0.9, 0.7];

/// Normalise text for searching: lowercase, fold common Latin-1 diacritics
/// to ASCII (`café` → `cafe`), strip hyphens, trim. Apply to both query
/// and target so accented credential names match unaccented user input.
/// The field search's fold ([foldQuery]), without the hyphens.
String normaliseForSearch(String s) => foldQuery(s).replaceAll("-", "");

/// Filter and sort [candidates] by relevance to [query]. Best matches first.
/// Candidates below [_relevanceFloor] are dropped.
List<SearchEntry> searchCredentials(
  List<SearchEntry> candidates,
  String query,
) {
  final normalised = normaliseForSearch(query);

  return candidates
      .map((c) => MapEntry(c, _scoreSearchEntry(c, normalised)))
      .where((e) => e.value >= _relevanceFloor)
      .sorted((a, b) => b.value.compareTo(a.value))
      .map((e) => e.key)
      .toList(growable: false);
}

/// Score [entry] against [query] (already normalised). Combines the card's
/// name and the issuer's name ([_nameWeight], [_issuerWeight]).
double _scoreSearchEntry(SearchEntry entry, String query) {
  final nameScore = maxTokenScore(query, entry.name);
  final issuerScore = maxTokenScore(query, entry.issuerName);
  return nameScore * _nameWeight + issuerScore * _issuerWeight;
}

/// Score [query] against [target] and return the best per-token match.
///
/// Per-token avoids bigram pile-up across word boundaries. Joined-prefix
/// covers queries typed with adjacent words run together (`jegem` →
/// `Je Gemeente`). Joined-contains is deliberately not done — too permissive.
///
/// Fuzzy fallback is Damerau-Levenshtein distance: up to 2 edits is treated
/// as a match ([_editScores]), fewer for short words ([_typosAllowed]),
/// beyond that no fuzzy contribution.
double maxTokenScore(String query, String target) {
  if (target.replaceAll(" ", "").startsWith(query)) return 1;

  double best = 0;
  for (final token in target.split(" ")) {
    if (token.isEmpty) continue;
    if (token.startsWith(query)) return 1;
    if (token.contains(query)) {
      if (_containsScore > best) best = _containsScore;
      continue;
    }
    final fuzzy = _fuzzyScore(query, token);
    if (fuzzy > best) best = fuzzy;
  }
  return best;
}

double _fuzzyScore(String query, String token) {
  final allowed = _typosAllowed(min(query.length, token.length));
  // Cheap early-out: if lengths differ by more than that, the distance is too.
  if ((query.length - token.length).abs() > allowed) return 0;
  final dist = _damerauLevenshtein(query, token);
  if (dist > allowed) return 0;
  return _editScores[dist];
}

/// How many typos a word of [length] letters may have and still match: two
/// edits turn almost any short word into another ("foto" into "root"), so
/// none up to 2 letters, one up to 4, and two from 5.
int _typosAllowed(int length) => length <= 2
    ? 0
    : length <= 4
    ? 1
    : 2;

/// Damerau-Levenshtein distance between [a] and [b] — number of single-char
/// insertions, deletions, substitutions, or adjacent-character transpositions
/// needed to turn one into the other.
int _damerauLevenshtein(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;

  final m = a.length;
  final n = b.length;
  final d = List.generate(m + 1, (_) => List<int>.filled(n + 1, 0));
  for (var i = 0; i <= m; i++) {
    d[i][0] = i;
  }
  for (var j = 0; j <= n; j++) {
    d[0][j] = j;
  }

  for (var i = 1; i <= m; i++) {
    for (var j = 1; j <= n; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      var min = d[i - 1][j - 1] + cost;
      if (d[i - 1][j] + 1 < min) min = d[i - 1][j] + 1;
      if (d[i][j - 1] + 1 < min) min = d[i][j - 1] + 1;
      if (i > 1 &&
          j > 1 &&
          a.codeUnitAt(i - 1) == b.codeUnitAt(j - 2) &&
          a.codeUnitAt(i - 2) == b.codeUnitAt(j - 1) &&
          d[i - 2][j - 2] + 1 < min) {
        min = d[i - 2][j - 2] + 1;
      }
      d[i][j] = min;
    }
  }
  return d[m][n];
}

/// The ASCII form of one lowercased character [code], as
/// [normaliseForSearch] folds it (`é` → `e`, `ß` → `ss`).
String foldCharacter(int code) => _folded[code] ?? String.fromCharCode(code);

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

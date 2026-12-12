import "dart:math";

/// Where the tabs of the floating tab bar sit, laid out as Apple's (measured
/// on the iOS 26 simulator with a SwiftUI `TabView`): each tab's platter
/// fits its label, the platters fill the row side by side, overlapping their
/// neighbours by the same amount, and each icon sits in the middle of its
/// platter. So a long label takes more room than a short one.
///
/// All in the row's coordinates, from the left.
class TabBarLayout {
  /// The platters' widths.
  final List<double> widths;

  /// The middles of the platters, and of the icons and labels on them.
  final List<double> centres;

  /// Where one tab's room for taps (and for a finger sliding over the bar)
  /// ends and the next one's starts: halfway between two icons. The first is
  /// 0 and the last the row's width, so there is one more than there are
  /// tabs.
  final List<double> bounds;

  /// How wide each label may be; a longer one is cut short with an
  /// ellipsis (only with large text).
  final List<double> labelWidths;

  const TabBarLayout({
    required this.widths,
    required this.centres,
    required this.bounds,
    required this.labelWidths,
  });

  int get count => centres.length;

  /// The tab whose room holds [x]; left of the first the first, right of
  /// the last the last.
  int tabAt(double x) {
    var i = 0;
    while (i < count - 1 && x >= bounds[i + 1]) {
      i++;
    }
    return i;
  }
}

/// The platter's least width: native has 72.5 in its wider capsule.
const _tabPlatterMinWidth = 69.0;

/// Room on either side of a label in its platter, together (15.5 a side).
const _tabPlatterPadding = 31.0;

/// The least room on either side of a label, together, once large text
/// has squeezed the platters: beyond that the labels are cut short.
const tabPlatterMinPadding = 12.0;

/// How far the platters keep from the row's ends: 5 from the capsule's
/// edge, the row being 4 inside it.
const tabPlatterInset = 1.0;

/// Lays out tabs whose labels are [labelWidths] wide (measured with the text
/// scale) in a row [rowWidth] wide.
///
/// Each platter is `max(69, label + 31)` wide; together they fill the row
/// less [tabPlatterInset] at either end, overlapping evenly. As labels get
/// longer (another language, large text) the overlap grows; it never covers
/// a neighbour's label. Where it would, the platters give way, one step at a
/// time and only as far as needed: first the least width goes (short labels
/// get platters that fit them), then the room round the labels, down to
/// [tabPlatterMinPadding]; only then are the longest labels cut to one width
/// and ellipsised.
TabBarLayout tabBarLayout(List<double> labelWidths, double rowWidth) {
  final n = labelWidths.length;
  final room = rowWidth - 2 * tabPlatterInset;

  List<double> labels(double cap) => [for (final w in labelWidths) min(w, cap)];
  List<double> fit(List<double> labels, double least, double padding) => [
    for (final w in labels) max(least, w + padding),
  ];
  double overlap(List<double> widths) =>
      n < 2 ? 0 : (widths.fold(0.0, (a, b) => a + b) - room) / (n - 1);
  // A platter's end may reach a neighbour's room up to that neighbour's
  // label, no further.
  bool clear(double least, double padding, double cap) {
    final l = labels(cap);
    final w = fit(l, least, padding);
    final o = overlap(w);
    for (var i = 0; i < n; i++) {
      if (o > (w[i] - l[i]) / 2 + 1e-9) return false;
    }
    return true;
  }

  // The largest value in [lo, hi] that [ok] holds for (each step only gets
  // clearer as its value goes down); lo if none.
  double largest(bool Function(double) ok, double lo, double hi) {
    if (ok(hi)) return hi;
    for (var i = 0; i < 40; i++) {
      final mid = (lo + hi) / 2;
      ok(mid) ? lo = mid : hi = mid;
    }
    return lo;
  }

  var least = _tabPlatterMinWidth;
  var padding = _tabPlatterPadding;
  var cap = double.infinity;
  if (!clear(least, padding, cap)) {
    least = largest((v) => clear(v, padding, cap), 0, least);
    if (!clear(least, padding, cap)) {
      padding = largest(
        (v) => clear(least, v, cap),
        tabPlatterMinPadding,
        padding,
      );
      if (!clear(least, padding, cap)) {
        cap = largest(
          (v) => clear(least, padding, v),
          0,
          labelWidths.fold(0.0, max),
        );
      }
    }
  }

  final shown = labels(cap);
  final widths = fit(shown, least, padding);
  final o = overlap(widths);
  final centres = <double>[];
  var start = tabPlatterInset;
  for (var i = 0; i < n; i++) {
    centres.add(start + widths[i] / 2);
    start += widths[i] - o;
  }
  return TabBarLayout(
    widths: widths,
    centres: centres,
    bounds: [
      0,
      for (var i = 1; i < n; i++) (centres[i - 1] + centres[i]) / 2,
      rowWidth,
    ],
    labelWidths: shown,
  );
}

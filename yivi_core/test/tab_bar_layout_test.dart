import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/screens/home/widgets/tab_bar_layout.dart";

/// The row inside the floating capsule on a 390 wide phone: 276 less 4 at
/// either end.
const _row = 268.0;

void expectFills(TabBarLayout layout, {double row = _row}) {
  // The first and last platters 1 in from the row's ends (5 from the
  // capsule's).
  expect(layout.centres.first - layout.widths.first / 2, closeTo(1, 1e-9));
  expect(layout.centres.last + layout.widths.last / 2, closeTo(row - 1, 1e-9));
  // Each icon in the middle of its platter, the platters overlapping
  // evenly.
  final overlaps = [
    for (var i = 1; i < layout.count; i++)
      (layout.centres[i - 1] + layout.widths[i - 1] / 2) -
          (layout.centres[i] - layout.widths[i] / 2),
  ];
  for (final o in overlaps) {
    expect(o, closeTo(overlaps.first, 1e-9));
  }
  // Taps: halfway between two icons.
  expect(layout.bounds.first, 0);
  expect(layout.bounds.last, row);
  for (var i = 1; i < layout.count; i++) {
    expect(
      layout.bounds[i],
      closeTo((layout.centres[i - 1] + layout.centres[i]) / 2, 1e-9),
    );
  }
}

/// No platter covers a neighbour's label.
void expectLabelsClear(TabBarLayout layout) {
  for (var i = 0; i < layout.count; i++) {
    final right = layout.centres[i] + layout.widths[i] / 2;
    final left = layout.centres[i] - layout.widths[i] / 2;
    if (i + 1 < layout.count) {
      expect(
        right,
        lessThanOrEqualTo(
          layout.centres[i + 1] - layout.labelWidths[i + 1] / 2 + 1e-6,
        ),
      );
    }
    if (i > 0) {
      expect(
        left,
        greaterThanOrEqualTo(
          layout.centres[i - 1] + layout.labelWidths[i - 1] / 2 - 1e-6,
        ),
      );
    }
  }
}

// The labels' widths at 10.5 semibold Open Sans, as the app measures them.
const _english = [24.03, 37.54, 65.01, 26.67];
const _dutch = [48.98, 45.06, 57.99, 26.31];

void main() {
  test("English: each platter fits its label, at least 69", () {
    final layout = tabBarLayout(_english, _row);
    expect(layout.widths, [69, 69, 96.01, 69].map((w) => closeTo(w, 1e-9)));
    expectFills(layout);
    expectLabelsClear(layout);
    // About 12 overlap, as natively about 10.
    final overlap = (layout.widths.reduce((a, b) => a + b) - (_row - 2)) / 3;
    expect(overlap, closeTo(12.3, 0.1));
    // Data's and More's platters concentric with the capsule's ends.
    expect(layout.centres.first, 35.5);
    expect(layout.centres.last, _row - 35.5);
    // Notifications takes more room, so Activity sits closer to Data.
    expect(
      layout.centres[1] - layout.centres[0],
      lessThan(layout.centres[2] - layout.centres[1]),
    );
    expect(layout.labelWidths, _english);
  });

  test("Dutch: the labels whole; Meer's platter gives a little so no "
      "platter covers a neighbour's label", () {
    final layout = tabBarLayout(_dutch, _row);
    expectFills(layout);
    expectLabelsClear(layout);
    expect(layout.labelWidths, _dutch);
    expect(layout.widths[0], closeTo(_dutch[0] + 31, 1e-9));
    expect(layout.widths[2], closeTo(_dutch[2] + 31, 1e-9));
    expect(layout.widths[3], lessThan(69));
    expect(layout.widths[3], greaterThan(67));
  });

  test("taps and the finger: the tab whose room holds the point", () {
    final layout = tabBarLayout(_english, _row);
    expect(layout.tabAt(-40), 0);
    expect(layout.tabAt(layout.bounds[1] - 0.01), 0);
    expect(layout.tabAt(layout.bounds[1]), 1);
    expect(layout.tabAt(layout.centres[2]), 2);
    expect(layout.tabAt(_row + 60), 3);
  });

  test("larger text: the platters close in round the labels, which stay "
      "whole", () {
    final labels = [for (final w in _english) w * 1.4];
    final layout = tabBarLayout(labels, _row);
    expectFills(layout);
    expectLabelsClear(layout);
    expect(layout.labelWidths, labels);
    for (var i = 0; i < labels.length; i++) {
      expect(layout.widths[i], lessThan(labels[i] + 31));
      expect(
        layout.widths[i],
        greaterThanOrEqualTo(labels[i] + tabPlatterMinPadding - 1e-6),
      );
    }
  });

  test("long labels (largest text): cut short, never under a neighbour's "
      "platter", () {
    final labels = [60.0, 90.0, 150.0, 70.0];
    final layout = tabBarLayout(labels, _row);
    expectFills(layout);
    expectLabelsClear(layout);
    // The longest are cut to one width; shorter ones keep theirs.
    final cut = layout.labelWidths.reduce((a, b) => a > b ? a : b);
    for (var i = 0; i < labels.length; i++) {
      expect(
        layout.labelWidths[i],
        labels[i] <= cut ? labels[i] : closeTo(cut, 1e-6),
      );
    }
    expect(cut, lessThan(150));
  });

  test("a wider row: the platters spread, still from end to end", () {
    final layout = tabBarLayout(_english, 400);
    expectFills(layout, row: 400);
    expectLabelsClear(layout);
  });
}

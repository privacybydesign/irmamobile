part of "activity_tab.dart";

/// The space above the log: [top] high, and scrolled, [pinned] of it stays
/// (under the bar), so the day headers stick under it.
class _TopSpace extends SliverPersistentHeaderDelegate {
  final double top;
  final double pinned;

  const _TopSpace({required this.top, required this.pinned});

  @override
  double get maxExtent => top;

  @override
  double get minExtent => pinned;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      const SizedBox.expand();

  @override
  bool shouldRebuild(_TopSpace old) => old.top != top || old.pinned != pinned;
}

/// A day's header, on the page colour: it sticks under the bar while its
/// rows scroll, and the next day's pushes it away. With [joinsBar],
/// as soon as a row goes under it, it takes the colour of the bar's band,
/// with a hairline between the bar and it.
class _DayHeader extends SliverPersistentHeaderDelegate {
  final String title;
  final YiviPalette palette;
  final TextScaler textScaler;
  final bool joinsBar;

  const _DayHeader({
    required this.title,
    required this.palette,
    required this.textScaler,
    this.joinsBar = false,
  });

  double get _height => YiviSpace.x16 + textScaler.scale(24) + _below;

  /// Between the day and its first row.
  static const double _below = 10;

  /// The hairline between the bar and a day stuck under it: black at 10 %
  /// (light) or white at 13 % (dark), as the iOS scroll edge.
  static const _line = Color(0x1A000000);
  static const _lineDark = Color(0x21FFFFFF);

  @override
  double get maxExtent => _height;

  @override
  double get minExtent => _height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    // A row under it, from its first point: held under the bar
    // ([overlaps]) is when its first row starts to go under it. In a day's
    // group [shrinkOffset] only grows once that row has gone all the way.
    final under = joinsBar && (overlaps || shrinkOffset > 0);
    final header = ColoredBox(
      color: under ? ScrollEdgeBand.fill(palette) : palette.background,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          YiviSpace.x16,
          YiviSpace.x16,
          YiviSpace.x16,
          _below,
        ),
        child: Semantics(
          header: true,
          container: true,
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: palette.display(18).copyWith(height: 24 / 18),
          ),
        ),
      ),
    );
    if (!under) return header;
    // Over the fill, one device pixel: the text does not move for it.
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: palette.isDark ? _lineDark : _line,
            width: 1 / MediaQuery.devicePixelRatioOf(context),
          ),
        ),
      ),
      child: header,
    );
  }

  @override
  bool shouldRebuild(_DayHeader old) =>
      old.title != title ||
      old.palette != palette ||
      old.textScaler != textScaler ||
      old.joinsBar != joinsBar;
}

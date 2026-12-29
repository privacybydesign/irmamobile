part of "home_navigation.dart";

/// The navigation of every wide screen (a phone held sideways, a tablet
/// either way up): a rail with the tabs. On iOS the floating tab bar of a
/// phone held upright, stood on its end: the same glass, the same grey
/// platter under the open tab lifting into the same lens, top to bottom,
/// the icons over their labels; the Scan QR button stands loose in the
/// corner below it ([HomeScanButton.railFreeSize]).
/// On Android it is docked to the left edge, full height, the tabs at its
/// top and the Scan QR button at its bottom.
class HomeRail extends StatelessWidget {
  final HomeTab selectedTab;
  final ValueChanged<HomeTab> onChangeTab;
  final bool docked;

  /// The glass rail's height ([heightIn]).
  final double railHeight;

  const HomeRail({
    super.key,
    required this.selectedTab,
    required this.onChangeTab,
    required this.docked,
    this.railHeight = height,
  });

  /// The glass rail's height with [room] for it: all of it, so the tabs
  /// stand apart and a platter is high enough to hold a long name between
  /// its round ends; at least [height], at most [maxHeight].
  static double heightIn(double room) => room.clamp(height, maxHeight);

  /// The highest glass rail: platters 72 high.
  static const double maxHeight = height + 4 * (72 - tabHeight);

  /// The glass rail's width and least height; the docked one is [dockedWidth]
  /// wide, plus the screen's inset on that side, and full height.
  static const double width = 75;
  static const double height = 236;
  static const double dockedWidth = 80;

  /// A tab's height: on the lowest glass rail its platter's, 63 wide;
  /// docked.
  static const double tabHeight = 54;
  static const double dockedTabHeight = 52;

  /// The glass rail's tabs: their platters this far in from its edge, and
  /// apart.
  static const double _platterWidth = 63;
  static const double _tabGap = 2;

  /// Where the docked rail's tabs start, below the status bar.
  static const double dockedTabsTop = 34;

  @override
  Widget build(BuildContext context) =>
      docked ? _dockedRail(context) : _glass(context);

  /// The floating tab bar upright ([_FloatingTabBar], [Axis.vertical]): the
  /// same glass, lens and springs, along the column of tabs.
  Widget _glass(BuildContext context) => _FloatingTabBar(
    selectedTab: selectedTab,
    onChangeTab: onChangeTab,
    axis: Axis.vertical,
    railHeight: railHeight,
  );

  /// The glass rail's column of tabs, [_rowInset] from the capsule's ends:
  /// so its platters are 7 in, as the row's are 5 in on the floating tab
  /// bar.
  static const _rowInset = _endGap - tabPlatterInset;

  /// The platter's height on a glass rail [railHeight] high: well over a
  /// tab's share of it, so a long name fits between its round ends; the
  /// first and last platters still end 7 from the capsule's ends.
  static double platterHeight(double railHeight) =>
      ((railHeight - 2 * _endGap) * 0.31).clamp(tabHeight, 84);

  /// Between the capsule's ends and the first and last platters.
  static const double _endGap = (height - 4 * tabHeight - 3 * _tabGap) / 2;

  /// The tabs of a glass rail [railHeight] high, top to bottom in its
  /// column: the first and last platters at its ends, the tabs evenly
  /// between them (a platter reaches into its neighbours' room; there is
  /// only ever one), each tab's room halfway to the next.
  static TabBarLayout _glassLayout(double railHeight) {
    const count = 4;
    final platter = platterHeight(railHeight);
    final apart = (railHeight - 2 * _endGap - platter) / (count - 1);
    final centres = [
      for (var i = 0; i < count; i++) tabPlatterInset + platter / 2 + i * apart,
    ];
    return TabBarLayout(
      widths: List.filled(count, platter),
      centres: centres,
      bounds: [
        0,
        for (var i = 1; i < count; i++) (centres[i - 1] + centres[i]) / 2,
        railHeight - 2 * _rowInset,
      ],
      labelWidths: List.filled(count, _platterWidth),
    );
  }

  static TextStyle _labelStyle(YiviPalette palette) =>
      palette.body(10, weight: FontWeight.w600).copyWith(height: 14 / 10);

  Widget _dockedRail(BuildContext context) {
    final palette = YiviPalette.of(context);
    final padding = MediaQuery.paddingOf(context);
    final index = homeTabs.indexWhere((t) => t.$1 == selectedTab);
    return Container(
      padding: EdgeInsets.only(left: padding.left),
      decoration: _docked(palette),
      child: Column(
        children: [
          SizedBox(height: padding.top + dockedTabsTop),
          Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
                children: [
                  for (final (tab, labelKey, activeIcon, icon) in homeTabs)
                    SizedBox(
                      height: dockedTabHeight,
                      child: _Tab(
                        key: Key("nav_button_${tab.name}"),
                        label: context.tr(labelKey),
                        icon: tab == selectedTab ? activeIcon : icon,
                        selected: tab == selectedTab,
                        dot: tabDotOf(tab),
                        labelSize: 10,
                        onTap: () => onChangeTab(tab),
                      ),
                    ),
                ],
              ),
              AnimatedPositioned(
                duration: HomeNavigation._slide(context),
                curve: YiviMotion.ease,
                left: 0,
                top: dockedTabHeight * index + (dockedTabHeight - 24) / 2,
                width: HomeNavigation.lineThickness,
                height: 24,
                child: const _Line(edge: AxisDirection.left),
              ),
            ],
          ),
          const Spacer(),
          // In the corner, 16 from the bottom, under the thumb.
          Padding(
            padding: EdgeInsets.only(
              bottom: padding.bottom + HomeScanButton.cornerGap,
            ),
            child: const HomeScanButton(),
          ),
        ],
      ),
    );
  }
}

/// A glass rail's tab: its icon, 24, over its label, 10 semibold, 3 apart.
class _RailFace extends StatelessWidget {
  final TabGlyph icon;
  final TabDot? dot;
  final String label;
  final Color color;
  final TextStyle style;

  const _RailFace({
    required this.icon,
    required this.dot,
    required this.label,
    required this.color,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 3,
      children: [
        TabIcon(icon: icon, color: color, dot: dot, size: 24, ring: false),
        Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          // The same size at any system text size, as iOS's tab bars.
          textScaler: TextScaler.noScaling,
          style: style.copyWith(color: color),
        ),
      ],
    );
  }
}

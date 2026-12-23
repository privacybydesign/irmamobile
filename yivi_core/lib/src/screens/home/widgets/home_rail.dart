part of "home_navigation.dart";

/// The navigation of every wide screen (a phone held sideways, a tablet
/// either way up): a rail with the tabs. On iOS a capsule of glass, as the
/// floating tab bar of a phone held upright: the same glass, the same grey
/// platter under the open tab, the icons over their labels; the Scan QR
/// button stands loose in the corner below it ([HomeScanButton.railFreeSize]).
/// On Android it is docked to the left edge, full height, the tabs at its
/// top and the Scan QR button at its bottom.
class HomeRail extends StatelessWidget {
  final HomeTab selectedTab;
  final ValueChanged<HomeTab> onChangeTab;
  final bool docked;

  const HomeRail({
    super.key,
    required this.selectedTab,
    required this.onChangeTab,
    required this.docked,
  });

  /// The glass rail's width and height; the docked one is [dockedWidth]
  /// wide, plus the screen's inset on that side, and full height.
  static const double width = 75;
  static const double height = 236;
  static const double dockedWidth = 80;

  /// A tab's height: on the glass rail its platter's, 63 wide; docked.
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

  Widget _glass(BuildContext context) {
    final palette = YiviPalette.of(context);
    final index = homeTabs.indexWhere((t) => t.$1 == selectedTab);
    const count = 4;
    const tabsHeight = count * tabHeight + (count - 1) * _tabGap;
    const top = (height - tabsHeight) / 2;
    const side = (width - _platterWidth) / 2;
    final labelStyle = palette
        .body(10, weight: FontWeight.w600)
        .copyWith(height: 14 / 10);
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // The capsule of the floating tab bar, upright: glass, its shadow
          // only round it.
          Positioned.fill(
            child: CustomPaint(
              painter: _CapsuleShadowPainter(YiviEdges.floatingShadow(palette)),
            ),
          ),
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(width / 2),
              child: BackdropFilter(
                key: const Key("nav_rail_glass"),
                filter: _glassFilter,
                child: CustomPaint(
                  painter: _CapsulePainter(
                    palette,
                    // Increase Contrast: no see-through.
                    solid: MediaQuery.highContrastOf(context),
                  ),
                ),
              ),
            ),
          ),
          // The platter under the open tab, sliding to the one picked.
          AnimatedPositioned(
            duration: HomeNavigation._slide(context),
            curve: YiviMotion.ease,
            left: side,
            top: top + index * (tabHeight + _tabGap),
            width: _platterWidth,
            height: tabHeight,
            child: IgnorePointer(
              child: DecoratedBox(
                key: const Key("nav_tab_platter"),
                decoration: ShapeDecoration(
                  color: palette.tabPlatter,
                  shape: StadiumBorder(
                    side: BorderSide(color: palette.tabPlatterEdge),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: side,
            top: top,
            width: _platterWidth,
            child: Column(
              spacing: _tabGap,
              children: [
                for (final (tab, labelKey, activeIcon, icon) in homeTabs)
                  SizedBox(
                    height: tabHeight,
                    child: _Tab(
                      key: Key("nav_button_${tab.name}"),
                      label: context.tr(labelKey),
                      icon: icon,
                      selected: tab == selectedTab,
                      dot: tabDotOf(tab),
                      onTap: () => onChangeTab(tab),
                      // As the floating tab bar draws its tabs: filled
                      // icons but Activity's, ink, the open one rose.
                      face: _RailFace(
                        icon: tab == HomeTab.activity ? icon : activeIcon,
                        dot: tabDotOf(tab),
                        label: context.tr(labelKey),
                        color: tab == selectedTab
                            ? palette.selectedTab
                            : palette.tabInk,
                        style: labelStyle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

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

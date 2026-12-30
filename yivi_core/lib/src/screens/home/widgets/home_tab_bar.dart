part of "home_navigation.dart";

/// The tab bar of a phone held upright: on iOS a capsule floating over the
/// content with the four tabs, and the round Scan QR button on its own beside
/// it ([_FloatingTabBar]); on Android a bar docked to the bottom, under the
/// system's buttons or gesture handle, with the four tabs, a divider, and
/// the Scan QR button at its right end.
class HomeTabBar extends StatefulWidget {
  final HomeTab selectedTab;
  final ValueChanged<HomeTab> onChangeTab;
  final bool docked;

  const HomeTabBar({
    super.key,
    required this.selectedTab,
    required this.onChangeTab,
    required this.docked,
  });

  /// The floating capsule's height, and the Scan button's beside it.
  static const double floatingHeight = 62;

  /// The docked bar's height above the system's inset.
  static const double dockedHeight = 66;

  @override
  State<HomeTabBar> createState() => _HomeTabBarState();
}

class _HomeTabBarState extends State<HomeTabBar> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Off once a page covers home, on again as it goes; a menu or a sheet
    // over home leaves it on (a sheet has the band in its own colour).
    final shown = widget.docked && TickerMode.valuesOf(context).enabled;
    HomeNavigation._report(this, shown: shown);
  }

  @override
  void dispose() {
    HomeNavigation._report(this, shown: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.docked) {
      return _FloatingTabBar(
        selectedTab: widget.selectedTab,
        onChangeTab: widget.onChangeTab,
      );
    }
    final palette = YiviPalette.of(context);
    final padding = MediaQuery.viewPaddingOf(context);
    return Container(
      height: HomeTabBar.dockedHeight + padding.bottom,
      // The Scan button 16 in from the edge, as the page's content.
      padding: EdgeInsets.only(
        left: padding.left + 4,
        right: padding.right + 16,
        bottom: padding.bottom,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabRow(
              selectedTab: widget.selectedTab,
              onChangeTab: widget.onChangeTab,
            ),
          ),
          const SizedBox(width: YiviSpace.x8),
          const HomeScanButton(),
        ],
      ),
    );
  }
}

/// The docked bar's four tabs side by side, each taking its own taps, with
/// the selected one's line on the bar's top edge, sliding to the tab picked.
class _TabRow extends StatelessWidget {
  final HomeTab selectedTab;
  final ValueChanged<HomeTab> onChangeTab;

  const _TabRow({required this.selectedTab, required this.onChangeTab});

  static const _lineWidth = 28.0;

  @override
  Widget build(BuildContext context) {
    final count = homeTabs.length;
    final index = homeTabs.indexWhere((t) => t.$1 == selectedTab);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // The place of the selected tab, counted from the left.
    final place = rtl ? count - 1 - index : index;
    return LayoutBuilder(
      builder: (context, constraints) {
        final tabWidth = constraints.maxWidth / count;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Row(
              children: [
                for (final (tab, labelKey, activeIcon, icon) in homeTabs)
                  Expanded(
                    child: _Tab(
                      key: Key("nav_button_${tab.name}"),
                      label: context.tr(labelKey),
                      icon: tab == selectedTab ? activeIcon : icon,
                      selected: tab == selectedTab,
                      dot: tabDotOf(tab),
                      onTap: () => onChangeTab(tab),
                    ),
                  ),
              ],
            ),
            AnimatedPositioned(
              duration: HomeNavigation._slide(context),
              curve: YiviMotion.ease,
              top: 0,
              left: tabWidth * place + (tabWidth - _lineWidth) / 2,
              width: _lineWidth,
              height: HomeNavigation.lineThickness,
              child: const _Line(edge: AxisDirection.up),
            ),
          ],
        );
      },
    );
  }
}

/// The selected tab's line, square on the [edge] it sits on.
class _Line extends StatelessWidget {
  final AxisDirection edge;

  const _Line({required this.edge});

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(HomeNavigation.lineThickness);
    return IgnorePointer(
      child: DecoratedBox(
        key: const Key("nav_selected_line"),
        decoration: BoxDecoration(
          color: YiviPalette.of(context).primary,
          borderRadius: switch (edge) {
            AxisDirection.up => const BorderRadius.vertical(bottom: r),
            AxisDirection.left => const BorderRadius.horizontal(right: r),
            _ => BorderRadius.zero,
          },
        ),
      ),
    );
  }
}

/// One tab: its icon over its label, rose when selected; or the [face]
/// given (the floating tab bar draws its own).
class _Tab extends StatelessWidget {
  final String label;
  final TabGlyph icon;
  final bool selected;
  final TabDot? dot;

  /// 12, as in the docked bar; the docked rail has smaller labels.
  /// Unused with a [face].
  final double labelSize;
  final Widget? face;

  /// Whether the tab takes taps itself; the floating tab bar's tabs leave
  /// them to the bar ([_FloatingTabBar]) and only offer [onTap] to assistive
  /// technology.
  final bool handlesTaps;
  final VoidCallback onTap;

  const _Tab({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.dot,
    this.labelSize = 12,
    this.face,
    this.handlesTaps = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final color = selected ? palette.selectedTab : palette.text;
    final content =
        face ??
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: YiviSpace.x2,
          children: [
            TabIcon(icon: icon, color: color, dot: dot),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              // The same size at any system text size, as iOS's tab bars.
              textScaler: TextScaler.noScaling,
              style: palette
                  .body(
                    labelSize,
                    weight: selected ? FontWeight.w600 : FontWeight.w500,
                  )
                  .copyWith(color: color, height: 14 / labelSize),
            ),
          ],
        );
    // More, while setting up is unfinished: "More, 1 thing to do", as its
    // dot shows.
    if (dot == TabDot.setup) {
      return Consumer(
        builder: (context, ref, _) => _semantics(
          context,
          content,
          ref.watch(setupUnfinishedProvider)
              ? "$label, ${context.tr("secure.finish.todo")}"
              : label,
        ),
      );
    }
    return _semantics(context, content, label);
  }

  Widget _semantics(BuildContext context, Widget content, String label) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      container: true,
      onTap: onTap,
      child: handlesTaps
          ? PressScale(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: content,
              ),
            )
          : content,
    );
  }
}

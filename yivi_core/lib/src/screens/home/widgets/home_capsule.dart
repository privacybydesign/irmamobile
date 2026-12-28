part of "home_navigation.dart";

/// The navigation of a tablet, either way up: the tabs by name in a capsule
/// of glass at the top of the window, in the middle, as iPadOS has its tab
/// bar. The same glass as the floating tab bar of a phone held upright and
/// the same grey platter under the open tab; no icons. The Scan QR button
/// stands loose in the bottom right corner ([HomeScanButton.cornerSize]).
class HomeCapsule extends StatelessWidget {
  final HomeTab selectedTab;
  final ValueChanged<HomeTab> onChangeTab;

  const HomeCapsule({
    super.key,
    required this.selectedTab,
    required this.onChangeTab,
  });

  static const double height = 44;

  /// Its room above and below, under the status bar.
  static const double gap = 8;

  /// What it takes of the window's top, under the status bar: the columns
  /// start below it.
  static const double zone = gap + height + gap;

  /// The platters this far in from the capsule's edge.
  static const double _inset = 4;

  /// A label's room at either side in its platter.
  static const double _labelSide = 16;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final style = palette
        .display(14, weight: FontWeight.w600)
        .copyWith(height: 18 / 14);
    final labels = [for (final t in homeTabs) context.tr(t.$2)];
    // Every tab as wide as the longest name: the platter slides, its size
    // stays.
    var widest = 0.0;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        maxLines: 1,
      )..layout();
      widest = max(widest, painter.width);
      painter.dispose();
    }
    // Never wider than the window, 16 from its sides: a long name in a
    // narrow window is drawn smaller ([_CapsuleFace]).
    final room = MediaQuery.sizeOf(context).width - 2 * YiviSpace.x16;
    final tabWidth = min(
      (widest + 2 * _labelSide).ceilToDouble(),
      ((room - 2 * _inset) / homeTabs.length).floorToDouble(),
    );
    final index = homeTabs.indexWhere((t) => t.$1 == selectedTab);
    return SizedBox(
      key: const Key("home_capsule"),
      width: homeTabs.length * tabWidth + 2 * _inset,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _CapsuleShadowPainter(YiviEdges.floatingShadow(palette)),
            ),
          ),
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(height / 2),
              child: BackdropFilter(
                key: const Key("nav_capsule_glass"),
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
            left: _inset + index * tabWidth,
            top: _inset,
            width: tabWidth,
            height: height - 2 * _inset,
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
            left: _inset,
            top: 0,
            bottom: 0,
            child: Row(
              // A tab is as high as the capsule, for a screen reader too.
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, (tab, _, _, icon)) in homeTabs.indexed)
                  SizedBox(
                    width: tabWidth,
                    child: _Tab(
                      key: Key("nav_button_${tab.name}"),
                      label: labels[i],
                      icon: icon,
                      selected: tab == selectedTab,
                      dot: tabDotOf(tab),
                      onTap: () => onChangeTab(tab),
                      face: _CapsuleFace(
                        label: labels[i],
                        dot: tabDotOf(tab),
                        style: style.copyWith(
                          color: tab == selectedTab
                              ? palette.selectedTab
                              : palette.tabInk,
                        ),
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
}

/// [child] in the middle of its tab, smaller when the tab is narrower than
/// the name with its room at the sides.
Widget _fitted(Widget child) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 10),
  child: FittedBox(fit: BoxFit.scaleDown, child: child),
);

/// A capsule's tab: its name, with a small primary dot at its top right
/// while there is something for it ([TabDot]).
class _CapsuleFace extends StatelessWidget {
  final String label;
  final TabDot? dot;
  final TextStyle style;

  const _CapsuleFace({
    required this.label,
    required this.dot,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      maxLines: 1,
      softWrap: false,
      // The same size at any system text size, as iOS's tab bars.
      textScaler: TextScaler.noScaling,
      style: style,
    );
    final dot = this.dot;
    if (dot == null) return _fitted(text);
    final palette = YiviPalette.of(context);
    return _fitted(
      Consumer(
        builder: (context, ref, _) {
          final shown = switch (dot) {
            TabDot.unread => switch (ref.watch(notificationsProvider)) {
              NotificationsLoaded(:final hasUnread) => hasUnread,
              _ => false,
            },
            TabDot.setup => ref.watch(setupUnfinishedProvider),
          };
          return Stack(
            clipBehavior: Clip.none,
            children: [
              text,
              if (shown)
                Positioned(
                  key: Key("tab_dot_${dot.name}"),
                  top: 0,
                  right: -8,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: palette.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

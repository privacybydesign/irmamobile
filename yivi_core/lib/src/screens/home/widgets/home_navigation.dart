import "dart:math";
import "dart:ui" as ui;

import "package:flutter/gestures.dart" show kTouchSlop;
import "package:flutter/physics.dart" show SpringDescription, SpringSimulation;
import "package:flutter/rendering.dart"
    show BackdropFilterLayer, BoxHitTestEntry, BoxHitTestResult, RenderClipPath;
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_svg/flutter_svg.dart";
import "package:material_ui/material_ui.dart";

import "../../../providers/email_linking_provider.dart";
import "../../../theme/yivi_edges.dart";
import "../../../theme/yivi_motion.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/i18n.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/buttons/press_scale.dart";
import "../../notifications/notifications_provider.dart";
import "../../scanner/open_qr_scanner.dart";
import "home_tab.dart";
import "tab_bar_layout.dart";

part "floating_tab_bar.dart";
part "home_capsule.dart";
part "home_rail.dart";
part "home_tab_bar.dart";
part "tab_bar_glass.dart";
part "tab_bar_springs.dart";

/// The home screen's navigation, one look on both platforms: the same tabs
/// in the same order, the selected one marked by a short rose line on the
/// bar's edge, and the round Scan QR button at the end. Only the container
/// follows the platform: floating on iOS, docked to the screen's edge on
/// Android ([HomeNavigation.docked]). The floating tab bar of a phone held
/// upright is iOS's own: a platter under the open tab, Scan beside it.
abstract final class HomeNavigation {
  /// Docked to the screen's edge (Android, with buttons and with gestures)
  /// rather than floating over the content (iOS).
  static bool docked(BuildContext context) => !isIOSTheme(context);

  /// Whether a docked bar is on screen, at the bottom, with nothing over it:
  /// it ends on Android's navigation buttons then, and what
  /// SystemNavigationBarStyle puts behind them takes the bar's colour.
  static final bottomBarShown = ValueNotifier(false);

  /// The docked bars on screen now (a bar is built anew when the layout
  /// changes, the old one going as the new one comes).
  static final _shownBy = <Object>{};

  /// Notes whether [bar] is a docked bar on screen, and passes it on once
  /// the frame is done: not while the tree is being built or torn down.
  static void _report(Object bar, {required bool shown}) {
    shown ? _shownBy.add(bar) : _shownBy.remove(bar);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => bottomBarShown.value = _shownBy.isNotEmpty,
    );
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// The selected tab's line: 3 thick, on the bar's edge, square there and
  /// rounded on the inside.
  static const double lineThickness = 3;

  static Duration _slide(BuildContext context) =>
      YiviMotion.duration(context, YiviMotion.quick);
}

/// The tabs: the label's key, the selected icon and the other one.
const homeTabs = [
  (
    HomeTab.data,
    "home.nav_bar.data",
    TabGlyph.icon(Icons.person),
    TabGlyph.icon(Icons.person_outline),
  ),
  (
    HomeTab.activity,
    "home.nav_bar.activity",
    TabGlyph.filledHistory,
    TabGlyph.icon(Icons.history),
  ),
  (
    HomeTab.notifications,
    "home.nav_bar.notifications",
    TabGlyph.icon(Icons.notifications),
    TabGlyph.icon(Icons.notifications_outlined),
  ),
  // Three lines, not the … of the Data tab's menu.
  (
    HomeTab.more,
    "home.nav_bar.more",
    TabGlyph.icon(Icons.menu_rounded),
    TabGlyph.icon(Icons.menu_rounded),
  ),
];

/// A tab's icon: a Material [icon], or a drawn [path] (24 × 24) for one
/// Material lacks.
class TabGlyph {
  final IconData? icon;
  final String? path;

  const TabGlyph.icon(IconData this.icon) : path = null;

  const TabGlyph._path(String this.path) : icon = null;

  /// Activity, selected: the history arrow around a solid clock face with
  /// its hands cut out, as filled as the other selected icons.
  static const filledHistory = TabGlyph._path(
    "M13 3c-4.97 0-9 4.03-9 9H1l3.89 3.89.07.14L9 12H6c0-3.87 3.13-7 7-7s7 "
    "3.13 7 7-3.13 7-7 7c-1.93 0-3.68-.79-4.94-2.06l-1.42 1.42C8.27 19.99 "
    "10.51 21 13 21c4.97 0 9-4.03 9-9s-4.03-9-9-9z"
    "M13 6.3a5.7 5.7 0 1 1 0 11.4a5.7 5.7 0 1 1 0-11.4z"
    "M12.1 8.6v4.6l3.75 2.23.62-1.04-3.07-1.83V8.6h-1.3z",
  );

  Widget build(Color color, double size) {
    final path = this.path;
    if (path == null) return Icon(icon, size: size, color: color);
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
      '<path fill-rule="evenodd" d="$path"/></svg>',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      excludeFromSemantics: true,
    );
  }
}

/// The round Scan QR button beside the floating tab bar, in the docked bar
/// and in the rail: the faceted red of the app's primary action
/// ([PrimaryRoundButton]). In the docked bar and the rail no shadow of its
/// own: they have one; beside the floating bar it takes [shadows].
class HomeScanButton extends StatelessWidget {
  final double size;
  final List<BoxShadow>? shadows;

  /// How it answers a press: as the primary action in the rail, or (beside
  /// the floating tab bar) growing, as the bar swells under a finger.
  final double pressScale;

  const HomeScanButton({
    super.key = const Key("nav_button_scanner"),
    this.size = railSize,
    this.shadows,
    this.pressScale = PressScale.button,
  });

  /// Beside the floating tab bar it grows this much while pressed.
  static const double barPressScale = 1.12;

  /// In the docked bar and the docked rail.
  static const double railSize = 56;

  /// Loose in the corner beside the glass rail: as wide as the rail.
  static const double railFreeSize = HomeRail.width;

  /// Loose in a tablet's bottom right corner, under the capsule's columns.
  static const double cornerSize = 68;

  /// Beside a rail, this far from the window's bottom edge.
  static const double cornerGap = 16;

  /// Beside the floating tab bar, as high as the bar.
  static const double barSize = HomeTabBar.floatingHeight;

  @override
  Widget build(BuildContext context) => PrimaryRoundButton(
    icon: Icons.qr_code_scanner_rounded,
    size: size,
    // As big in its circle as on the scan button before (42 in 72).
    iconSize: size * 0.58,
    label: context.tr("home.nav_bar.scan_qr"),
    shadows: shadows,
    pressScale: pressScale,
    onPressed: () => openQrCodeScanner(context),
  );
}

/// Why a tab's icon may have a dot: unread notifications (the bell), or
/// setting up that is not finished (More: no e-mail address linked).
enum TabDot { unread, setup }

/// The dot [tab]'s icon can have, if any.
TabDot? tabDotOf(HomeTab tab) => switch (tab) {
  HomeTab.notifications => TabDot.unread,
  HomeTab.more => TabDot.setup,
  _ => null,
};

/// Whether there is something for [dot] now.
bool _dotShown(WidgetRef ref, TabDot dot) => switch (dot) {
  TabDot.unread => switch (ref.watch(notificationsProvider)) {
    NotificationsLoaded(:final hasUnread) => hasUnread,
    _ => false,
  },
  TabDot.setup => ref.watch(setupUnfinishedProvider),
};

/// A tab's icon, [size] pt (26, 28 in the floating tab bar); with a [dot] a
/// small primary dot at its top right while there is something for it (see
/// [TabDot]): with a [ring] in the surface colour round it, or plain (the
/// floating tab bar, as iOS draws it).
class TabIcon extends StatelessWidget {
  final TabGlyph icon;
  final Color color;
  final TabDot? dot;
  final double size;
  final bool ring;

  const TabIcon({
    super.key,
    required this.icon,
    required this.color,
    required this.dot,
    this.size = 26,
    this.ring = true,
  });

  @override
  Widget build(BuildContext context) {
    final dot = this.dot;
    if (dot == null) return icon.build(color, size);
    final palette = YiviPalette.of(context);
    return Consumer(
      builder: (context, ref, _) {
        final unread = _dotShown(ref, dot);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            icon.build(color, size),
            if (unread)
              Positioned(
                key: Key("tab_dot_${dot.name}"),
                top: 1,
                right: 1,
                child: Container(
                  width: ring ? 9 : 8,
                  height: ring ? 9 : 8,
                  decoration: BoxDecoration(
                    color: palette.primary,
                    shape: BoxShape.circle,
                    border: ring
                        ? Border.all(color: palette.surface, width: 1.5)
                        : null,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// The glass of a floating bar [thickness] thick (the tab bar, the rail, a
/// tablet's capsule), as iOS's own bars: what is behind it blurred, under a
/// fill that lets it through. Its shadow only round it, not under the
/// glass, which would grey it.
class _GlassCapsule extends StatelessWidget {
  final Key glassKey;
  final double thickness;

  const _GlassCapsule({required this.glassKey, required this.thickness});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: _CapsuleShadowPainter(YiviEdges.floatingShadow(palette)),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(thickness / 2),
          child: BackdropFilter(
            key: glassKey,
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
      ],
    );
  }
}

/// The grey platter under the open tab.
Widget _platter(YiviPalette palette) => DecoratedBox(
  key: const Key("nav_tab_platter"),
  decoration: ShapeDecoration(
    color: palette.tabPlatter,
    shape: const StadiumBorder(),
  ),
);

/// How wide a tab's [label] is on one line, at any system text size, as
/// iOS's tab bars.
double _labelWidth(BuildContext context, String label, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: label, style: style),
    textDirection: Directionality.of(context),
    textScaler: TextScaler.noScaling,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// A rail docked at the left: the surface with a line at its
/// right.
BoxDecoration _docked(YiviPalette palette) => BoxDecoration(
  color: palette.surface,
  border: Border(right: BorderSide(color: palette.divider)),
);

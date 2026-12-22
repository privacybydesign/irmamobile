import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../widgets/bars/floating_bar_placement.dart";
import "../../../widgets/sheet/sheet.dart";
import "home_navigation.dart";

/// The system bars for the whole app: the status bar's icons and Android's
/// navigation buttons dark in light mode and light in dark mode, without the
/// grey scrim Android puts behind the buttons.
///
/// With the back, home and recents buttons
/// ([FloatingBarPlacement.buttonsInset]) the app ends where they begin, at
/// the bottom or at the side of a phone held sideways: nothing is laid out
/// or drawn under them, and what is below reads insets without their room.
/// Behind the buttons is the page's colour; the sheet's while a sheet is
/// open, and the tab bar's on the home screen, whose bar is right above.
///
/// Screens that want other buttons (a camera) put their own
/// [AnnotatedRegion] over this one.
class SystemNavigationBarStyle extends StatelessWidget {
  final Widget child;

  const SystemNavigationBarStyle({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = YiviPalette.of(context).isDark;
    final buttons = FloatingBarPlacement.buttonsInset(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        // The status bar too, so coming back from a screen with its own
        // (a camera's white icons) puts the theme's back.
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: buttons == EdgeInsets.zero
          ? child
          : _ButtonsBand(
              child: Padding(
                padding: buttons,
                child: MediaQuery(
                  data: _without(MediaQuery.of(context), buttons),
                  child: child,
                ),
              ),
            ),
    );
  }

  /// [media] for an app that ends where the [buttons] begin: smaller by
  /// their room, with no inset left for them, and a keyboard that is only as
  /// high as it rises above them.
  static MediaQueryData _without(MediaQueryData media, EdgeInsets buttons) {
    EdgeInsets less(EdgeInsets insets) => insets.copyWith(
      left: buttons.left > 0 ? 0 : insets.left,
      right: buttons.right > 0 ? 0 : insets.right,
      bottom: buttons.bottom > 0 ? 0 : insets.bottom,
    );
    double above(double bottom) =>
        (bottom - buttons.bottom).clamp(0.0, double.infinity);
    return media.copyWith(
      size: buttons.deflateSize(media.size),
      padding: less(media.padding),
      viewPadding: less(media.viewPadding),
      viewInsets: media.viewInsets.copyWith(
        bottom: above(media.viewInsets.bottom),
      ),
      systemGestureInsets: media.systemGestureInsets.copyWith(
        bottom: above(media.systemGestureInsets.bottom),
      ),
    );
  }
}

/// The colour behind Android's navigation buttons, around the app.
class _ButtonsBand extends StatelessWidget {
  final Widget child;

  const _ButtonsBand({required this.child});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: HomeNavigation.bottomBarShown,
    builder: (context, docked, _) => ValueListenableBuilder<int>(
      valueListenable: SheetCover.covering,
      builder: (context, sheets, _) {
        final palette = YiviPalette.of(context);
        // An open sheet reaches the bottom: its colour. Home's docked tab
        // bar ends on the buttons: the bar's.
        final color = sheets > 0
            ? palette.sheet
            : docked
            ? palette.surface
            : palette.background;
        return ColoredBox(
          key: const Key("navigation_buttons_band"),
          color: color,
          child: child,
        );
      },
    ),
  );
}

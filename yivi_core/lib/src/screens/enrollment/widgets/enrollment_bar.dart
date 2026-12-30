import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_motion.dart";
import "../../../theme/yivi_palette.dart";
import "../../../widgets/bars/app_bar.dart";
import "enrollment_layout.dart";

/// The height of the enrollment's bar under the status bar: the app bar's
/// row.
const double enrollmentBarHeight = YiviAppBar.toolbarHeight;

/// How much room the pages of the steps leave at the top for the
/// [EnrollmentBar] that floats over them. Zero (no bar) on the welcome page
/// and while setting up.
class EnrollmentBarSpace extends InheritedWidget {
  final double height;

  const EnrollmentBarSpace({
    super.key,
    required this.height,
    required super.child,
  });

  static double of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<EnrollmentBarSpace>()
          ?.height ??
      0;

  @override
  bool updateShouldNotify(EnrollmentBarSpace oldWidget) =>
      height != oldWidget.height;
}

/// The one bar of the steps: back. It sits over the steps' pages, on a band
/// of its own, so it never moves while a page slides in or out under it.
class EnrollmentBar extends StatelessWidget {
  /// Whether a step is shown; on a page without one the bar is gone.
  final bool visible;

  /// Back, or null where there is no way back (Face ID: the account is
  /// being made).
  final VoidCallback? onBack;

  const EnrollmentBar({super.key, required this.visible, required this.onBack});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final padding = MediaQuery.paddingOf(context);

    // On a phone held sideways only the arrow, over the left column: the
    // right one runs to the top of the screen.
    final onlyArrow =
        EnrollmentLayout.of(context) == EnrollmentLayout.phoneSideways;
    final bar = _Band(
      key: const Key("enrollment_bar"),
      color: onlyArrow ? null : palette.background,
      child: Padding(
        padding: EdgeInsets.only(top: padding.top),
        child: SizedBox(
          height: YiviAppBar.toolbarHeight,
          child: Padding(
            padding: YiviAppBar.toolbarPadding(context),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AnimatedOpacity(
                opacity: onBack == null ? 0 : 1,
                duration: YiviMotion.duration(context, YiviMotion.quick),
                child: IgnorePointer(
                  ignoring: onBack == null,
                  child: ExcludeSemantics(
                    excluding: onBack == null,
                    child: YiviBackButton(onTap: onBack ?? () {}),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: YiviMotion.duration(context, YiviMotion.standard),
      child: IgnorePointer(ignoring: !visible, child: bar),
    );
  }
}

/// The bar's band in [color]; without one only what is in it takes touches.
class _Band extends StatelessWidget {
  final Color? color;
  final Widget child;

  const _Band({super.key, required this.color, required this.child});

  @override
  Widget build(BuildContext context) => switch (color) {
    final color? => ColoredBox(color: color, child: child),
    null => child,
  };
}

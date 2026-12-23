import "dart:math" as math;

import "package:material_ui/material_ui.dart";

import "../../theme/yivi_motion.dart";

/// Where a form sheet sits on a tablet: the most it may take ([size]), and
/// how much of it the keyboard still covers ([covered]).
typedef FormSheetPlace = ({Size size, double covered});

/// Where a form sheet sits on a tablet, and how it comes and goes: in the
/// middle of the safe area, as wide as an iOS form sheet. With
/// [followKeyboard] it rises above the keyboard, as a native form sheet.
/// The sheet itself (its surface and shadow) is [builder]'s.
class FormSheetFrame extends StatelessWidget {
  const FormSheetFrame({
    super.key,
    required this.builder,
    this.followKeyboard = false,
    this.width = FormSheetFrame.formWidth,
    this.height = FormSheetFrame.formHeight,
  });

  final Widget Function(BuildContext context, FormSheetPlace place) builder;
  final bool followKeyboard;

  /// The most it is wide in a safe area this wide.
  final double Function(double window) width;

  /// The most it is high in a window this high.
  final double Function(double window) height;

  /// The width of a form sheet on a tablet: 540, as an iOS form sheet, or
  /// less in a narrow window. One column: under sheetColumnsWidth.
  static double formWidth(double window) => math.min(540.0, window - 48);

  /// The height of a form sheet on a tablet: at most 85% of the window, and
  /// no taller than 720 (a native form sheet's proportions; the QR
  /// scanner's).
  static double formHeight(double window) => math.min(window * 0.85, 720.0);

  /// The width of the app's sheet on a tablet ([showSheet]): 572, with more
  /// air than a form sheet, or less in a narrow window. One column.
  static double sheetWidth(double window) => math.min(572.0, window - 48);

  /// The height of a flow's sheet on a tablet (adding a card, a document):
  /// 792, or 27 clear of the window's top and bottom when that is lower
  /// (780 on an 11-inch iPad held sideways).
  static double sheetHeight(double window) => math.min(792.0, window - 54);

  /// The most a sheet that is as tall as its content is high on a tablet:
  /// 40 clear of the window's top and bottom.
  static double standaloneHeight(double window) => window - 80;

  /// How long a form sheet takes to come in, and to go.
  static const duration = Duration(milliseconds: 260);
  static const reverseDuration = Duration(milliseconds: 240);

  /// The easing of [transition].
  static CurvedAnimation curve(Animation<double> animation) => CurvedAnimation(
    parent: animation,
    curve: YiviMotion.ease,
    reverseCurve: Curves.easeIn,
  );

  /// How a form sheet comes in (and goes) on [curved]: it rises a little
  /// and settles while it fades in. The dim fades on its own.
  static Widget transition(Animation<double> curved, Widget child) =>
      FadeTransition(
        opacity: curved,
        child: AnimatedBuilder(
          animation: curved,
          child: child,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, 48 * (1 - curved.value)),
            child: Transform.scale(
              scale: 0.97 + 0.03 * curved.value,
              child: child,
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final screen = size.height;
    // In the safe area: clear of a side panel (an unfolded phone held
    // sideways), a notch or the Dynamic Island.
    final safeWidth = size.width - padding.left - padding.right;
    final w = width(safeWidth).clamp(0.0, safeWidth);
    final h = height(screen);
    final lowest = (screen - h) / 2;
    var top = lowest;
    var covered = 0.0;
    if (followKeyboard) {
      // With the keyboard up it moves up, centred in the room above the
      // keyboard but no higher than 12 below the safe area. What still
      // falls behind the keyboard, the content ends above.
      final keyboard = MediaQuery.viewInsetsOf(context).bottom;
      top = ((screen - keyboard - h) / 2)
          .clamp(math.min(padding.top + 12, lowest), lowest)
          .toDouble();
      covered = math.max(0.0, top + h - (screen - keyboard));
    }
    return Padding(
      padding: EdgeInsets.only(
        top: top,
        left: padding.left,
        right: padding.right,
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: w, maxHeight: h),
          child: builder(context, (size: Size(w, h), covered: covered)),
        ),
      ),
    );
  }
}

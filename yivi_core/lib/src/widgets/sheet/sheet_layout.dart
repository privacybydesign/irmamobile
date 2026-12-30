import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/adaptive_layout.dart";
import "../bars/floating_bar_placement.dart";
import "sheet.dart";

/// Where the buttons of a sheet page sit ([SheetPage.bottom], and the
/// document screens shown in a sheet): 8 under the content, 16 from the
/// sides, and as low as on a full screen. Usually around a [SheetActionRow].
class SheetBottomBar extends StatelessWidget {
  final Widget child;

  const SheetBottomBar({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    // In place while the content slides over to another page.
    return SheetHold(child: _bar(context));
  }

  Widget _bar(BuildContext context) {
    if (useSheetColumns(context)) {
      // A phone held sideways: a line above, and the buttons at the right
      // (see [SheetActionRow]).
      return DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: YiviPalette.of(context).divider),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            SheetMetrics.sidewaysSide,
            10,
            SheetMetrics.sidewaysSide,
            FloatingBarPlacement.buttonBottom(context),
          ),
          child: child,
        ),
      );
    }
    final metrics = SheetMetrics.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        metrics.side,
        YiviSpace.x8,
        metrics.side,
        // The phone's sheet ends at the screen's bottom edge; a tablet's
        // keeps its button clear of its own.
        metrics.buttonBottom ?? FloatingBarPlacement.buttonBottom(context),
      ),
      child: child,
    );
  }
}

/// A step of a sheet on a phone held sideways: [start] (the words: what it
/// is, the heading, the explanation) in the left column and [end] (what you
/// read or fill in: the card, the field, the picture) in the right, two
/// equal columns 40 apart, each at most 399 (the share screen's grid); a
/// wide sheet keeps them centred. The way on is in the bar; what a page
/// still has at its bottom ([actions], the progress of a step without its
/// own) sits at the bottom of the left column. With the keyboard up the
/// columns end right above it. Give it to a [SheetPage.split].
class SheetSplit extends StatelessWidget {
  final List<Widget> start;
  final Widget end;
  final Widget? actions;

  /// [end] fills the column and fits itself (a camera, a picture) instead
  /// of scrolling.
  final bool endFills;

  const SheetSplit({
    super.key,
    required this.start,
    required this.end,
    this.actions,
    this.endFills = false,
  });

  /// Whether [context] is inside a [SheetSplit] (its buttons take the
  /// column's width).
  static bool isIn(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_InSplit>() != null;

  /// Whether the keyboard is up. Read from the view: a [Scaffold] hides it
  /// from its body's [MediaQuery].
  static bool keyboardUp(BuildContext context) =>
      MediaQuery.viewInsetsOf(context).bottom > 0 ||
      View.of(context).viewInsets.bottom > 0;

  @override
  Widget build(BuildContext context) {
    final keyboard = keyboardUp(context);
    // As low as the buttons of a full screen; right above the keyboard
    // while it is up.
    final bottom = keyboard ? 12.0 : FloatingBarPlacement.buttonBottom(context);
    // The page's own bottom (what is left of it held sideways) above the
    // column's buttons.
    final pageBottom = SheetSplitBottom.of(context);
    final own = this.actions;
    final actions = pageBottom == null
        ? own
        : own == null
        ? pageBottom
        : sheetStack(pageBottom, own);
    return _InSplit(
      child: Padding(
        // From the sheet's sides, where the sheet is no wider than the
        // columns.
        padding: const EdgeInsets.fromLTRB(
          SheetMetrics.sidewaysSide,
          YiviSpace.x12,
          SheetMetrics.sidewaysSide,
          0,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: sidewaysMaxWidth),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: sidewaysColumnGap,
              children: [
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: bottom),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          // Clipped: what does not fit scrolls, rather than
                          // running under what is at the column's bottom.
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: YiviSpace.x12,
                              children: start,
                            ),
                          ),
                        ),
                        if (actions != null)
                          Padding(
                            padding: const EdgeInsets.only(top: YiviSpace.x12),
                            // In place while the content slides over to
                            // another page.
                            child: SheetHold(child: actions),
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: endFills
                      ? Padding(
                          padding: EdgeInsets.only(bottom: bottom),
                          child: end,
                        )
                      : SingleChildScrollView(
                          clipBehavior: Clip.none,
                          padding: EdgeInsets.only(bottom: bottom + 16),
                          child: end,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// [top] (a page's own bottom, the progress) right above [bottom] (its
/// buttons), 12 apart, at the bottom of a sheet page.
Widget sheetStack(Widget top, Widget bottom) => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.stretch,
  spacing: YiviSpace.x12,
  children: [top, bottom],
);

class _InSplit extends InheritedWidget {
  const _InSplit({required super.child});

  @override
  bool updateShouldNotify(_InSplit old) => false;
}

import "dart:math";

import "package:material_ui/material_ui.dart";

import "../../theme/page_transitions.dart";
import "../../theme/yivi_corners.dart";
import "../../theme/yivi_motion.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/haptics.dart";
import "row_highlight.dart";
import "surface.dart";

/// One choice in a [showYiviMenu].
class MenuItem<T> {
  final T value;
  final String label;
  final IconData icon;
  final Key? key;

  /// The name of the group of choices this item starts, shown above it.
  final String? section;

  /// For a choice among several (a view): whether it is the current one,
  /// ticked at the start. Null for an action.
  final bool? checked;

  const MenuItem({
    required this.value,
    required this.label,
    required this.icon,
    this.key,
    this.section,
    this.checked,
  });
}

/// An iOS pull-down menu of [items] under the button at [anchor],
/// growing out of the button's corner, a row lighting up grey as it is
/// pressed. [footnote] is a line of help under the choices. Resolves to the
/// picked item's value, or null when it is closed without a pick. With
/// [sideBySide] its sections stand side by side, for a low window (a phone
/// held sideways).
Future<T?> showYiviMenu<T>(
  BuildContext anchor, {
  required List<MenuItem<T>> items,
  String? footnote,
  bool sideBySide = false,
}) {
  final box = anchor.findRenderObject()! as RenderBox;
  final rect = box.localToGlobal(Offset.zero) & box.size;
  Haptics.select();
  return Navigator.of(anchor).push(
    _MenuRoute<T>(
      anchor: rect,
      items: items,
      footnote: footnote,
      sideBySide: sideBySide,
      rtl: Directionality.of(anchor) == TextDirection.rtl,
      barrierLabel: MaterialLocalizations.of(anchor).modalBarrierDismissLabel,
    ),
  );
}

class _MenuRoute<T> extends PopupRoute<T> with ReduceMotionFade<T> {
  final Rect anchor;
  final List<MenuItem<T>> items;
  final String? footnote;
  final bool sideBySide;
  final bool rtl;

  @override
  final String barrierLabel;

  _MenuRoute({
    required this.anchor,
    required this.items,
    required this.footnote,
    required this.sideBySide,
    required this.rtl,
    required this.barrierLabel,
  });

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 320);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 160);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return CustomSingleChildLayout(
      delegate: _MenuPlacement(
        anchor: anchor,
        padding: MediaQuery.paddingOf(context),
        rtl: rtl,
        columns: sideBySide
            ? items.where((item) => item.section != null).length
            : 1,
      ),
      child: _Menu<T>(items: items, footnote: footnote, sideBySide: sideBySide),
    );
  }

  @override
  Widget buildMotion(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // It grows out of the button: from the corner under it.
    final placement = _MenuPlacement.below(anchor, MediaQuery.sizeOf(context));
    final alignment = Alignment(rtl ? 1 : -1, placement ? -1 : 1);
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: animation,
        curve: const Interval(0, 0.5, curve: Curves.easeOut),
      ),
      child: ScaleTransition(
        alignment: alignment,
        scale: Tween(begin: 0.6, end: 1.0).animate(
          CurvedAnimation(
            parent: animation,
            curve: YiviMotion.overshoot,
            reverseCurve: Curves.easeIn,
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Puts the menu under the button, its start in line with the button's;
/// above it when there is no room below. Keeps 16 from the screen's sides.
class _MenuPlacement extends SingleChildLayoutDelegate {
  static const double width = 250;
  static const double gap = 8;
  static const double margin = 16;

  /// How much narrower than [width] for each column the menu is with its
  /// sections side by side.
  static const double sideBySideLess = 30;

  final Rect anchor;
  final EdgeInsets padding;
  final bool rtl;

  /// Its sections side by side, each [width] wide.
  final int columns;

  _MenuPlacement({
    required this.anchor,
    required this.padding,
    required this.rtl,
    this.columns = 1,
  });

  /// Whether the menu goes under the button: when that half of the screen
  /// has the most room.
  static bool below(Rect anchor, Size screen) =>
      anchor.center.dy < screen.height * 0.6;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final room = below(anchor, constraints.biggest)
        ? constraints.maxHeight - anchor.bottom - gap - padding.bottom - margin
        : anchor.top - gap - padding.top - margin;
    return BoxConstraints(
      maxWidth: min(
        width * max(1, columns) - (columns > 1 ? sideBySideLess : 0),
        constraints.maxWidth - 2 * margin,
      ),
      maxHeight: max(0, room),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final x = rtl ? anchor.right - childSize.width : anchor.left;
    final y = below(anchor, size)
        ? anchor.bottom + gap
        : anchor.top - gap - childSize.height;
    return Offset(
      x.clamp(margin, max(margin, size.width - margin - childSize.width)),
      y,
    );
  }

  @override
  bool shouldRelayout(_MenuPlacement old) =>
      old.anchor != anchor ||
      old.padding != padding ||
      old.rtl != rtl ||
      old.columns != columns;
}

class _Menu<T> extends StatelessWidget {
  final List<MenuItem<T>> items;
  final String? footnote;
  final bool sideBySide;

  const _Menu({
    required this.items,
    required this.footnote,
    this.sideBySide = false,
  });

  /// The rows from [from] up to [to], their sections' headings with them.
  List<Widget> _rows(
    YiviPalette palette,
    Widget divider,
    Widget gap,
    int from,
    int to,
  ) => [
    for (final (i, item) in items.indexed.skip(from).take(to - from)) ...[
      if (item.section case final section?) ...[
        if (i > from) gap,
        Padding(
          padding: const EdgeInsets.fromLTRB(
            YiviSpace.x16,
            10,
            YiviSpace.x16,
            YiviSpace.x2,
          ),
          child: Semantics(
            header: true,
            container: true,
            child: Text(
              section,
              style: palette
                  .body(13, weight: FontWeight.w600)
                  .copyWith(color: palette.secondaryText),
            ),
          ),
        ),
      ] else if (i > from)
        RowLine(above: i - 1, child: divider),
      RowHighlightSlot(
        index: i,
        child: _Row(item: item, palette: palette),
      ),
    ],
  ];

  /// Side by side: a column per section, a line between them.
  Widget _columns(YiviPalette palette, Widget divider, Widget gap) {
    final starts = [
      for (final (i, item) in items.indexed)
        if (item.section != null || i == 0) i,
    ];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (n, start) in starts.indexed) ...[
            if (n > 0)
              Container(
                width: 0.5,
                color: palette.secondaryText.withValues(alpha: 0.25),
              ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _rows(
                  palette,
                  divider,
                  gap,
                  start,
                  n + 1 < starts.length ? starts[n + 1] : items.length,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final divider = Container(
      height: 0.5,
      color: palette.secondaryText.withValues(alpha: 0.25),
    );
    // Between groups, and above the footnote: a band, as on iOS.
    final gap = Container(
      height: 6,
      color: palette.secondaryText.withValues(alpha: 0.08),
    );
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(YiviCorners.dialog)),
    );
    return Surface(
      shape: shape,
      child: Material(
        type: MaterialType.transparency,
        child: SingleChildScrollView(
          child: RowHighlightGroup(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (sideBySide)
                  _columns(palette, divider, gap)
                else
                  ..._rows(palette, divider, gap, 0, items.length),
                if (footnote != null) ...[
                  gap,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      YiviSpace.x16,
                      10,
                      YiviSpace.x16,
                      YiviSpace.x12,
                    ),
                    child: Text(
                      footnote!,
                      style: palette.caption.copyWith(
                        color: palette.secondaryText,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A choice: its name and its icon at the end, as iOS has them.
class _Row<T> extends StatelessWidget {
  final MenuItem<T> item;
  final YiviPalette palette;

  const _Row({required this.item, required this.palette});

  @override
  Widget build(BuildContext context) {
    // The theme's grey lights the row up while it is pressed, as on iOS.
    return Semantics(
      button: true,
      selected: item.checked ?? false,
      child: RowPress(
        key: item.key,
        onTap: () => Navigator.of(context).pop(item.value),
        // The lines next to the row give way while it is lit.
        onHighlightChanged: RowHighlight.of(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 46),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: YiviSpace.x16,
              vertical: 10,
            ),
            child: Row(
              spacing: YiviSpace.x12,
              children: [
                if (item.checked case final checked?)
                  SizedBox(
                    width: 18,
                    child: checked
                        ? Icon(Icons.check, size: 18, color: palette.primary)
                        : null,
                  ),
                Expanded(
                  child: Text(
                    item.label,
                    style: palette.rowTitle.copyWith(color: palette.text),
                  ),
                ),
                Icon(item.icon, size: 20, color: palette.text),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

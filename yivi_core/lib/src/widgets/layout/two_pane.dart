import "dart:math" as math;

import "package:material_ui/material_ui.dart";

import "../../theme/yivi_motion.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/adaptive_layout.dart";
import "../../util/i18n.dart";
import "column_stack.dart";

/// The tablet layout of a tab, also on a phone held sideways: its list on
/// the left and, on the right, a pane with the details of the picked item.
/// The pane fills the rest of the screen, edge to edge and top to bottom,
/// with a line on its left. A page opened from the pane shifts the columns
/// to the left ([ColumnStack]).
class TwoPane extends StatelessWidget {
  final Widget list;

  /// The details of the picked item, or null to show [placeholder].
  final Widget? detail;

  /// Shown in the detail pane while nothing is picked.
  final Widget? placeholder;

  const TwoPane({
    super.key,
    required this.list,
    required this.detail,
    this.placeholder,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final padding = MediaQuery.paddingOf(context);
    // What the pane shows lays itself out without system insets; it keeps
    // clear of them with [paneContentPadding], from [_PaneInsets].
    final inPane = MediaQuery.of(
      context,
    ).copyWith(padding: EdgeInsets.zero, viewPadding: EdgeInsets.zero);
    final shown = AnimatedSwitcher(
      duration: YiviMotion.duration(context, YiviMotion.quick),
      child:
          detail ??
          // Centred in what is in sight: clear of a side panel on the right
          // (an unfolded phone).
          Padding(
            padding: EdgeInsets.only(right: padding.right),
            child: placeholder ?? const SizedBox.shrink(),
          ),
    );

    return LayoutBuilder(
      builder: (context, constraints) => ColumnStack(
        // Each home tab has its own pages; elsewhere one of its own.
        stack: ColumnStackTab.of(context) ?? _ownStack,
        owner: detail?.key,
        listWidth: listColumnWidth(context, constraints.maxWidth),
        holdList: isTabletWindow(context),
        // The pane covers the safe area on the right, not the list.
        list: MediaQuery.removePadding(
          context: context,
          removeRight: true,
          child: list,
        ),
        detail: shown,
        // The detail and the pages opened from it: a column with a line on
        // its left, on the sheet colour.
        frame: (context, child, insets, width) => DecoratedBox(
          decoration: BoxDecoration(
            color: palette.sheet,
            border: Border(left: BorderSide(color: palette.divider)),
          ),
          child: ClipRect(
            child: _PaneInsets(
              insets: insets,
              width: width,
              child: MediaQuery(
                data: inPane,
                // Cards in the pane one level above it, as on a sheet.
                child: YiviPaletteScope.onSheet(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The pages of a [TwoPane] outside the home tabs.
const _ownStack = Object();

/// The system insets over the detail pane: the status bar, the home
/// indicator, and the Dynamic Island when it is on the right.
class _PaneInsets extends InheritedWidget {
  final EdgeInsets insets;

  /// The pane's width.
  final double width;

  const _PaneInsets({
    required this.insets,
    required this.width,
    required super.child,
  });

  static _PaneInsets? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PaneInsets>();

  static EdgeInsets of(BuildContext context) =>
      _of(context)?.insets ?? EdgeInsets.zero;

  @override
  bool updateShouldNotify(_PaneInsets old) =>
      old.insets != insets || old.width != width;
}

/// The system insets over the detail pane its content keeps clear of (the
/// pane itself has none in its MediaQuery).
EdgeInsets paneInsetsOf(BuildContext context) => _PaneInsets.of(context);

/// A page with a scaffold and bars of its own, shown in a detail pane: the
/// pane's MediaQuery has no system insets, so its [SafeArea]s and bars
/// would run under the status bar, the home indicator and the Dynamic
/// Island. This gives them back, as they are over the pane
/// ([paneInsetsOf]).
class PaneSystemInsets extends StatelessWidget {
  final Widget child;

  const PaneSystemInsets({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final insets = paneInsetsOf(context);
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(padding: insets, viewPadding: insets),
      child: child,
    );
  }
}

/// The list column's width beside the rail, in [available]: on a phone held
/// sideways its content (the tabs keep 16 on either side) is 300 on an
/// iPhone 17 Pro, between 260 and 320 on others; on a tablet 360 upright
/// and 400 sideways.
double listColumnWidth(BuildContext context, double available) {
  if (usePhoneLandscape(context)) {
    return ((available - 32) * 0.415).clamp(260, 320).roundToDouble() + 32;
  }
  return isWiderThanHigh(context) ? 400 : 360;
}

/// The most a detail column's content is wide on a tablet, in the middle
/// of the column.
const double columnContentMaxWidth = 480;

/// The padding of what a detail pane shows: on a phone held sideways 20;
/// on a tablet 24 at the top and bottom and at least 20 at the sides, its
/// content at most [columnContentMaxWidth] wide in the middle. Clear of the
/// status bar and home indicator, and of the Dynamic Island on the right.
EdgeInsets paneContentPadding(BuildContext context) {
  if (usePhoneLandscape(context)) {
    return _clear(context, const EdgeInsets.all(20));
  }
  final side = _centredSide(context, 20);
  return _clear(context, EdgeInsets.symmetric(horizontal: side, vertical: 24));
}

/// The sides of a pane's content at most [columnContentMaxWidth] wide in its
/// middle, at least [least].
double _centredSide(BuildContext context, double least) {
  final width = _PaneInsets._of(context)?.width ?? 0;
  return math.max(least, (width - columnContentMaxWidth) / 2);
}

/// [base] plus the system insets over the pane: added at the top and
/// bottom, and on the right only as far as the island reaches past [base].
EdgeInsets _clear(BuildContext context, EdgeInsets base) {
  final insets = _PaneInsets.of(context);
  return EdgeInsets.fromLTRB(
    base.left,
    base.top + insets.top,
    math.max(base.right, insets.right),
    // Under a tablet's capsule the Scan button is loose in the corner over
    // the pane: its content ends clear of it (16 from the bottom, 68 high,
    // 8 to spare).
    (useHomeCapsule(context) ? math.max(base.bottom, 92.0) : base.bottom) +
        insets.bottom,
  );
}

/// The title at the top of a page shown in a detail pane (Settings, the
/// FAQ) instead of its app bar.
class PaneTitle extends StatelessWidget {
  final String? translationKey;

  /// The title already in the user's language, in place of
  /// [translationKey].
  final String? text;

  const PaneTitle(String this.translationKey, {super.key}) : text = null;

  const PaneTitle.text(String this.text, {super.key}) : translationKey = null;

  /// The padding of a page in a pane: on a tablet its content at most
  /// [columnContentMaxWidth] wide in the middle.
  static EdgeInsets pagePadding(BuildContext context) {
    final side = isTabletWindow(context)
        ? _centredSide(context, YiviSpace.pageSide)
        : YiviSpace.pageSide;
    return _clear(
      context,
      EdgeInsets.fromLTRB(side, YiviSpace.x16, side, YiviSpace.x24),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        YiviSpace.x4,
        0,
        YiviSpace.x4,
        YiviSpace.x12,
      ),
      child: Semantics(
        header: true,
        container: true,
        child: Text(
          text ?? context.tr(translationKey!),
          style: palette.titleCompact,
        ),
      ),
    );
  }
}

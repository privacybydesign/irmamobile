import "dart:math" as math;

import "package:collection/collection.dart";
import "package:flutter/foundation.dart";
import "package:flutter/rendering.dart";
import "package:flutter/scheduler.dart";
import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_motion.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../bars/app_bar.dart";
import "../../sheet/sheet.dart";
import "../attribute_groups/attribute_value_formatting.dart";

// ─────────────────────────────────────────────────────────────────────────────
// Keeping your place.
//
// In a long nested structure the names scroll away. Once they have, the top
// of the white block that holds the list stays put under the page's bar: a
// strip in the block's colour and top corners that says where the row under
// it is ("Faculteiten 1/2 › … › Vakken 1/2 › Resultaat"). Tapping it goes
// back to the start of the structure. It leaves with the block.
//
// The block is a [PinnedPathFrame]; the rows of the list in it are
// [PinnedPathMark]s, each with its path. The frame follows the scroll view
// it is in and finds the first row under the strip.
// ─────────────────────────────────────────────────────────────────────────────

/// A white block (a card, the share screen's block of values) whose lists
/// of values pin their path under the page's bar while it scrolls (see
/// above). [radius] is the block's top corners, [color] its fill.
class PinnedPathFrame extends StatefulWidget {
  final BorderRadius radius;
  final Color? color;
  final Widget child;

  const PinnedPathFrame({
    super.key,
    required this.radius,
    this.color,
    required this.child,
  });

  /// The strip's height, and its room under the bar.
  static const double height = 36;
  static const double gap = YiviSpace.x8;

  /// The strip, to find it (tests).
  static const stripKey = Key("pinned_path_strip");

  @override
  State<PinnedPathFrame> createState() => _PinnedPathFrameState();
}

/// Where the strip is, in the frame, and what it says.
@immutable
class _Pin {
  /// The strip's top in the frame, and the top of the room above it that
  /// it covers in the page's colour.
  final double top;
  final double gapTop;
  final List<String> path;

  /// The structure the row belongs to, to go back to.
  final Object? structure;

  const _Pin({
    required this.top,
    required this.gapTop,
    required this.path,
    required this.structure,
  });

  @override
  bool operator ==(Object other) =>
      other is _Pin &&
      other.top == top &&
      other.gapTop == gapTop &&
      other.structure == structure &&
      listEquals(other.path, path);

  @override
  int get hashCode => Object.hash(top, gapTop, structure, Object.hashAll(path));
}

/// Where the block and its rows are, measured after a frame: in the
/// scroll view's content, so that while it scrolls the strip can follow
/// without measuring again (the rows have not been laid out at their new
/// place yet when the scroll view says it moved).
class _Layout {
  /// The block's top on the screen with the scroll view at 0.
  final double top;
  final double height;

  /// The bar's bottom on the screen.
  final double edge;

  /// Every row, in the block.
  final List<({_RenderPathMark mark, double top, double bottom})> rows;

  const _Layout({
    required this.top,
    required this.height,
    required this.edge,
    required this.rows,
  });
}

class _PinnedPathFrameState extends State<PinnedPathFrame> {
  final _marks = <_RenderPathMark>{};
  final _pin = ValueNotifier<_Pin?>(null);
  ScrollableState? _scrollable;
  ScrollPosition? _position;
  _Layout? _layout;
  bool _scheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scrollable = Scrollable.maybeOf(context, axis: Axis.vertical);
    final position = _scrollable?.position;
    if (position == _position) return;
    _position?.removeListener(_onScroll);
    _position = position?..addListener(_onScroll);
    _schedule();
  }

  @override
  void dispose() {
    _position?.removeListener(_onScroll);
    _pin.dispose();
    super.dispose();
  }

  void _add(_RenderPathMark mark) {
    _marks.add(mark);
    _schedule();
  }

  void _remove(_RenderPathMark mark) {
    _marks.remove(mark);
    _schedule();
  }

  /// Measures again after the frame: a row came, went or changed size.
  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      _layout = _measure();
      _pin.value = _place();
    });
  }

  void _onScroll() {
    if (!mounted) return;
    // Moved while a frame is laid out (the content changed size): once it
    // is.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      _schedule();
      return;
    }
    _pin.value = _place();
  }

  double get _pixels {
    final position = _position;
    return position != null && position.hasPixels ? position.pixels : 0;
  }

  _Layout? _measure() {
    final scrollable = _scrollable;
    final frame = context.findRenderObject();
    if (scrollable == null ||
        frame is! RenderBox ||
        !frame.attached ||
        !frame.hasSize) {
      return null;
    }
    // The bar's bottom: the status bar and the bar, or the top of the
    // scroll view where that is lower (a sheet, a pane under a bar).
    final viewport = scrollable.context.findRenderObject();
    final viewportTop = viewport is RenderBox && viewport.attached
        ? viewport.localToGlobal(Offset.zero).dy
        : 0.0;
    final status = MediaQueryData.fromView(View.of(context)).padding.top;
    return _Layout(
      top: frame.localToGlobal(Offset.zero).dy + _pixels,
      height: frame.size.height,
      edge: math.max(viewportTop, status + YiviAppBar.toolbarHeight),
      rows: [
        for (final mark in _marks)
          if (mark.attached && mark.hasSize)
            (
              mark: mark,
              top: mark.localToGlobal(Offset.zero, ancestor: frame).dy,
              bottom:
                  mark.localToGlobal(Offset.zero, ancestor: frame).dy +
                  mark.size.height,
            ),
      ],
    );
  }

  _Pin? _place() {
    final layout = _layout;
    if (layout == null) return null;
    final natural = layout.edge + PinnedPathFrame.gap - (layout.top - _pixels);
    // The block's top is still below the bar: nothing to pin.
    if (natural <= 0) return null;
    // It leaves with the block.
    final top = math.min(natural, layout.height - PinnedPathFrame.height - 1);
    if (top < 0) return null;
    // The row under the strip. Back at the start of a structure (12 under
    // the bar), that is its name: nothing to pin.
    final row = _rowAt(layout, top + PinnedPathFrame.height);
    if (row == null || row.path.isEmpty) return null;
    return _Pin(
      top: top,
      gapTop: math.max(0, top - PinnedPathFrame.gap),
      path: row.path,
      structure: row.structure,
    );
  }

  /// The row of the list at [line] (in the block), or the first one below
  /// it; a row in a row (a table in a list) wins over the row around it.
  /// Past the last row (the block is leaving), the last one.
  static _RenderPathMark? _rowAt(_Layout layout, double line) {
    _RenderPathMark? spanning, below, above;
    var spanningTop = -double.infinity;
    var belowTop = double.infinity;
    var aboveBottom = -double.infinity;
    for (final row in layout.rows) {
      if (row.bottom <= line) {
        if (row.bottom > aboveBottom) {
          (above, aboveBottom) = (row.mark, row.bottom);
        }
      } else if (row.top <= line) {
        if (row.top > spanningTop) {
          (spanning, spanningTop) = (row.mark, row.top);
        }
      } else if (row.top < belowTop) {
        (below, belowTop) = (row.mark, row.top);
      }
    }
    return spanning ?? below ?? above;
  }

  /// Back to the start of the structure the strip is about.
  void _jump() {
    final pin = _pin.value;
    final layout = _layout;
    final scrollable = _scrollable;
    if (pin == null || layout == null || scrollable == null) return;
    final start = layout.rows.firstWhereOrNull(
      (r) => r.mark.start && r.mark.structure == pin.structure,
    );
    if (start == null) return;
    final position = scrollable.position;
    final target = (layout.top + start.top - layout.edge - YiviSpace.x12).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(target);
    } else {
      position.animateTo(
        target,
        duration: YiviMotion.standard,
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return _FrameScope(
      frame: this,
      child: Stack(
        // The block lays out as without the strip.
        fit: StackFit.passthrough,
        children: [
          widget.child,
          ValueListenableBuilder(
            valueListenable: _pin,
            builder: (context, pin, _) {
              if (pin == null) return const SizedBox.shrink();
              // The colour of the page (or the sheet) under the block.
              final behind = Sheet.of(context).hand == null
                  ? palette.background
                  : palette.sheet;
              return Positioned(
                left: 0,
                right: 0,
                top: pin.gapTop,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // What scrolls between the bar and the strip.
                    Container(height: pin.top - pin.gapTop, color: behind),
                    _Strip(
                      path: pin.path,
                      radius: widget.radius,
                      color: widget.color ?? palette.surface,
                      behind: behind,
                      onTap: _jump,
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _FrameScope extends InheritedWidget {
  final _PinnedPathFrameState frame;

  const _FrameScope({required this.frame, required super.child});

  @override
  bool updateShouldNotify(_FrameScope oldWidget) => frame != oldWidget.frame;
}

/// The strip: the path in one line, the last part in the text colour.
class _Strip extends StatelessWidget {
  final List<String> path;
  final BorderRadius radius;
  final Color color;

  /// Behind the strip's round corners: the page's colour, over the block's
  /// values scrolling under it.
  final Color behind;
  final VoidCallback onTap;

  const _Strip({
    required this.path,
    required this.radius,
    required this.color,
    required this.behind,
    required this.onTap,
  });

  /// The outermost name, then the nearest two.
  static List<String> shown(List<String> path) => path.length > 3
      ? [path.first, "…", path[path.length - 2], path.last]
      : path;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final style = palette
        .body(13)
        .copyWith(height: 18 / 13, color: palette.secondaryText);
    final parts = shown(path);
    return Semantics(
      button: true,
      label: [
        path.join(", "),
        context.tr("credential.nested.back_to_start", {"name": path.first}),
      ].join(". "),
      excludeSemantics: true,
      child: GestureDetector(
        key: PinnedPathFrame.stripKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: behind,
              child: Container(
                // Grows with larger text.
                constraints: const BoxConstraints(
                  minHeight: PinnedPathFrame.height,
                ),
                alignment: AlignmentDirectional.centerStart,
                padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.only(
                    topLeft: radius.topLeft,
                    topRight: radius.topRight,
                  ),
                ),
                child: Row(
                  spacing: 6,
                  children: [
                    for (final (i, part) in parts.indexed) ...[
                      if (i > 0) Text("›", style: style),
                      if (part == "…")
                        Text(part, style: style)
                      else
                        Flexible(
                          child: Text(
                            part,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: i == parts.length - 1
                                ? style.copyWith(
                                    color: palette.text,
                                    fontWeight: FontWeight.w600,
                                  )
                                : style,
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            // The hairline under it.
            Container(height: 1, color: AttributeColors.of(context).divider),
          ],
        ),
      ),
    );
  }
}

/// Where rows of a list say what they lie in: [path] and the [structure]
/// (a top-level object, list or table) they belong to. A
/// [PinnedPathMark.inside] below it adds its own name to the path.
class PinnedPathScope extends InheritedWidget {
  final List<String> path;
  final Object? structure;

  const PinnedPathScope({
    super.key,
    required this.path,
    required this.structure,
    required super.child,
  });

  static PinnedPathScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PinnedPathScope>();

  @override
  bool updateShouldNotify(PinnedPathScope oldWidget) =>
      structure != oldWidget.structure || !listEquals(path, oldWidget.path);
}

/// One row of a list of values in a [PinnedPathFrame], with the [path] of
/// what it lies in (empty at the top level) and the [structure] it belongs
/// to; [start] marks the structure's first row, where a tap on the strip
/// goes back to. Draws [child] as it is.
class PinnedPathMark extends SingleChildRenderObjectWidget {
  final List<String> path;
  final Object? structure;
  final bool start;

  const PinnedPathMark({
    super.key,
    required this.path,
    this.structure,
    this.start = false,
    required super.child,
  });

  /// Part of a row that has a name of its own (a table): its path is the
  /// row's, from the [PinnedPathScope] above it, and [name].
  static Widget inside({required String name, required Widget child}) =>
      Builder(
        builder: (context) {
          final scope = PinnedPathScope.maybeOf(context);
          if (scope == null) return child;
          return PinnedPathMark(
            path: [...scope.path, name],
            structure: scope.structure,
            child: child,
          );
        },
      );

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPathMark(
    frame: context.getInheritedWidgetOfExactType<_FrameScope>()?.frame,
    path: path,
    structure: structure,
    start: start,
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderPathMark)
      ..frame = context.getInheritedWidgetOfExactType<_FrameScope>()?.frame
      ..path = path
      ..structure = structure
      ..start = start;
  }
}

class _RenderPathMark extends RenderProxyBox {
  _RenderPathMark({
    required _PinnedPathFrameState? frame,
    required this.path,
    required this.structure,
    required this.start,
  }) : _frame = frame;

  List<String> path;
  Object? structure;
  bool start;

  _PinnedPathFrameState? _frame;
  set frame(_PinnedPathFrameState? value) {
    if (value == _frame) return;
    if (attached) _frame?._remove(this);
    _frame = value;
    if (attached) _frame?._add(this);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _frame?._add(this);
  }

  @override
  void detach() {
    _frame?._remove(this);
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    // Its size changed (a fold, a table that grows): look again.
    _frame?._schedule();
  }
}

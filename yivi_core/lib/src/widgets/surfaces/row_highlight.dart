import "dart:async";
import "dart:math" as math;

import "package:flutter/gestures.dart";
import "package:flutter/rendering.dart";
import "package:flutter/scheduler.dart";
import "package:material_ui/material_ui.dart";

/// Hides the lines between rows next to a row that lights up under the
/// finger, as in an iOS list: while a row shows its grey press highlight the
/// lines just above and below it are gone, so the highlight reads as one
/// block; they come back with the highlight.
///
/// A list of rows puts a [RowHighlightGroup] around them, each row in a
/// [RowHighlightSlot] and each line in a [RowLine]. A row passes
/// [RowHighlight.of] to its [RowPress]'s `onHighlightChanged`, so the lines
/// follow the row's own highlight: on press, gone on scroll or release.
class RowHighlightGroup extends StatefulWidget {
  final Widget child;

  const RowHighlightGroup({super.key, required this.child});

  @override
  State<RowHighlightGroup> createState() => _RowHighlightGroupState();
}

class _RowHighlightGroupState extends State<RowHighlightGroup> {
  final _rows = _LitRows();

  @override
  void dispose() {
    _rows.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _GroupScope(rows: _rows, child: widget.child);
}

/// Row [index] of the nearest [RowHighlightGroup]; rows below it report
/// their highlight to it through [RowHighlight.of].
class RowHighlightSlot extends StatefulWidget {
  final int index;
  final Widget child;

  const RowHighlightSlot({super.key, required this.index, required this.child});

  @override
  State<RowHighlightSlot> createState() => _RowHighlightSlotState();
}

class _RowHighlightSlotState extends State<RowHighlightSlot> {
  _LitRows? _rows;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rows = context.getInheritedWidgetOfExactType<_GroupScope>()?.rows;
  }

  @override
  void didUpdateWidget(RowHighlightSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) _rows?.clear(oldWidget.index);
  }

  @override
  void dispose() {
    // An InkWell that goes while lit does not say so.
    _rows?.clear(widget.index);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    if (rows == null) return widget.child;
    return _SlotScope(rows: rows, index: widget.index, child: widget.child);
  }
}

abstract final class RowHighlight {
  /// How long a line takes to go and come back: the time the InkWell's
  /// press highlight fades in and out in.
  static const fade = Duration(milliseconds: 200);

  /// For the `onHighlightChanged` of the InkWell of the row in the nearest
  /// [RowHighlightSlot]; null outside one. [top] and [bottom] say which of
  /// the row's lines the highlight touches (both for a whole row; only
  /// [bottom] for a part at the end of one).
  static ValueChanged<bool>? of(
    BuildContext context, {
    bool top = true,
    bool bottom = true,
  }) {
    final slot = context.dependOnInheritedWidgetOfExactType<_SlotScope>();
    if (slot == null) return null;
    return (lit) => slot.rows.set(slot.index, lit, top: top, bottom: bottom);
  }
}

/// A line between two rows of a [RowHighlightGroup]: hidden while the row
/// above or below it is lit.
class RowLine extends StatelessWidget {
  /// The row above the line; null: the row of the [RowHighlightSlot] the
  /// line is in.
  final int? above;
  final Widget child;

  /// The line under row [above].
  const RowLine({super.key, required int this.above, required this.child});

  /// The line under the row it is drawn in.
  const RowLine.below({super.key, required this.child}) : above = null;

  @override
  Widget build(BuildContext context) {
    final slot = above == null
        ? context.dependOnInheritedWidgetOfExactType<_SlotScope>()
        : null;
    final rows =
        slot?.rows ??
        context.getInheritedWidgetOfExactType<_GroupScope>()?.rows;
    final index = above ?? slot?.index;
    if (rows == null || index == null) return child;
    return ListenableBuilder(
      listenable: rows,
      builder: (context, child) => AnimatedOpacity(
        opacity: rows.hidesLineBelow(index) ? 0 : 1,
        duration: RowHighlight.fade,
        child: child,
      ),
      child: child,
    );
  }
}

/// Which rows are lit, and which of their lines that touches.
class _LitRows extends ChangeNotifier {
  final _lit = <int, ({bool top, bool bottom})>{};
  bool _disposed = false;

  void set(int index, bool lit, {required bool top, required bool bottom}) {
    final before = _lit[index];
    final after = lit && (top || bottom) ? (top: top, bottom: bottom) : null;
    if (before == after) return;
    if (after == null) {
      _lit.remove(index);
    } else {
      _lit[index] = after;
    }
    _notify();
  }

  void clear(int index) {
    if (_lit.remove(index) != null) _notify();
  }

  bool hidesLineBelow(int index) =>
      (_lit[index]?.bottom ?? false) || (_lit[index + 1]?.top ?? false);

  void _notify() {
    if (_disposed) return;
    // An InkWell can put its highlight out while it is being built (it is
    // switched off), and a slot can go while the tree is torn down: the
    // lines then catch up after the frame.
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _GroupScope extends InheritedWidget {
  final _LitRows rows;

  const _GroupScope({required this.rows, required super.child});

  @override
  bool updateShouldNotify(_GroupScope oldWidget) => rows != oldWidget.rows;
}

class _SlotScope extends InheritedWidget {
  final _LitRows rows;
  final int index;

  const _SlotScope({
    required this.rows,
    required this.index,
    required super.child,
  });

  @override
  bool updateShouldNotify(_SlotScope oldWidget) =>
      rows != oldWidget.rows || index != oldWidget.index;
}

/// A pressable row inside a card's padding that lights up as every other
/// row ([RowPress]). The highlight reaches [bleed] past
/// the row on each side, out to the card's edges, in [borderRadius] corners
/// (where the card does not clip it itself); the row keeps its own size and
/// place. [onHighlightChanged] is usually [RowHighlight.of], so the lines
/// next to the row give way while it is lit.
class RowInk extends StatelessWidget {
  final VoidCallback onTap;
  final ValueChanged<bool>? onHighlightChanged;
  final EdgeInsets bleed;
  final BorderRadius? borderRadius;
  final Widget child;

  const RowInk({
    super.key,
    required this.onTap,
    this.onHighlightChanged,
    this.bleed = EdgeInsets.zero,
    this.borderRadius,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final press = RowPress(
      onTap: onTap,
      onHighlightChanged: onHighlightChanged,
      child: Padding(padding: bleed, child: child),
    );
    final radius = borderRadius;
    final ink = radius == null
        ? press
        : ClipRRect(borderRadius: radius, child: press);
    if (bleed == EdgeInsets.zero) return ink;
    return _Bleed(bleed: bleed, child: ink);
  }
}

/// Lays [child] out [bleed] larger than the room it is given and draws it
/// that much further out, while taking only the room of the child less
/// [bleed] itself: the child spills over its neighbours' padding.
class _Bleed extends SingleChildRenderObjectWidget {
  final EdgeInsets bleed;

  const _Bleed({required this.bleed, required super.child});

  @override
  _RenderBleed createRenderObject(BuildContext context) => _RenderBleed(bleed);

  @override
  void updateRenderObject(BuildContext context, _RenderBleed renderObject) {
    renderObject.bleed = bleed;
  }
}

class _RenderBleed extends RenderProxyBox {
  _RenderBleed(this._bleed);

  EdgeInsets _bleed;
  set bleed(EdgeInsets value) {
    if (value == _bleed) return;
    _bleed = value;
    markNeedsLayout();
  }

  Offset get _shift => Offset(-_bleed.left, -_bleed.top);

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(0, super.computeMinIntrinsicWidth(height) - _bleed.horizontal);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      math.max(0, super.computeMaxIntrinsicWidth(height) - _bleed.horizontal);

  @override
  double computeMinIntrinsicHeight(double width) => math.max(
    0,
    super.computeMinIntrinsicHeight(width + _bleed.horizontal) -
        _bleed.vertical,
  );

  @override
  double computeMaxIntrinsicHeight(double width) => math.max(
    0,
    super.computeMaxIntrinsicHeight(width + _bleed.horizontal) -
        _bleed.vertical,
  );

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    final size = child.getDryLayout(_inflate(constraints));
    return constraints.constrain(_bleed.deflateSize(size));
  }

  BoxConstraints _inflate(BoxConstraints c) => BoxConstraints(
    minWidth: c.minWidth + _bleed.horizontal,
    maxWidth: c.maxWidth + _bleed.horizontal,
    minHeight: c.minHeight + _bleed.vertical,
    maxHeight: c.maxHeight + _bleed.vertical,
  );

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(_inflate(constraints), parentUsesSize: true);
    size = constraints.constrain(_bleed.deflateSize(child.size));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child != null) context.paintChild(child, offset + _shift);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    return result.addWithPaintOffset(
      offset: _shift,
      position: position,
      hitTest: (result, transformed) =>
          child.hitTest(result, position: transformed),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.translateByDouble(_shift.dx, _shift.dy, 0, 1);
  }
}

/// What a row does under the finger: it turns grey (the theme's highlight
/// colour), as a row of an iOS list, and takes the tap.
///
/// The grey is there at once, without fading in, [_delay] after the finger
/// comes down: long enough for a scroll that starts on the row to pass
/// without a flash, well before a tap is told from a scroll (100 ms). It
/// fades out when the finger lifts or moves away (a scroll). A tap shorter
/// than the delay still flashes.
///
/// It draws the grey behind [child], in its own box: what is around it
/// clips it (a card's corners). [onHighlightChanged] is usually
/// [RowHighlight.of], so the lines next to the row give way meanwhile.
class RowPress extends StatefulWidget {
  /// Null: the row does not answer a press.
  final VoidCallback? onTap;
  final ValueChanged<bool>? onHighlightChanged;
  final Widget child;

  const RowPress({
    super.key,
    required this.onTap,
    this.onHighlightChanged,
    required this.child,
  });

  static const _delay = Duration(milliseconds: 40);
  static const _fade = Duration(milliseconds: 180);

  @override
  State<RowPress> createState() => _RowPressState();
}

class _RowPressState extends State<RowPress>
    with SingleTickerProviderStateMixin {
  late final _grey = AnimationController(
    vsync: this,
    reverseDuration: RowPress._fade,
  );
  Timer? _soon;
  bool _lit = false;

  /// Where the finger came down (null once it has moved away), and whether
  /// the row has been grey since.
  Offset? _down;
  bool _shown = false;

  /// Reached with a keyboard: grey while it has the focus.
  bool _focused = false;

  @override
  void dispose() {
    _soon?.cancel();
    _grey.dispose();
    super.dispose();
  }

  void _light() {
    _soon?.cancel();
    _soon = null;
    if (_lit || !mounted) return;
    _lit = true;
    _shown = true;
    _grey.value = 1;
    widget.onHighlightChanged?.call(true);
  }

  void _dim() {
    _soon?.cancel();
    _soon = null;
    if (!_lit || !mounted) return;
    _lit = false;
    _grey.reverse();
    widget.onHighlightChanged?.call(false);
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    if (onTap == null) return widget.child;
    final grey = Theme.of(context).highlightColor;
    // With a keyboard (or switch control) it takes the focus and Enter.
    return FocusableActionDetector(
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) => onTap(),
        ),
      },
      onShowFocusHighlight: (on) => setState(() => _focused = on),
      child: Listener(
        // The tap's own callbacks only come once it is told from a
        // scroll, and not at all when it loses before that: the touch
        // itself says when it began, moved away or ended.
        onPointerDown: (e) {
          _down = e.position;
          _shown = false;
          _soon?.cancel();
          _soon = Timer(RowPress._delay, _light);
        },
        onPointerMove: (e) {
          final down = _down;
          if (down != null && (e.position - down).distance > kTouchSlop) {
            _down = null;
            _dim();
          }
        },
        onPointerUp: (_) {
          // Lifted before the delay, without moving away: lit for a
          // moment all the same.
          if (!_shown && _down != null) _light();
          _dim();
        },
        onPointerCancel: (_) => _dim(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedBuilder(
            animation: _grey,
            builder: (context, child) => ColoredBox(
              color: grey.withValues(
                alpha: grey.a * (_focused ? 1 : _grey.value),
              ),
              child: child,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

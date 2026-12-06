import "package:flutter/scheduler.dart";
import "package:material_ui/material_ui.dart";

/// Hides the lines between rows next to a row that lights up under the
/// finger, as in an iOS list: while a row shows its grey press highlight the
/// lines just above and below it are gone, so the highlight reads as one
/// block; they come back with the highlight.
///
/// A list of rows puts a [RowHighlightGroup] around them, each row in a
/// [RowHighlightSlot] and each line in a [RowLine]. A row passes
/// [RowHighlight.of] to its InkWell's `onHighlightChanged`, so the lines
/// follow the InkWell's own highlight: on press, gone on scroll or release.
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

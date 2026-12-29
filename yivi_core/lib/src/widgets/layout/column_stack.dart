import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../providers/column_stack_provider.dart";
import "../../theme/yivi_motion.dart";
import "../../util/after_frame.dart";
import "../bars/app_bar.dart";
import "two_pane.dart";

/// How long the columns take to move one place.
const columnStackSlide = Duration(milliseconds: 340);
const _slide = columnStackSlide;

/// Which tab the two columns under it belong to: the key of its pages in
/// [columnStacksProvider]. Set by the home screen around each tab.
class ColumnStackTab extends InheritedWidget {
  final Object stack;

  const ColumnStackTab({super.key, required this.stack, required super.child});

  static Object? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ColumnStackTab>()?.stack;

  @override
  bool updateShouldNotify(ColumnStackTab old) => old.stack != stack;
}

/// The columns beside the rail on a wide window: always two. At the root
/// the tab's list ([listWidth] wide) and its [detail]. A further page
/// opened from a column ([StackColumn.open]) shifts everything one column
/// to the left: the list leaves, the details move to the left column and
/// the page comes in on the right, the two columns then equally wide. Back
/// (the arrow at the top left of the left column, the system's back, a
/// swipe to the right, or the row that opened it tapped again) shifts them
/// right again. The pages are kept in [columnStacksProvider], so another
/// tab and back finds them as they were; the columns keep their state as
/// they move. They slide on [YiviMotion.ease] and never fade.
class ColumnStack extends ConsumerStatefulWidget {
  /// The tab's key in [columnStacksProvider].
  final Object stack;

  /// What the detail column shows (its key): pages opened over another
  /// detail close when it changes.
  final Object? owner;
  final Widget list;
  final double listWidth;
  final Widget detail;

  /// A tablet: the list stays where it is, and a further page opens in the
  /// detail's place, over the whole right side, with the back arrow there.
  final bool holdList;

  /// The detail and every page in their column: [insets] the system's
  /// insets over it, [width] its width.
  final Widget Function(
    BuildContext context,
    Widget child,
    EdgeInsets insets,
    double width,
  )
  frame;

  const ColumnStack({
    super.key,
    required this.stack,
    required this.owner,
    required this.list,
    required this.listWidth,
    required this.detail,
    this.holdList = false,
    required this.frame,
  });

  /// The column [context] is in, when it is a column of a stack (the
  /// detail or a page): to open a further page from it.
  static StackColumn? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ColumnPlace>()?.column;

  @override
  ConsumerState<ColumnStack> createState() => _ColumnStackState();
}

/// A column of a [ColumnStack] (the detail at [level] 0, the pages after
/// it 1, 2, …), as the pages in it see it.
class StackColumn {
  final ColumnStacks _stacks;
  final Object _stack;
  final Object? _owner;
  final int level;

  /// What opened the page to this column's right, if one is open.
  final Object? openSource;

  /// Whether the list is held ([ColumnStack.holdList]): this column then
  /// fills the right side alone, and has the back arrow when it is a page.
  final bool heldList;

  const StackColumn._(
    this._stacks,
    this._stack,
    this._owner,
    this.level,
    this.openSource,
    this.heldList,
  );

  /// Whether a page is open to this column's right: it has the back arrow.
  bool get hasPageRight => openSource != null;

  /// Whether this column has the back arrow: the left of two with a page
  /// open to its right, or, beside a held list, any page.
  bool get hasBack => heldList ? level > 0 : hasPageRight;

  /// One page back from this column's arrow.
  void goBack() => heldList ? _stacks.popTo(_stack, level - 1) : back();

  /// Whether the page [source] opened is the one to this column's right:
  /// its row stays tinted.
  bool isOpen(Object source) => openSource == source;

  /// [builder]'s page to the right of this column, in place of the one
  /// there; when it is already there (its row tapped again) it closes.
  void open({required Object source, required WidgetBuilder builder}) =>
      _stacks.open(
        _stack,
        level: level,
        page: StackPage(source: source, builder: builder),
        owner: _owner,
      );

  /// This column's page closes, with the pages to its right (a page that
  /// is done: what it showed was deleted).
  void close() => _stacks.popTo(_stack, level - 1);

  /// The pages from the one at [level] on close.
  void closeFrom(int level) => _stacks.popTo(_stack, level - 1);

  /// Back to this column on the right: the pages to its right close.
  void back() => _stacks.popTo(_stack, level);

  /// Back to the tab's own two columns.
  void closeAll() => _stacks.clear(_stack);

  @override
  bool operator ==(Object other) =>
      other is StackColumn &&
      other._stack == _stack &&
      other._owner == _owner &&
      other.level == level &&
      other.openSource == openSource &&
      other.heldList == heldList;

  @override
  int get hashCode => Object.hash(_stack, _owner, level, openSource, heldList);
}

class _ColumnPlace extends InheritedWidget {
  final StackColumn column;

  const _ColumnPlace({required this.column, required super.child});

  @override
  bool updateShouldNotify(_ColumnPlace old) => old.column != column;
}

/// Opens [builder]'s page from [context]: as the next column beside the
/// rail ([ColumnStack]; [source] is the row that opens it), else pushed on
/// a route of its own.
void openColumnOrPush(
  BuildContext context, {
  required Object source,
  required WidgetBuilder builder,
}) {
  final column = ColumnStack.maybeOf(context);
  if (column != null) {
    // A page made for a route of its own: it keeps clear of the system's
    // insets through its MediaQuery, which a column has none in.
    return column.open(
      source: source,
      builder: (context) => PaneSystemInsets(child: Builder(builder: builder)),
    );
  }
  Navigator.of(context).push(MaterialPageRoute<void>(builder: builder));
}

/// Closes the page [context] is in: its column, else its route.
void closeColumnOrPop(BuildContext context) {
  final column = ColumnStack.maybeOf(context);
  if (column != null && column.level > 0) return column.close();
  Navigator.of(context).pop();
}

/// The back arrow at the top left of the left column, while a page is open
/// to its right; null elsewhere. [ColumnPage] puts it in its bar.
Widget? columnStackBack(BuildContext context) {
  final column = ColumnStack.maybeOf(context);
  if (column == null || !column.hasBack) return null;
  return KeyedSubtree(
    key: const Key("column_stack_back"),
    child: YiviBackButton(onTap: column.goBack),
  );
}

class _ColumnStackState extends ConsumerState<ColumnStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  ProviderSubscription<ColumnStackState>? _subscription;

  /// The pages open now.
  List<StackPage> _pages = const [];

  /// The pages drawn: also one on its way out to the right.
  List<StackPage> _shown = const [];

  /// Where the columns move from: how much of each number of open pages
  /// (a move cut short is a mix of two).
  Map<int, double> _from = const {0: 1};

  /// The number of open pages the columns move to.
  int _to = 0;

  /// The move's curve: linear under a finger and as it lands.
  Curve _curve = YiviMotion.ease;

  /// A swipe back holds the columns.
  bool _dragging = false;

  /// A swipe back let go too early: the columns go back.
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _listen();
    _pages = _shown = ref
        .read(columnStacksProvider.notifier)
        .of(widget.stack)
        .pages;
    _to = _pages.length;
    _from = {_to: 1};
    _controller = AnimationController(vsync: this, duration: _slide, value: 1)
      ..addStatusListener(_onStatus);
  }

  void _listen() {
    _subscription?.close();
    _subscription = ref.listenManual(
      columnStacksProvider.select(
        (s) => s[widget.stack] ?? ColumnStackState.empty,
      ),
      (_, next) => _sync(next.pages),
    );
  }

  @override
  void didUpdateWidget(ColumnStack old) {
    super.didUpdateWidget(old);
    if (old.stack != widget.stack) {
      _listen();
      _sync(ref.read(columnStacksProvider.notifier).of(widget.stack).pages);
    }
    // Another detail: what was opened from the one before goes. Not when
    // the pages were handed over for it (the phone turned).
    if (old.owner != widget.owner) {
      final stacks = ref.read(columnStacksProvider.notifier);
      final state = stacks.of(widget.stack);
      if (state.pages.isNotEmpty && state.owner != widget.owner) {
        afterFrame(() => stacks.clear(widget.stack));
      }
    }
  }

  @override
  void dispose() {
    _subscription?.close();
    _controller.dispose();
    super.dispose();
  }

  /// How much of each number of open pages the columns show now.
  Map<int, double> _weights() {
    final t = _curve.transform(_controller.value);
    final weights = <int, double>{};
    for (final MapEntry(:key, :value) in _from.entries) {
      weights[key] = (weights[key] ?? 0) + value * (1 - t);
    }
    weights[_to] = (weights[_to] ?? 0) + t;
    weights.removeWhere((_, w) => w == 0);
    return weights;
  }

  /// [pages] opened or closed: the columns move to them from where they
  /// are now.
  void _sync(List<StackPage> pages) {
    if (!mounted) return;
    setState(() {
      // A page closing stays drawn until it is out of sight.
      final closing =
          pages.length < _shown.length &&
          pages.indexed.every((p) => identical(p.$2, _shown[p.$1]));
      if (!closing) _shown = pages;
      _pages = pages;
    });
    if (pages.length == _to) return;
    _moveTo(pages.length);
  }

  void _moveTo(int depth) {
    _from = _weights();
    _to = depth;
    _curve = YiviMotion.ease;
    _controller
      ..duration = YiviMotion.duration(context, _slide)
      ..forward(from: 0);
  }

  void _onStatus(AnimationStatus status) {
    if (!mounted) return;
    if (status == AnimationStatus.completed) {
      setState(() {
        _from = {_to: 1};
        _shown = _pages;
        _curve = YiviMotion.ease;
      });
    } else if (status == AnimationStatus.dismissed && _cancelling) {
      // A swipe back let go too early: the columns are back where they
      // were (settled as the move completes).
      _cancelling = false;
      _to = _from.keys.single;
      _from = {_to: 1};
      _curve = YiviMotion.ease;
      _controller.value = 1;
    }
  }

  // ─── The swipe back ────────────────────────────────────────────────

  double _half = 1;

  void _onDragStart(DragStartDetails details) {
    if (_pages.isEmpty || _controller.isAnimating) return;
    _dragging = true;
    _from = {_pages.length: 1};
    _to = _pages.length - 1;
    _curve = Curves.linear;
    _controller.value = 0;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (!_dragging) return;
    _controller.value += details.primaryDelta! / _half;
  }

  void _onDragEnd(DragEndDetails details) {
    if (!_dragging) return;
    _dragging = false;
    final velocity = details.velocity.pixelsPerSecond.dx / _half;
    final close = velocity.abs() >= 1 ? velocity > 0 : _controller.value > 0.5;
    final duration = YiviMotion.duration(context, _slide);
    if (close) {
      // The page closes; the columns land where they are going.
      ref.read(columnStacksProvider.notifier).popTo(widget.stack, _to);
      _controller.animateTo(
        1,
        duration: duration * (1 - _controller.value),
        curve: Curves.easeOut,
      );
    } else {
      _cancelling = true;
      _controller.animateBack(
        0,
        duration: duration * _controller.value,
        curve: Curves.easeOut,
      );
    }
  }

  // ─── Layout ────────────────────────────────────────────────────────

  /// Column [c]'s left edge and width (0 the list, 1 the detail, then the
  /// pages) with [depth] pages open, in [width] beside the rail.
  (double, double) _place(int c, int depth, double width) {
    final half = width / 2;
    final list = widget.listWidth;
    if (widget.holdList) {
      // The list stays; the right side shows one column, the last.
      final right = width - list;
      if (c == 0) return (0, list);
      return (list + (c - 1 - depth) * right, right);
    }
    if (depth == 0) {
      return switch (c) {
        0 => (0, list),
        1 => (list, width - list),
        _ => (width + (c - 2) * half, half),
      };
    }
    if (c == 0) return ((1 - depth) * half - list, list);
    return ((c - depth) * half, half);
  }

  @override
  Widget build(BuildContext context) {
    final stacks = ref.read(columnStacksProvider.notifier);
    final insets = MediaQuery.paddingOf(context);
    final open = _pages;
    StackColumn column(int level) => StackColumn._(
      stacks,
      widget.stack,
      widget.owner,
      level,
      level < open.length ? open[level].source : null,
      widget.holdList,
    );
    // Built once per change, not per frame of a move.
    final pages = [
      for (final (i, page) in _shown.indexed)
        KeyedSubtree(
          key: ObjectKey(page),
          child: _ColumnPlace(
            column: column(i + 1),
            child: Builder(builder: page.builder),
          ),
        ),
    ];
    final detail = _ColumnPlace(column: column(0), child: widget.detail);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        _half = widget.holdList ? width - widget.listWidth : width / 2;
        final stack = AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final weights = _weights();
            (double, double) sliding(int c) {
              var left = 0.0, w = 0.0;
              for (final MapEntry(key: depth, value: weight)
                  in weights.entries) {
                final (l, cw) = _place(c, depth, width);
                left += l * weight;
                w += cw * weight;
              }
              return (left, w);
            }

            // A column is as wide as where it is going from the start of
            // a move: its content is laid out once, not again for every
            // frame while it slides (lines breaking anew as it narrows).
            // What then sticks out is under the next column or out of
            // sight.
            (double, double) place(int c) {
              final (left, _) = sliding(c);
              return (left, _place(c, _to, width).$2);
            }

            Widget positioned(int c, Key key, Widget child) {
              final (left, w) = place(c);
              // Beside a held list a column is out of sight left of it.
              final from = widget.holdList && c > 0 ? widget.listWidth : 0.0;
              final inSight = left < width - 0.5 && left + w > from + 0.5;
              return Positioned(
                key: key,
                left: left,
                top: 0,
                bottom: 0,
                width: w,
                child: Offstage(
                  offstage: !inSight,
                  child: TickerMode(enabled: inSight, child: child),
                ),
              );
            }

            Widget framed(int c, Key key, Widget child) {
              final (left, w) = place(c);
              // The right edge's inset only for a column that reaches it.
              final right = (insets.right - (width - left - w)).clamp(
                0.0,
                insets.right,
              );
              return positioned(
                c,
                key,
                widget.frame(
                  context,
                  child,
                  insets.copyWith(left: 0, right: right),
                  w,
                ),
              );
            }

            final columns = [
              framed(1, const ValueKey("detail"), detail),
              for (final (i, page) in pages.indexed)
                framed(i + 2, page.key!, page),
            ];
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                positioned(0, const ValueKey("list"), widget.list),
                if (widget.holdList)
                  // The columns slide in the right side only, never over
                  // the list.
                  Positioned.fill(
                    child: ClipRect(
                      clipper: _RightOf(widget.listWidth),
                      child: Stack(children: columns),
                    ),
                  )
                else
                  ...columns,
              ],
            );
          },
        );
        // Always the same widgets, with or without pages open: the
        // columns keep their state.
        final swipe = _pages.isNotEmpty || _dragging;
        return GestureDetector(
          // Also on a column's empty parts; what is in a column takes a
          // sideways drag first (a row of cards that scrolls).
          behavior: HitTestBehavior.translucent,
          // Not a thing to land on for a screen reader: the bar has a button.
          excludeFromSemantics: true,
          onHorizontalDragStart: swipe ? _onDragStart : null,
          onHorizontalDragUpdate: swipe ? _onDragUpdate : null,
          onHorizontalDragEnd: swipe ? _onDragEnd : null,
          onHorizontalDragCancel: swipe
              ? () => _onDragEnd(DragEndDetails())
              : null,
          child: stack,
        );
      },
    );
  }
}

/// What is right of [left].
class _RightOf extends CustomClipper<Rect> {
  final double left;

  const _RightOf(this.left);

  @override
  Rect getClip(Size size) => Rect.fromLTRB(left, 0, size.width, size.height);

  @override
  bool shouldReclip(_RightOf old) => old.left != left;
}

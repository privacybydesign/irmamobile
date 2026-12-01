import "package:collection/collection.dart";
import "package:flutter/rendering.dart";
import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_motion.dart";
import "../../../util/after_frame.dart";
import "../../../widgets/bars/action_bar.dart";
import "../../../widgets/bars/floating_bar_placement.dart";
import "../../../widgets/sheet/sheet.dart";
import "../layout/session_layout.dart";

/// The one bar of a request's pages, which stays where it is while the
/// pages under it change (the add step, the overview, "Kies wat je deelt",
/// the choice pages), as the buttons of a sheet do: the button of the page
/// on top shows in it, and when another page comes on top only the words
/// change, crossing over in place.
///
/// [builder] builds the flow's own navigator with [observer], so the bar
/// knows which page is on top. Upright the bar is at the bottom of the
/// screen, and the pages get its height as their bottom padding (as a
/// scaffold's bar). Held sideways and on a tablet it is at the bottom of
/// the left column, where a page's panel has its button
/// ([SessionPanel.action]); the panel keeps that room free.
///
/// Sheets opened from the pages go over everything, the bar too
/// ([SheetsOverEverything]).
class FlowBarHost extends StatefulWidget {
  final Widget Function(BuildContext context, NavigatorObserver observer)
  builder;

  const FlowBarHost({super.key, required this.builder});

  @override
  State<FlowBarHost> createState() => _FlowBarHostState();
}

class _FlowBarHostState extends State<FlowBarHost> {
  /// The flow's pages, bottom first.
  final _routes = <Route<dynamic>>[];

  /// The buttons the pages give, in the order the pages came.
  final _slots = <_FlowBarSlotState>[];

  /// How high the bar's content is: the room a panel keeps for it.
  final _height = ValueNotifier<double>(0);

  /// How high the whole bar is upright: the room a page keeps for it at
  /// its bottom, as it did for its own bar.
  final _barHeight = ValueNotifier<double>(0);

  /// Ticks when the bar should show something else. Only the bar listens:
  /// the pages do not build again for it.
  final _changes = ValueNotifier<int>(0);

  late final _observer = _Observer(_routesChanged);

  @override
  void dispose() {
    _height.dispose();
    _barHeight.dispose();
    _changes.dispose();
    super.dispose();
  }

  void _routesChanged(void Function(List<Route<dynamic>> routes) change) {
    change(_routes);
    _rebuild();
  }

  /// After this frame: a page tells while it builds.
  void _rebuild() => afterFrame(() {
    if (mounted) _changes.value++;
  });

  void _add(_FlowBarSlotState slot) {
    _slots.add(slot);
    _rebuild();
  }

  void _remove(_FlowBarSlotState slot) {
    _slots.remove(slot);
    _rebuild();
  }

  /// The button of the page on top: the top page that has one, its newest
  /// (the add step and the overview are one page, the overview comes
  /// after).
  _FlowBarSlotState? get _current {
    for (final route in _routes.reversed) {
      final slot = _slots.lastWhereOrNull((s) => s.route == route);
      if (slot != null) return slot;
    }
    return _slots.lastOrNull;
  }

  /// The content of the bar: the button of the page on top, crossing
  /// over to the next one's.
  Widget _content(BuildContext context, _FlowBarSlotState current) => _Measure(
    onHeight: (h) => afterFrame(() => _height.value = h),
    child: AnimatedSwitcher(
      duration: YiviMotion.duration(context, const Duration(milliseconds: 200)),
      // The new button is there at once, whole; the old one lies on top of
      // it and fades away. So the pill never thins (two half-faded pills
      // over the page flicker), only its words cross over.
      transitionBuilder: (child, animation) => AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) {
          final leaving =
              animation.status == AnimationStatus.reverse ||
              animation.status == AnimationStatus.dismissed;
          return Opacity(opacity: leaving ? animation.value : 1, child: child);
        },
      ),
      // The buttons on one line: what is above them (a reason, the
      // progress) grows or shrinks above it. The old one on top.
      layoutBuilder: (shown, previous) => Stack(
        alignment: Alignment.bottomCenter,
        children: [
          ?shown,
          for (final p in previous) IgnorePointer(child: p),
        ],
      ),
      child: KeyedSubtree(
        key: ObjectKey(current),
        child: _FoldScope(slot: current, child: current.widget.content),
      ),
    ),
  );

  /// [bar] built again when the bar should change; nothing without a page
  /// that has a button.
  Widget _bar(Widget Function(_FlowBarSlotState current) bar) =>
      ValueListenableBuilder<int>(
        key: const Key("flow_bar"),
        valueListenable: _changes,
        builder: (context, _, _) {
          final current = _current;
          return current == null ? const SizedBox.shrink() : bar(current);
        },
      );

  @override
  Widget build(BuildContext context) {
    final pages = _FlowBarScope(
      host: this,
      child: SheetsOverEverything(child: widget.builder(context, _observer)),
    );
    if (!SessionLayout.of(context).split) {
      // At the bottom, over the pages, which keep its room free.
      return Stack(
        children: [
          Positioned.fill(child: pages),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _bar(
              (current) => _Measure(
                // A folded part of the button's page still counts: the page
                // keeps its room.
                extra: () => current.folded,
                onHeight: (h) => afterFrame(() => _barHeight.value = h),
                child: ActionBar(actions: [_content(context, current)]),
              ),
            ),
          ),
        ],
      );
    }
    // Where the panel's button is: the left column of the sideways layout
    // ([SidewaysLayout]), at the bottom.
    return LayoutBuilder(
      builder: (context, constraints) {
        final left = sidewaysMargin(context);
        final right = sidewaysMargin(context, end: true);
        final room = constraints.maxWidth - left - right;
        final width = room < sidewaysMaxWidth ? room : sidewaysMaxWidth;
        return Stack(
          children: [
            Positioned.fill(child: pages),
            Positioned(
              left: left + (room - width) / 2,
              width: (width - sidewaysColumnGap) / 2,
              bottom: FloatingBarPlacement.buttonBottom(context),
              child: _bar((current) => _content(context, current)),
            ),
          ],
        );
      },
    );
  }
}

/// Keeps the flow's list of pages as its navigator changes it.
class _Observer extends NavigatorObserver {
  final void Function(void Function(List<Route<dynamic>>)) changed;

  _Observer(this.changed);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      changed((routes) => routes.add(route));

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      changed((routes) => routes.remove(route));

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      changed((routes) => routes.remove(route));

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      changed((routes) {
        final at = oldRoute == null ? -1 : routes.indexOf(oldRoute);
        if (at < 0) {
          if (newRoute != null) routes.add(newRoute);
        } else if (newRoute != null) {
          routes[at] = newRoute;
        } else {
          routes.removeAt(at);
        }
      });
}

class _FlowBarScope extends InheritedWidget {
  final _FlowBarHostState host;

  const _FlowBarScope({required this.host, required super.child});

  @override
  bool updateShouldNotify(_FlowBarScope old) => old.host != host;
}

/// What a page of the flow puts where its button goes.
abstract final class FlowBar {
  /// The page's button and what goes above it ([content]): in the flow,
  /// given to its bar (the page keeps the room in its [panel], or nothing
  /// at the bottom, where the flow's bar is); elsewhere the page's own bar
  /// ([ActionBar]), or with [panel] the content itself.
  static Widget slot(
    BuildContext context, {
    required Widget content,
    bool panel = false,
  }) {
    final scope = context.getInheritedWidgetOfExactType<_FlowBarScope>();
    if (scope == null) return panel ? content : ActionBar(actions: [content]);
    return _FlowBarSlot(host: scope.host, content: content, panel: panel);
  }

  /// [child] in the bar, folded away as [shown] goes from 1 to 0: its
  /// height shrinks and it fades. The page under the bar keeps the room of
  /// the whole bar, [child] unfolded, so its list does not change length
  /// while [child] folds; only the bar's top edge moves.
  static Widget fold({required double shown, required Widget child}) =>
      _Fold(shown: shown, child: child);

  /// Whether [context] is in a flow whose bar holds the buttons.
  static bool holds(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_FlowBarScope>() != null;
}

class _FlowBarSlot extends StatefulWidget {
  final _FlowBarHostState host;
  final Widget content;
  final bool panel;

  const _FlowBarSlot({
    required this.host,
    required this.content,
    required this.panel,
  });

  @override
  State<_FlowBarSlot> createState() => _FlowBarSlotState();
}

class _FlowBarSlotState extends State<_FlowBarSlot> {
  Route<dynamic>? route;

  /// How much of its content is folded away ([FlowBar.fold]).
  double folded = 0;

  @override
  void initState() {
    super.initState();
    widget.host._add(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    route = ModalRoute.of(context);
  }

  @override
  void didUpdateWidget(_FlowBarSlot old) {
    super.didUpdateWidget(old);
    // New words or a new state of the button: the bar shows them.
    widget.host._rebuild();
  }

  @override
  void dispose() {
    widget.host._remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The room the flow's bar takes: in the panel, or at the bottom of the
    // page (where the page's own bar was, so the page scrolls as it did).
    return IgnorePointer(
      child: ValueListenableBuilder<double>(
        valueListenable: widget.panel
            ? widget.host._height
            : widget.host._barHeight,
        builder: (context, height, _) => SizedBox(height: height),
      ),
    );
  }
}

/// Tells its child's height after each layout, plus [extra].
class _Measure extends SingleChildRenderObjectWidget {
  final ValueChanged<double> onHeight;
  final double Function()? extra;

  const _Measure({required this.onHeight, this.extra, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasure(onHeight, extra);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasure render) => render
    ..onHeight = onHeight
    ..extra = extra;
}

class _RenderMeasure extends RenderProxyBox {
  _RenderMeasure(this.onHeight, this.extra);

  ValueChanged<double> onHeight;
  double Function()? extra;
  double? _last;

  @override
  void performLayout() {
    super.performLayout();
    // The fold below has been laid out by now: its folded part is current.
    final height = size.height + (extra?.call() ?? 0);
    if (height != _last) {
      _last = height;
      onHeight(height);
    }
  }
}

/// Which page's content this is, for a [_Fold] in it.
class _FoldScope extends InheritedWidget {
  final _FlowBarSlotState slot;

  const _FoldScope({required this.slot, required super.child});

  @override
  bool updateShouldNotify(_FoldScope old) => old.slot != slot;
}

class _Fold extends SingleChildRenderObjectWidget {
  final double shown;

  const _Fold({required this.shown, super.child});

  _FlowBarSlotState? _slot(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_FoldScope>()?.slot;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFold(shown, _slot(context));

  @override
  void updateRenderObject(BuildContext context, _RenderFold render) => render
    ..shown = shown
    ..slot = _slot(context);
}

/// Its child at its own height, shown for [shown] of it from the top and
/// faded as much; the rest is told to [slot] as folded.
class _RenderFold extends RenderProxyBox {
  _RenderFold(this._shown, this.slot);

  _FlowBarSlotState? slot;

  double get shown => _shown;
  double _shown;
  set shown(double value) {
    if (value == _shown) return;
    _shown = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      slot?.folded = 0;
      return;
    }
    child.layout(constraints.loosen(), parentUsesSize: true);
    final full = child.size.height;
    size = constraints.constrain(Size(child.size.width, full * _shown));
    slot?.folded = full - size.height;
  }

  @override
  void detach() {
    slot?.folded = 0;
    super.detach();
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _shown == 1 && super.hitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null || _shown == 0) return;
    if (_shown == 1) return context.paintChild(child, offset);
    context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      (context, offset) => context.pushOpacity(
        offset,
        (255 * _shown).round(),
        (context, offset) => context.paintChild(child, offset),
      ),
    );
  }
}

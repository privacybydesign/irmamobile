import "dart:math" as math;

import "package:collection/collection.dart";
import "package:flutter/rendering.dart";
import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/after_frame.dart";
import "../../../widgets/bars/action_bar.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/sheet/sheet.dart";
import "../layout/session_layout.dart";
import "../requestor/requestor_card.dart";
import "disclosure_keys.dart";

/// The one bar of a request's pages, which stays where it is while the
/// pages under it change (the add step, the overview, "Kies wat je deelt",
/// the choice pages), as the buttons of a sheet do: the button of the page
/// on top shows in it, and when another page comes on top it changes at
/// once, in place.
///
/// [builder] builds the flow's own navigator with [observer], so the bar
/// knows which page is on top. Upright the bar is at the bottom of the
/// screen, and the pages get its height as their bottom padding (as a
/// scaffold's bar).
///
/// Held sideways and on a tablet ([useSessionSplit]) the host holds the
/// left column: who asks (the [FlowBar.panelTop] of the flow's first page)
/// and the button under it, which stay put while the pages change in the
/// right column, where the flow's navigator is. Each page there is only
/// that column ([FlowBar.held]), with its own bar and back arrow. On a
/// phone the button is at the foot of the left column; on a tablet right
/// under who asks.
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

  /// Who asks, as the pages give it for the held left column, in the order
  /// the pages came.
  final _tops = <_FlowPanelTopState>[];

  /// How high the whole bar is upright: the room a page keeps for it at
  /// its bottom, as it did for its own bar.
  final _barHeight = ValueNotifier<double>(0);

  /// Ticks when the bar should show something else. Only the bar listens:
  /// the pages do not build again for it.
  final _changes = ValueNotifier<int>(0);

  late final _observer = _Observer(_routesChanged);

  @override
  void dispose() {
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

  void _addTop(_FlowPanelTopState top) {
    _tops.add(top);
    _rebuild();
  }

  void _removeTop(_FlowPanelTopState top) {
    _tops.remove(top);
    _rebuild();
  }

  /// Who asks in the held left column: that of the flow's first page, its
  /// newest (the add step and the overview are one page). The pages over it
  /// never change it.
  _FlowPanelTopState? get _top {
    for (final route in _routes) {
      final top = _tops.lastWhereOrNull((t) => t.route == route);
      if (top != null) return top;
    }
    return _tops.lastOrNull;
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

  /// The content of the bar: the button of the page on top. When another
  /// page comes on top it switches in one frame, a hard cut: no fade of
  /// the old over the new (two labels on one button).
  Widget _content(BuildContext context, _FlowBarSlotState current) =>
      KeyedSubtree(
        key: ObjectKey(current),
        child: _columnButton(context, current.widget.content),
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
    if (!useRequestSplit(context)) {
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
                onHeight: (h) => afterFrame(() => _barHeight.value = h),
                child: ActionBar(actions: [_content(context, current)]),
              ),
            ),
          ),
        ],
      );
    }
    return _held(context, pages);
  }

  /// Held sideways and on a tablet: the left column held (who asks and the
  /// button), the pages in the right column. The columns are those of a
  /// [SidewaysLayout]; the pages get [_reach] more at each side for their
  /// own side padding, so their bars' buttons and their content line up
  /// with the column, and are clipped there: a page sliding in or out never
  /// goes over the left column.
  Widget _held(BuildContext context, Widget pages) {
    final tablet = isTabletWindow(context);
    final media = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final left = sidewaysMargin(context);
        final right = sidewaysMargin(context, end: true);
        final room = constraints.maxWidth - left - right;
        final width = math.min(room, sidewaysMaxWidth);
        final start = left + (room - width) / 2;
        final column = (width - sidewaysColumnGap) / 2;
        return ColoredBox(
          color: YiviPalette.of(context).background,
          child: Stack(
            children: [
              // Behind both columns, for a party nobody vouches for.
              Positioned.fill(
                child: ValueListenableBuilder<int>(
                  valueListenable: _changes,
                  builder: (context, _, _) => TrustWash(
                    on: _top?.widget.unknown ?? false,
                    washKey: DisclosureKeys.trustWash,
                    height: TrustWash.sidewaysHeight,
                    fill: true,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              Positioned(
                left: start,
                width: column,
                top: 0,
                bottom: 0,
                // Laid out as under a page's bar, as the panels of the
                // split pages are: from the same top.
                child: MediaQuery(
                  data: media.copyWith(
                    padding: media.padding.copyWith(
                      top: media.padding.top + YiviAppBar.toolbarHeight,
                    ),
                  ),
                  child: ValueListenableBuilder<int>(
                    valueListenable: _changes,
                    builder: (context, _, _) => SessionPanel(
                      key: DisclosureKeys.panel,
                      top: _top?.widget.top,
                      actionUnderTop: tablet,
                      action: _bar((current) => _content(context, current)),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: start + column + sidewaysColumnGap - _reach,
                width: column + 2 * _reach,
                top: 0,
                bottom: 0,
                child: ClipRect(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeLeft: true,
                    removeRight: true,
                    child: pages,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// How far the right column's pages reach past it at each side: their own
  /// side padding.
  static const double _reach = YiviSpace.pageSide;
}

/// A tablet's one column ([useSessionColumn]): the button
/// [sessionColumnButtonWidth] wide in the middle, not as wide as the bar.
Widget _columnButton(BuildContext context, Widget content) =>
    useSessionColumn(context)
    ? Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: sessionColumnButtonWidth),
          child: content,
        ),
      )
    : content;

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
  /// Whether [context] is a page of a flow whose left column is held
  /// ([FlowBarHost], held sideways and on a tablet): the page is then only
  /// the right column, with its own bar; who asks and the button are in
  /// the held column.
  static bool held(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_FlowBarScope>() != null &&
      useRequestSplit(context);

  /// Who asks ([top], the party's hero) for the held left column, from the
  /// flow's first page; [unknown]: nobody vouches for the party, and the
  /// red wash is behind both columns. Takes no room. Nothing outside a
  /// flow.
  static Widget panelTop(
    BuildContext context, {
    required Widget top,
    required bool unknown,
  }) {
    final scope = context.getInheritedWidgetOfExactType<_FlowBarScope>();
    if (scope == null) return const SizedBox.shrink();
    return _FlowPanelTop(host: scope.host, top: top, unknown: unknown);
  }

  /// The page's button and what goes above it ([content]): in the flow,
  /// given to its bar (the page keeps the room at its bottom, where the
  /// flow's bar is; none when the left column is held); elsewhere the
  /// page's own bar ([ActionBar]), or with [panel] the content itself.
  static Widget slot(
    BuildContext context, {
    required Widget content,
    bool panel = false,
  }) {
    final scope = context.getInheritedWidgetOfExactType<_FlowBarScope>();
    if (scope == null) {
      return panel
          ? content
          : ActionBar(actions: [_columnButton(context, content)]);
    }
    return _FlowBarSlot(host: scope.host, content: content);
  }
}

class _FlowBarSlot extends StatefulWidget {
  final _FlowBarHostState host;
  final Widget content;

  const _FlowBarSlot({required this.host, required this.content});

  @override
  State<_FlowBarSlot> createState() => _FlowBarSlotState();
}

class _FlowBarSlotState extends State<_FlowBarSlot> {
  Route<dynamic>? route;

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
    // In the held left column: no room here.
    if (useRequestSplit(context)) return const SizedBox.shrink();
    // The room the flow's bar takes at the bottom of the page (where the
    // page's own bar was, so the page scrolls as it did).
    return IgnorePointer(
      child: ValueListenableBuilder<double>(
        valueListenable: widget.host._barHeight,
        builder: (context, height, _) => SizedBox(height: height),
      ),
    );
  }
}

class _FlowPanelTop extends StatefulWidget {
  final _FlowBarHostState host;
  final Widget top;
  final bool unknown;

  const _FlowPanelTop({
    required this.host,
    required this.top,
    required this.unknown,
  });

  @override
  State<_FlowPanelTop> createState() => _FlowPanelTopState();
}

class _FlowPanelTopState extends State<_FlowPanelTop> {
  Route<dynamic>? route;

  @override
  void initState() {
    super.initState();
    widget.host._addTop(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    route = ModalRoute.of(context);
  }

  @override
  void didUpdateWidget(_FlowPanelTop old) {
    super.didUpdateWidget(old);
    widget.host._rebuild();
  }

  @override
  void dispose() {
    widget.host._removeTop(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Tells its child's height after each layout.
class _Measure extends SingleChildRenderObjectWidget {
  final ValueChanged<double> onHeight;

  const _Measure({required this.onHeight, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasure(onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasure render) =>
      render.onHeight = onHeight;
}

class _RenderMeasure extends RenderProxyBox {
  _RenderMeasure(this.onHeight);

  ValueChanged<double> onHeight;
  double? _last;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (height != _last) {
      _last = height;
      onHeight(height);
    }
  }
}

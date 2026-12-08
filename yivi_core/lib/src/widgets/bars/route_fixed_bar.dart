import "package:flutter/rendering.dart";
import "package:material_ui/material_ui.dart";

import "../../theme/back_swipe_transitions.dart";
import "../../util/adaptive_layout.dart";

/// Where a bar's button sits. Every bar puts its 44 pt buttons at the same
/// places under the status bar (see `YiviAppBar.toolbarHeight`), so a button
/// at the same spot on two pages is at the same place on the screen.
@immutable
class BarSpot {
  /// 0 at the leading edge; at the trailing edge, -1 for the last button,
  /// -2 for the one before it, and so on.
  final int index;

  const BarSpot._(this.index);

  static const start = BarSpot._(0);

  /// The [n]th button from the trailing edge, 0 for the last.
  const BarSpot.end(int n) : this._(-1 - n);

  @override
  bool operator ==(Object other) => other is BarSpot && other.index == index;

  @override
  int get hashCode => index.hashCode;

  @override
  String toString() => "BarSpot($index)";
}

/// A bar button that says itself what it is (see `barButtonLook`): two
/// pages' buttons at a spot are the same when their looks are equal.
abstract interface class BarButtonWithLook implements Widget {
  Object barLook(BuildContext context);
}

/// Where two pages that change are, as the bar's buttons and titles follow
/// it: 0 on the first page, 1 on the second (the page pushed over it), on
/// the curve the page itself moves on, so for a pop it runs back from 1 to
/// 0 and under a finger it follows the finger.
abstract final class BarProgress {
  /// [t], the page on top's own animation (1 when it is fully in), on the
  /// curve the page moves on: iOS's push curve, flipped going back, none
  /// while a finger moves it ([linear]).
  static double of(double t, {required bool reverse, required bool linear}) {
    if (t <= 0 || t >= 1 || linear) return t.clamp(0.0, 1.0);
    final curve = reverse
        ? Curves.fastEaseInToSlowEaseOut.flipped
        : Curves.fastEaseInToSlowEaseOut;
    return curve.transform(t);
  }

  static double _clamp(double x) => x.clamp(0.0, 1.0);

  /// How much of the second page's title shows at [q], and how far right of
  /// its place it is: it comes in from 150 pt to the right, from 35 %.
  static double arrivingTitleOpacity(double q) => _clamp((q - 0.35) / 0.55);
  static double arrivingTitleShift(double q) => 150 * (1 - q);

  /// The first page's title at [q]: it goes 83 pt left, gone by 40 %.
  static double leavingTitleOpacity(double q) => 1 - _clamp(q / 0.4);
  static double leavingTitleShift(double q) => -83 * q;

  /// A button only the second page has, at [q]: it fades in from 10 % to
  /// 70 %, where it is.
  static double arrivingButtonOpacity(double q) => _clamp((q - 0.1) / 0.6);

  /// A button only the first page has, at [q]: gone by 40 %, where it is.
  static double leavingButtonOpacity(double q) => 1 - _clamp(q / 0.4);
}

/// How a bar button shows while its page changes, as on iOS 18: one that
/// both pages have at the same spot stays as it is (the page on top draws
/// it, the one under it hides its own); one that only one page has fades
/// in or out where it is ([BarProgress]). A different button at the same
/// spot does both at once: they cross-fade.
@immutable
class BarButtonMotion {
  final double opacity;

  /// Always 1: buttons do not grow or shrink.
  final double scale;

  const BarButtonMotion._(this.opacity) : scale = 1;

  static const still = BarButtonMotion._(1);
  static const hidden = BarButtonMotion._(0);

  /// A button of one of two pages that change, at [q] ([BarProgress]):
  /// - [top]: whether it is on the second page (the one on top);
  /// - [shared]: whether the other page has the same button at its spot.
  factory BarButtonMotion.of({
    required bool top,
    required bool shared,
    required double q,
  }) {
    // One copy of a shared button shows in every frame: the page on top's
    // once it has moved at all, the other's before (the first frame of a
    // push, the last of a pop), so they never both show or both hide.
    if (shared) return (top == q > 0) ? still : hidden;
    return BarButtonMotion._(
      top
          ? BarProgress.arrivingButtonOpacity(q)
          : BarProgress.leavingButtonOpacity(q),
    );
  }

  bool get isStill => opacity >= 1 && scale == 1;

  /// Not there for a finger or a screen reader.
  bool get gone => opacity < 0.05;

  @override
  bool operator ==(Object other) =>
      other is BarButtonMotion &&
      other.opacity == opacity &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(opacity, scale);

  @override
  String toString() => "BarButtonMotion($opacity, $scale)";
}

/// One bar of a page in the registry: what it has at each spot, where each
/// of those buttons is drawn, and what its title is (null: never the same
/// as another's).
class _BarEntry {
  final Map<BarSpot, Object> looks;
  final Map<BarSpot, BarButtonSource> sources;
  final Object? title;

  const _BarEntry(this.looks, this.sources, this.title);
}

/// What each page of a navigator has in its bar while it is shown: its
/// buttons, by spot, so two pages that change know which buttons they
/// share, and the page on top can draw the other's. A page with more than
/// one bar (the home tabs' and an open card's) adds them up.
class _BarRegistry {
  static final _byNavigator =
      Expando<Map<Route<dynamic>, Map<Object, _BarEntry>>>();

  static Map<Route<dynamic>, Map<Object, _BarEntry>> _of(
    NavigatorState navigator,
  ) => _byNavigator[navigator] ??= {};

  static void put(
    NavigatorState navigator,
    Route<dynamic> route,
    Object bar,
    _BarEntry entry,
  ) => (_of(navigator)[route] ??= {})[bar] = entry;

  static void remove(
    NavigatorState navigator,
    Route<dynamic> route,
    Object bar,
  ) {
    final routes = _of(navigator);
    final bars = routes[route];
    if (bars == null) return;
    bars.remove(bar);
    if (bars.isEmpty) routes.remove(route);
  }

  /// The looks at each spot of [route]'s bars.
  static Map<BarSpot, Set<Object>> buttonsOf(
    NavigatorState navigator,
    Route<dynamic> route,
  ) {
    final out = <BarSpot, Set<Object>>{};
    for (final bar in _of(navigator)[route]?.values ?? const <_BarEntry>[]) {
      for (final MapEntry(:key, :value) in bar.looks.entries) {
        (out[key] ??= {}).add(value);
      }
    }
    return out;
  }

  /// What the titles of [route]'s bars are.
  static Set<Object> titlesOf(NavigatorState navigator, Route<dynamic> route) =>
      {
        for (final bar in _of(navigator)[route]?.values ?? const <_BarEntry>[])
          ?bar.title,
      };

  /// Every button of [route]'s bars: its spot, what it is, and where it is
  /// drawn.
  static List<(BarSpot, Object, BarButtonSource)> sourcesOf(
    NavigatorState navigator,
    Route<dynamic> route,
  ) => [
    for (final bar in _of(navigator)[route]?.values ?? const <_BarEntry>[])
      for (final MapEntry(key: spot, value: look) in bar.looks.entries)
        if (bar.sources[spot] case final source?) (spot, look, source),
  ];

  /// The bar of [route] that draws the buttons of the page under it while
  /// it comes or goes: its first.
  static Object? firstBar(NavigatorState navigator, Route<dynamic> route) =>
      _of(navigator)[route]?.keys.firstOrNull;

  /// The route [route] changes with now, among the routes with a bar: the
  /// one whose animation moves [route]'s secondary animation (one coming in
  /// over it or going), or, when [over] is false, the one whose secondary
  /// animation [route]'s own animation moves (the one under it).
  static Route<dynamic>? partner(
    NavigatorState navigator,
    ModalRoute<dynamic> route, {
    required bool over,
  }) {
    final mine = over
        ? _source(route.secondaryAnimation!)
        : _source(route.animation!);
    for (final other in _of(navigator).keys) {
      if (other == route || other is! ModalRoute) continue;
      final theirs = over
          ? _source(other.animation!)
          : _source(other.secondaryAnimation!);
      if (identical(theirs, mine)) return other;
    }
    return null;
  }

  /// What drives [animation]: the controller under its proxies.
  static Animation<double> _source(Animation<double> animation) {
    var a = animation;
    while (true) {
      if (a is ProxyAnimation && a.parent != null) {
        a = a.parent!;
      } else if (a is TrainHoppingAnimation && a.currentTrain != null) {
        a = a.currentTrain!;
      } else {
        return a;
      }
    }
  }
}

/// How a page's bar takes part in a push, as on iOS 18: its buttons do not
/// move with the page, they hand over in place to the next page's
/// ([BarButtonMotion]); its title stays in the bar and hands over to the
/// next page's title ([title]); the rest of the bar (its band) moves with
/// its page ([RouteFixedBar]).
class BarRole {
  final BarButtonMotion Function(BarSpot spot)? _motion;

  /// The title's opacity and shift now, while pages change.
  final (double, double) Function()? _title;

  /// Where the page is at rest, while it moves: the buttons are drawn
  /// there ([_Unmoved]).
  final RenderBox? _anchor;
  final RenderBox? _overlay;
  final double _tick;
  final Map<BarSpot, BarButtonSource> _sources;

  /// Whether the title sits on whole pixels at rest ([RouteFixedBar.title]):
  /// one both pages have then shows the same in every frame.
  final bool _snapTitle;

  /// The buttons of the page under this one that this bar draws while this
  /// page comes or goes (see [BarGhost]).
  final List<Widget> _ghosts;

  BarRole._(
    this._sources, {
    BarButtonMotion Function(BarSpot spot)? motion,
    List<Widget> ghosts = const [],
    RenderBox? anchor,
    RenderBox? overlay,
    double tick = 0,
    (double, double) Function()? title,
    bool snapTitle = false,
  }) : _motion = motion,
       _snapTitle = snapTitle,
       _title = title,
       _ghosts = ghosts,
       _anchor = anchor,
       _overlay = overlay,
       _tick = tick;

  /// A bar at rest, outside a route or where pages do not slide.
  static final still = BarRole._({});

  /// How the button at [spot] shows now: asked when it is painted, once
  /// every bar of the frame has said what it has.
  BarButtonMotion motionAt(BarSpot spot) =>
      _motion?.call(spot) ?? BarButtonMotion.still;

  /// The button at [spot] ([child]) as it shows now, where it is at rest
  /// while its page moves.
  Widget button(BarSpot spot, Widget child) => _Unmoved(
    anchor: _anchor,
    overlay: _overlay,
    tick: _tick,
    child: BarButtonPaint(
      motion: () => motionAt(spot),
      source: _sources[spot] ??= BarButtonSource(),
      child: child,
    ),
  );

  /// The bar's title ([child]) as it shows now, as on iOS 18: in the bar,
  /// not moved with its page; the first page's goes 83 pt left and fades
  /// by 40 %, the second page's comes from 150 pt to the right from 35 %
  /// ([BarProgress]). A title both pages have ([RouteFixedBar.title]) stays
  /// as it is, as a shared button does: one of the two shows, unmoved.
  Widget title(Widget child) {
    final (opacity, shift) = _title?.call() ?? (1.0, 0.0);
    return _Unmoved(
      anchor: _anchor,
      overlay: _overlay,
      tick: _tick,
      snap: _snapTitle,
      child: Opacity(
        opacity: opacity,
        child: Transform.translate(offset: Offset(shift, 0), child: child),
      ),
    );
  }

  /// The role of the bar of [route] now, with [buttons] in it.
  factory BarRole._of(
    ModalRoute<dynamic> route,
    NavigatorState navigator,
    Object bar,
    Map<BarSpot, Object> buttons,
    Map<BarSpot, BarButtonSource> sources, {
    required Object? titleLook,
    required RenderBox? anchor,
    required RenderBox? overlay,
  }) {
    final pushed = route is PageRoute && !route.fullscreenDialog;
    final animation = route.animation!;
    final secondary = route.secondaryAnimation!;

    // On top: coming or going itself; under: a page over it comes or goes.
    final top = pushed && animation.value < 1 && secondary.value == 0;
    final driver = top ? animation : secondary;
    // Where the two pages are (0 on the first, 1 on the second), on the
    // curve the page on top moves on.
    double q() => BarProgress.of(
      driver.value,
      reverse: driver.status == AnimationStatus.reverse,
      linear: BackSwipe.linear(navigator),
    );

    // On top, the first bar also draws the buttons of the page under it,
    // over both pages, so no page's edge passes over them.
    final under = top
        ? _BarRegistry.partner(navigator, route, over: false)
        : null;
    final ghosts = <Widget>[
      if (under != null && _BarRegistry.firstBar(navigator, route) == bar)
        for (final (spot, _, source) in _BarRegistry.sourcesOf(
          navigator,
          under,
        ))
          BarGhost(
            source: source,
            motion: () {
              final t = driver.value;
              if (t <= 0 || !navigator.mounted) return BarButtonMotion.hidden;
              // A spot where this page has a button the other has too
              // (of any of its bars): this page's own shows, and nothing
              // else of the other's there.
              final mine = _BarRegistry.buttonsOf(navigator, route)[spot];
              final theirs = _BarRegistry.buttonsOf(navigator, under)[spot];
              if (mine != null &&
                  theirs != null &&
                  mine.intersection(theirs).isNotEmpty) {
                return BarButtonMotion.hidden;
              }
              return BarButtonMotion.of(top: false, shared: false, q: q());
            },
          ),
    ];
    return BarRole._(
      sources,
      anchor: anchor,
      overlay: overlay,
      snapTitle: titleLook != null,
      tick: animation.value + 2 * secondary.value,
      ghosts: ghosts,
      title: () {
        final at = q();
        final partner = titleLook == null || !navigator.mounted
            ? null
            : _BarRegistry.partner(navigator, route, over: !top);
        // The other page has the same title: as a shared button, the page
        // on top's once it has moved at all, the other's before.
        if (partner != null &&
            _BarRegistry.titlesOf(navigator, partner).contains(titleLook)) {
          return (top == at > 0 ? 1.0 : 0.0, 0.0);
        }
        return top
            ? (
                BarProgress.arrivingTitleOpacity(at),
                BarProgress.arrivingTitleShift(at),
              )
            : (
                BarProgress.leavingTitleOpacity(at),
                BarProgress.leavingTitleShift(at),
              );
      },
      motion: (spot) {
        final look = buttons[spot];
        if (look == null || !navigator.mounted) return BarButtonMotion.still;
        final partner = _BarRegistry.partner(navigator, route, over: !top);
        // Under a page with a bar that has moved: that page draws this
        // one's buttons (or its own in their place).
        if (!top && partner != null && driver.value > 0) {
          return BarButtonMotion.hidden;
        }
        final theirs = partner == null
            ? null
            : _BarRegistry.buttonsOf(navigator, partner)[spot];
        return BarButtonMotion.of(
          top: top,
          shared: theirs?.contains(look) ?? false,
          q: q(),
        );
      },
    );
  }
}

/// Where a bar button is drawn: set by its [RenderBarButton], so the page
/// over its page can draw it there ([BarGhost]).
class BarButtonSource {
  RenderBarButton? _render;
}

/// A bar button drawn as [motion] says when it is painted: faded and
/// scaled about its centre, and not there for a finger or a screen reader
/// once (nearly) gone. Asked at paint time, so two pages that change in
/// one frame decide with what both have in that frame. Its content is a
/// layer of its own, which the page over it can draw instead ([BarGhost]).
class BarButtonPaint extends StatelessWidget {
  final BarButtonMotion Function() motion;
  final BarButtonSource? source;
  final Widget child;

  const BarButtonPaint({
    super.key,
    required this.motion,
    this.source,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => _BarButtonPaint(
    motion: motion,
    source: source,
    child: RepaintBoundary(child: child),
  );
}

class _BarButtonPaint extends SingleChildRenderObjectWidget {
  final BarButtonMotion Function() motion;
  final BarButtonSource? source;

  const _BarButtonPaint({
    required this.motion,
    required this.source,
    super.child,
  });

  @override
  RenderBarButton createRenderObject(BuildContext context) =>
      RenderBarButton(motion)..source = source;

  @override
  void updateRenderObject(BuildContext context, RenderBarButton renderObject) =>
      renderObject
        ..motionOf = motion
        ..source = source;
}

class RenderBarButton extends RenderProxyBox {
  RenderBarButton(this._motionOf);

  /// Whether it is on the screen: not under an [Offstage] (a tab that is
  /// not shown, a page under another) or a stack's child that is not
  /// shown.
  bool get onScreen {
    RenderObject child = this;
    for (var p = parent; p != null; p = p.parent) {
      if (p is RenderOffstage && p.offstage) return false;
      if (p is RenderIndexedStack) {
        final index = p.index;
        if (index == null) return false;
        RenderBox? shown = p.firstChild;
        for (var i = 0; i < index && shown != null; i++) {
          shown = p.childAfter(shown);
        }
        if (shown != child) return false;
      }
      child = p;
    }
    return true;
  }

  BarButtonMotion Function() _motionOf;
  set motionOf(BarButtonMotion Function() value) {
    _motionOf = value;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  BarButtonSource? _source;
  set source(BarButtonSource? value) {
    if (_source?._render == this) _source!._render = null;
    _source = value?.._render = this;
  }

  @override
  void dispose() {
    source = null;
    super.dispose();
  }

  /// How it shows now, drawn here.
  BarButtonMotion get motion => _motionOf();

  /// How the page over this one last drew it ([BarGhost]); null while it
  /// is drawn here.
  BarButtonMotion? ghost;

  /// How it shows now, here or drawn by the page over it.
  BarButtonMotion get shown =>
      motion.opacity > 0 || ghost == null ? motion : ghost!;

  @override
  bool get alwaysNeedsCompositing => child != null;

  static Matrix4 _scale(Size size, double scale) {
    final c = size.center(Offset.zero);
    return Matrix4.identity()
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-c.dx, -c.dy, 0, 1);
  }

  /// Paints [child] (a repaint boundary) at [offset] as [m] says, with
  /// [layer] as the opacity layer to keep; returns the layer to keep.
  static ContainerLayer? _paintAs(
    PaintingContext context,
    Offset offset,
    RenderBox child,
    BarButtonMotion m,
    ContainerLayer? layer,
  ) {
    if (m.opacity <= 0) return null;
    void draw(PaintingContext context, Offset offset) {
      if (m.scale == 1) return context.paintChild(child, offset);
      context.pushTransform(
        true,
        offset,
        _scale(child.size, m.scale),
        (context, offset) => context.paintChild(child, offset),
      );
    }

    final alpha = (m.opacity * 255).round();
    if (alpha >= 255) {
      draw(context, offset);
      return null;
    }
    return context.pushOpacity(
      offset,
      alpha,
      draw,
      oldLayer: layer is OpacityLayer ? layer : null,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final m = motion;
    if (m.opacity > 0) ghost = null;
    layer = _paintAs(context, offset, child, m, layer);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final scale = motion.scale;
    if (scale != 1) transform.multiply(_scale(size, scale));
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      !motion.gone && super.hitTest(result, position: position);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (!motion.gone) super.visitChildrenForSemantics(visitor);
  }
}

/// A button of the page under this one ([source]), drawn by this page
/// where it is on the screen, as [motion] says, over both pages: while the
/// pages change, no page's edge passes over it. The page under it does not
/// draw it meanwhile. Takes no room and no touches.
class BarGhost extends LeafRenderObjectWidget {
  final BarButtonSource source;
  final BarButtonMotion Function() motion;

  const BarGhost({super.key, required this.source, required this.motion});

  @override
  RenderBarGhost createRenderObject(BuildContext context) =>
      RenderBarGhost(source, motion);

  @override
  void updateRenderObject(BuildContext context, RenderBarGhost renderObject) =>
      renderObject
        ..source = source
        ..motion = motion
        ..markNeedsPaint();
}

class RenderBarGhost extends RenderBox {
  RenderBarGhost(this.source, this.motion);

  BarButtonSource source;
  BarButtonMotion Function() motion;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void performLayout() => size = constraints.smallest;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    final button = source._render;
    final child = button?.child;
    if (button == null ||
        child == null ||
        !button.attached ||
        // Not on the screen (a tab that is not shown).
        !button.onScreen ||
        !child.hasSize ||
        !attached) {
      return;
    }
    final m = motion();
    if (m.opacity <= 0) return;
    button.ghost = m;
    // From here to where the button is on the screen.
    final here = getTransformTo(null);
    if (here.invert() == 0) return;
    final at = MatrixUtils.transformPoint(
      here,
      button.localToGlobal(Offset.zero),
    );
    layer = RenderBarButton._paintAs(
      context,
      offset + at,
      child,
      m,
      layer is ContainerLayer ? layer as ContainerLayer : null,
    );
  }
}

/// A page's bar while its page is pushed or popped, or covered by the next
/// page's push, as on iOS 18: its buttons ([BarRole.button]) and its title
/// ([BarRole.title]) are drawn where they would be without the page's
/// transition (the slide on iOS, the predictive back on Android); the rest
/// of the bar (its band) moves with the page. [builder] gets the bar's
/// [BarRole] for its buttons and title.
///
/// [buttons] says what the bar has at each spot (a look, compared with
/// `==`: see `barButtonLook`), so that a button both pages have stays as it
/// is, and the others fade in or out where they are ([BarButtonMotion]).
/// The page on top draws the other page's buttons too, over both pages.
/// Likewise [title] says what its title is: a title both pages have stays
/// as it is, as a shared button does, instead of handing over.
///
/// Not on a tablet (pages there are sheets), with Reduce motion (pages
/// cross-fade: a button on both looks the same throughout), or while the
/// page rises as a flow of its own.
class RouteFixedBar extends StatefulWidget {
  final Map<BarSpot, Object> buttons;

  /// What the bar's title is (compared with `==`), or null for one that is
  /// never the same as another page's.
  final Object? title;
  final Widget Function(BuildContext context, BarRole role) builder;

  const RouteFixedBar({
    super.key,
    this.buttons = const {},
    this.title,
    required this.builder,
  });

  @override
  State<RouteFixedBar> createState() => _RouteFixedBarState();
}

class _RouteFixedBarState extends State<RouteFixedBar> {
  /// The routes this bar is the bar of, with their navigators: its own,
  /// and, while that is the page shown in its navigator, the route that
  /// navigator is in, and so on out (a flow with a navigator of its own,
  /// over which a page is pushed on the app's navigator).
  var _levels = <(ModalRoute<dynamic>, NavigatorState)>[];

  /// Where each of this bar's buttons is drawn.
  final _sources = <BarSpot, BarButtonSource>{};

  static List<(ModalRoute<dynamic>, NavigatorState)> _levelsOf(
    BuildContext context,
  ) {
    final out = <(ModalRoute<dynamic>, NavigatorState)>[];
    var route = ModalRoute.of(context);
    while (route != null) {
      final navigator = route.navigator;
      if (navigator == null) break;
      out.add((route, navigator));
      // A page over it in its own navigator: it is not the one shown there.
      if (!route.isCurrent) break;
      final outer = ModalRoute.of(navigator.context);
      if (outer == null || outer == route) break;
      route = outer;
    }
    return out;
  }

  void _register(List<(ModalRoute<dynamic>, NavigatorState)> levels) {
    for (final (route, navigator) in _levels) {
      if (!levels.contains((route, navigator))) {
        _BarRegistry.remove(navigator, route, this);
      }
    }
    _levels = levels;
    for (final (route, navigator) in levels) {
      _BarRegistry.put(
        navigator,
        route,
        this,
        _BarEntry(widget.buttons, _sources, widget.title),
      );
    }
  }

  @override
  void dispose() {
    for (final (route, navigator) in _levels) {
      _BarRegistry.remove(navigator, route, this);
    }
    super.dispose();
  }

  /// [bar] with [ghosts] drawn over it; always the same widgets around the
  /// bar, so it keeps its state as pages start and stop changing.
  Widget _withGhosts(Widget bar, List<Widget> ghosts) => Stack(
    fit: StackFit.passthrough,
    clipBehavior: Clip.none,
    children: [
      bar,
      for (final ghost in ghosts) Positioned(left: 0, top: 0, child: ghost),
    ],
  );

  /// Whether [route] moves now: its own push or pop, or a page over it
  /// coming or going. A route further out ([inner] false) counts its own
  /// push or pop only when it slides in as a page (a flow with a navigator
  /// of its own pushed as a page, as change PIN); its own coming as a flow
  /// rising or a sheet moves the bar with it.
  static bool _moving(ModalRoute<dynamic> route, {required bool inner}) {
    final pushed =
        route is PageRoute &&
        !route.fullscreenDialog &&
        (inner || route is MaterialRouteTransitionMixin);
    return (pushed && route.animation!.value < 1) ||
        route.secondaryAnimation!.value > 0;
  }

  @override
  Widget build(BuildContext context) {
    final levels = _levelsOf(
      context,
    ).where((l) => l.$1.animation != null && l.$1.secondaryAnimation != null);
    _register(levels.toList());
    final still = BarRole._(_sources, snapTitle: widget.title != null);
    if (_levels.isEmpty ||
        isExpandedLayout(context) ||
        MediaQuery.disableAnimationsOf(context)) {
      return _withGhosts(widget.builder(context, still), const []);
    }
    return AnimatedBuilder(
      animation: Listenable.merge([
        for (final (route, navigator) in _levels) ...[
          route.animation,
          route.secondaryAnimation,
          BackSwipe.linearListenable(navigator),
        ],
      ]),
      builder: (context, _) {
        // The innermost of its routes that moves now.
        final level = _levels.indexed
            .where((l) => _moving(l.$2.$1, inner: l.$1 == 0))
            .map((l) => l.$2)
            .firstOrNull;
        if (level == null) {
          return _withGhosts(widget.builder(context, still), const []);
        }
        final (route, navigator) = level;
        final anchor = route.subtreeContext?.findRenderObject();
        final overlay = navigator.overlay?.context.findRenderObject();
        final role = BarRole._of(
          route,
          navigator,
          this,
          widget.buttons,
          _sources,
          titleLook: widget.title,
          anchor: anchor is RenderBox ? anchor : null,
          overlay: overlay is RenderBox ? overlay : null,
        );
        return _withGhosts(widget.builder(context, role), role._ghosts);
      },
    );
  }
}

/// Draws its child where it would be if [anchor] (the page) were not moved
/// by its route's transition: at rest the page fills [overlay], the
/// navigator's. Its own layer, so redrawing it on every frame of a push
/// does not redraw the page. With [snap] its child sits on whole pixels of
/// the screen at its place at rest, at rest and while the page moves alike:
/// text a fraction of a pixel off is drawn a little differently, so a title
/// both pages have would not show quite the same in every frame.
class _Unmoved extends SingleChildRenderObjectWidget {
  final RenderBox? anchor;
  final RenderBox? overlay;
  final double tick;
  final bool snap;

  const _Unmoved({
    required this.anchor,
    required this.overlay,
    required this.tick,
    this.snap = false,
    super.child,
  });

  double _pixel(BuildContext context) =>
      snap ? 1 / (View.maybeOf(context)?.devicePixelRatio ?? 1) : 0;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderUnmoved(anchor, overlay, tick, _pixel(context));

  @override
  void updateRenderObject(BuildContext context, _RenderUnmoved render) => render
    ..anchor = anchor
    ..overlay = overlay
    ..tick = tick
    ..pixel = _pixel(context);
}

class _RenderUnmoved extends RenderProxyBox {
  _RenderUnmoved(this._anchor, this._overlay, this._tick, this._pixel);

  /// The size of a pixel of the screen to snap to, or 0 not to.
  double _pixel;
  set pixel(double value) {
    if (value == _pixel) return;
    _pixel = value;
    markNeedsPaint();
  }

  RenderBox? _anchor;
  set anchor(RenderBox? value) {
    if (value == _anchor) return;
    _anchor = value;
    markNeedsPaint();
  }

  RenderBox? _overlay;
  set overlay(RenderBox? value) {
    if (value == _overlay) return;
    _overlay = value;
    markNeedsPaint();
  }

  double _tick;
  set tick(double value) {
    if (value == _tick) return;
    _tick = value;
    markNeedsPaint();
  }

  @override
  bool get isRepaintBoundary => true;

  /// From this box to where it would be with the page at rest, or null.
  Matrix4? _correction() {
    final anchor = _anchor;
    final overlay = _overlay;
    if (anchor == null || !anchor.attached || !attached) return null;
    // At rest the page fills the navigator's overlay from its top left
    // corner (the screen, for the app's navigator).
    final atRest = overlay != null && overlay.attached
        ? (overlay.getTransformTo(null)..multiply(getTransformTo(anchor)))
        : getTransformTo(anchor);
    final now = getTransformTo(null);
    if (now.invert() == 0) return null;
    return now..multiply(atRest);
  }

  /// How far the child is moved to sit on whole pixels at its place at
  /// rest ([_Unmoved.snap]).
  Offset _nudge(Matrix4? correction) {
    final pixel = _pixel;
    if (pixel <= 0 || !attached) return Offset.zero;
    final toScreen = getTransformTo(null);
    if (correction != null) toScreen.multiply(correction);
    final at = MatrixUtils.transformPoint(toScreen, Offset.zero);
    double snap(double x) => (x / pixel).roundToDouble() * pixel - x;
    return Offset(snap(at.dx), snap(at.dy));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final correction = _correction();
    final nudge = _nudge(correction);
    if (correction == null) {
      context.paintChild(child, offset + nudge);
      return;
    }
    context.pushTransform(
      needsCompositing,
      offset,
      correction,
      (context, offset) => context.paintChild(child, offset + nudge),
    );
  }

  // Where it is drawn, for positions, hit tests and semantics.
  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final correction = _correction();
    if (correction != null) transform.multiply(correction);
    final nudge = _nudge(correction);
    if (nudge != Offset.zero) {
      transform.translateByDouble(nudge.dx, nudge.dy, 0, 1);
    }
  }

  // Not while the page moves under it.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      _anchor == null && super.hitTest(result, position: position);
}

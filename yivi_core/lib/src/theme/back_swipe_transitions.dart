import "package:cupertino_ui/cupertino_ui.dart"
    show
        CupertinoFullscreenDialogTransition,
        CupertinoPageTransition,
        CupertinoPageTransitionsBuilder;
import "package:flutter/physics.dart";
import "package:flutter/services.dart" show PredictiveBackEvent;
import "package:material_ui/material_ui.dart";

/// The iOS page transition ([CupertinoPageTransition]) with a back swipe
/// that finishes as on iOS.
///
/// Flutter's own swipe jumps when the finger lets go, twice over:
/// - it ends with a 350 ms [Curves.fastEaseInToSlowEaseOut] from where the
///   finger let go, which covers most of the way in the first few frames;
/// - the page under it (moved by [CupertinoPageTransition.delegatedTransition])
///   is on one curve while the swipe runs forward and on another once the
///   pop runs in reverse, so it snaps to a different place at the release.
///
/// Here the page goes on from the finger's position at the finger's speed
/// and slows down to its end on a spring that does not bounce, and the page
/// under it follows that, linearly, until the swipe is done.
///
/// The swipe starts anywhere on the page, as in a sheet's pages
/// (SheetPages), not only at the screen's edge ([BackDragDetector]). On
/// Android too, next to the system's back gesture (predictive back), which
/// moves the page the same way.
class YiviCupertinoPageTransitionsBuilder extends PageTransitionsBuilder {
  const YiviCupertinoPageTransitionsBuilder();

  static const _platform = CupertinoPageTransitionsBuilder();

  @override
  Duration get transitionDuration => _platform.transitionDuration;

  @override
  Duration get reverseTransitionDuration => _platform.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition => _under;

  /// The page under this one: a third of the way off to the left at the
  /// end, as on iOS.
  static Widget? _under(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    bool allowSnapshotting,
    Widget? child,
  ) => _UnderSlide(animation: secondaryAnimation, child: child);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // While a finger drags the page, it follows the finger exactly.
    final linear = BackSwipe.linear(route.navigator);
    if (route.fullscreenDialog) {
      return CupertinoFullscreenDialogTransition(
        primaryRouteAnimation: animation,
        secondaryRouteAnimation: secondaryAnimation,
        linearTransition: linear,
        child: child,
      );
    }
    final swipe = BackDragDetector(route: route, child: child);
    return CupertinoPageTransition(
      primaryRouteAnimation: animation,
      secondaryRouteAnimation: secondaryAnimation,
      linearTransition: linear,
      child: switch (Theme.of(context).platform) {
        TargetPlatform.android => _PredictiveBack(route: route, child: swipe),
        _ => swipe,
      },
    );
  }
}

/// The curves a page moves on when it is pushed, or popped by a button, as
/// on iOS: the page on top on [top], the page under it on [under]; each
/// [reverse] as the page goes. The app's pages, a sheet's pages
/// (SheetPages) and the bar's handover ([BarProgress]) move on them.
abstract final class PushCurves {
  static Curve top({required bool reverse}) => reverse
      ? Curves.fastEaseInToSlowEaseOut.flipped
      : Curves.fastEaseInToSlowEaseOut;

  static Curve under({required bool reverse}) =>
      reverse ? Curves.easeInToLinear : Curves.linearToEaseOut;
}

/// Android's back gesture on the page on top: the page follows it as it
/// goes, and finishes on the swipe's spring when it is let go (or goes back
/// when it is called off). Not on a page that cannot be swiped away (the
/// first one, or one that asks first): Android then handles the back as
/// usual.
class _PredictiveBack extends StatefulWidget {
  final PageRoute<dynamic> route;
  final Widget child;

  const _PredictiveBack({required this.route, required this.child});

  @override
  State<_PredictiveBack> createState() => _PredictiveBackState();
}

class _PredictiveBackState extends State<_PredictiveBack>
    with WidgetsBindingObserver {
  BackSwipe? _swipe;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _swipe?.abandon();
    super.dispose();
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    final route = widget.route;
    if (!route.isCurrent || !route.popGestureEnabled) return false;
    _swipe = BackSwipe.start(route);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) =>
      _swipe?.moveTo(1 - backEvent.progress);

  @override
  void handleCommitBackGesture() {
    _swipe?.finish(close: true);
    _swipe = null;
  }

  @override
  void handleCancelBackGesture() {
    _swipe?.finish(close: false);
    _swipe = null;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The page under a pushed page, slid a third of the way to the left as
/// [animation] goes to 1: on iOS's curves for a push or a pop by a button,
/// linearly while a back swipe moves the page above (its finger, then its
/// spring), so it never changes curve halfway.
class _UnderSlide extends StatelessWidget {
  final Animation<double> animation;
  final Widget? child;

  const _UnderSlide({required this.animation, required this.child});

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return AnimatedBuilder(
      animation: Listenable.merge([
        animation,
        BackSwipe.linearListenable(navigator),
      ]),
      child: child,
      builder: (context, child) {
        final v = animation.value;
        final t = BackSwipe.linear(navigator)
            ? v
            : PushCurves.under(
                reverse: animation.status == AnimationStatus.reverse,
              ).transform(v);
        return FractionalTranslation(
          translation: Offset((rtl ? 1 : -1) / 3 * t, 0),
          transformHitTests: false,
          child: child,
        );
      },
    );
  }
}

/// The back swipe from anywhere on [route]'s page: a drag towards the
/// trailing side moves the page with the finger, and it closes when let go
/// past half way or flung. It wraps the page, so what is on the page takes
/// a horizontal drag first: a list that scrolls sideways, a swipe on a row,
/// a slider, selecting text. A drag the other way only holds the page in
/// place. [enabled] says whether the page can be swiped away now; by
/// default when the route allows a back gesture.
class BackDragDetector extends StatefulWidget {
  final PageRoute<dynamic> route;
  final bool Function()? enabled;
  final Widget child;

  const BackDragDetector({
    super.key,
    required this.route,
    this.enabled,
    required this.child,
  });

  @override
  State<BackDragDetector> createState() => _BackDragDetectorState();
}

class _BackDragDetectorState extends State<BackDragDetector> {
  BackSwipe? _swipe;

  bool get _enabled => widget.enabled?.call() ?? widget.route.popGestureEnabled;

  double _logical(double value) => switch (Directionality.of(context)) {
    TextDirection.rtl => -value,
    TextDirection.ltr => value,
  };

  void _onStart(DragStartDetails details) {
    if (!_enabled) return;
    _swipe = BackSwipe.start(widget.route);
  }

  void _onUpdate(DragUpdateDetails details) =>
      _swipe?.drag(_logical(details.primaryDelta! / context.size!.width));

  void _onEnd(DragEndDetails details) {
    _swipe?.end(
      _logical(details.velocity.pixelsPerSecond.dx / context.size!.width),
    );
    _swipe = null;
  }

  void _onCancel() {
    _swipe?.end(0);
    _swipe = null;
  }

  @override
  void dispose() {
    _swipe?.abandon();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.route.isFirst
      // Nothing under it to go back to: no drag to claim.
      ? widget.child
      : GestureDetector(
          // Also on the page's empty parts.
          behavior: HitTestBehavior.translucent,
          // Not a thing to land on for a screen reader, which goes back with
          // the back button.
          excludeFromSemantics: true,
          onHorizontalDragStart: _onStart,
          onHorizontalDragUpdate: _onUpdate,
          onHorizontalDragEnd: _onEnd,
          onHorizontalDragCancel: _onCancel,
          child: widget.child,
        );
}

/// One back swipe: moves the route's animation with the finger, and when
/// the finger lets go, finishes it (closing the page) or takes it back.
/// Also for the pages of a sheet, which are routes too.
class BackSwipe {
  final PageRoute<dynamic> route;
  final NavigatorState navigator;
  final AnimationController controller;

  BackSwipe._(this.route, this.navigator, this.controller) {
    navigator.didStartUserGesture();
  }

  factory BackSwipe.start(PageRoute<dynamic> route) => BackSwipe._(
    route,
    route.navigator!,
    // The route's own controller: what the platform's swipe drives too.
    // ignore: invalid_use_of_protected_member
    route.controller!,
  );

  /// Swipes of a navigator that are let go but whose page still lands.
  static final _landings = Expando<ValueNotifier<int>>();

  static ValueNotifier<int> _landingsOf(NavigatorState navigator) =>
      _landings[navigator] ??= ValueNotifier(0);

  /// Whether [navigator]'s pages move linearly now: a finger holds one, or
  /// one lands after it was let go ([release]). The pages already take
  /// touches while it lands ([NavigatorState.userGestureInProgress] is then
  /// false), but move linearly with it until it is done.
  static bool linear(NavigatorState? navigator) =>
      navigator != null &&
      (navigator.userGestureInProgress || _landingsOf(navigator).value > 0);

  /// Notifies when [linear] may have changed.
  static Listenable linearListenable(NavigatorState navigator) =>
      Listenable.merge([
        navigator.userGestureInProgressNotifier,
        _landingsOf(navigator),
      ]);

  /// The page that swiped is gone in the middle of the swipe: the navigator
  /// still thinks a finger holds it, so tell it the gesture ended.
  void abandon() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (navigator.mounted) navigator.didStopUserGesture();
  });

  /// A finger's drag of [delta] (a fraction of the page's width, towards
  /// closing): the page follows it, but a drag back past where it started
  /// leaves the page fully open.
  void drag(double delta) {
    controller.value -= delta;
    if (controller.value > 1) controller.value = 1;
  }

  /// The page at [value] (1 is open), as Android's back gesture says.
  void moveTo(double value) {
    if (route.isCurrent) controller.value = value;
  }

  /// A fling of at least a screen width a second decides; slower, whether
  /// the page is more than half gone.
  static const double _flingVelocity = 1;

  /// For a page or card that follows the finger without this: whether it
  /// goes back, let go at [velocity] (points a second, positive towards
  /// closing). Flung it does; slower only when dragged [farEnough].
  static bool goesBack(double velocity, {required bool farEnough}) =>
      velocity > 500 || (velocity >= -100 && farEnough);

  /// The spring the page finishes on: about as quick as iOS, and damped
  /// enough that it never runs past its end.
  static final _spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 220,
    ratio: 1,
  );

  /// The finger let go at [velocity] (screen widths a second, positive
  /// towards closing).
  void end(double velocity) {
    final bool close;
    if (velocity.abs() >= _flingVelocity) {
      close = velocity > 0;
    } else {
      close = controller.value < 0.5;
    }
    finish(close: close, velocity: velocity);
  }

  /// Closes the page, or takes it back to open, from where it is.
  void finish({required bool close, double velocity = 0}) {
    if (!route.isCurrent) {
      // Popped already (or something was pushed over it) during the swipe.
      close = !route.isActive;
    }
    // The page goes on as fast as the finger moved it, in the controller's
    // terms (1 is open).
    final simulation = _Landing(
      SpringSimulation(_spring, controller.value, close ? 0 : 1, -velocity)
        ..tolerance = const Tolerance(distance: 0.001, velocity: 0.01),
      close ? 0 : 1,
    );
    if (close) {
      if (route.isCurrent) navigator.pop();
      // The pop may have finished at once (already at its end).
      if (controller.isAnimating) controller.animateBackWith(simulation);
    } else {
      controller.animateWith(simulation);
    }
    release(navigator, controller);
  }

  /// The finger let go of a page of [navigator], and [controller] takes it
  /// on to its end (or back). The pages take touches again at once, while
  /// the page still moves: a drag right after a swipe back scrolls the page
  /// under it, instead of missing it (in a sheet: pulling the sheet down).
  /// The transitions stay linear until the page is done ([linear]): they
  /// follow the spring, not their own curve as well.
  static void release(
    NavigatorState navigator,
    AnimationController controller,
  ) {
    if (!controller.isAnimating) {
      navigator.didStopUserGesture();
      return;
    }
    // Before the gesture ends, so the pages stay linear throughout.
    final landings = _landingsOf(navigator)..value += 1;
    navigator.didStopUserGesture();
    late final AnimationStatusListener done;
    done = (status) {
      if (status.isAnimating) return;
      controller.removeStatusListener(done);
      landings.value -= 1;
    };
    controller.addStatusListener(done);
  }
}

/// [spring], but exactly at [end] once it is done (a spring only comes
/// within its tolerance): the page lands on its place, not a hair off.
class _Landing extends Simulation {
  final Simulation spring;
  final double end;

  _Landing(this.spring, this.end) : super(tolerance: spring.tolerance);

  @override
  double x(double time) => spring.isDone(time) ? end : spring.x(time);

  @override
  double dx(double time) => spring.isDone(time) ? 0 : spring.dx(time);

  @override
  bool isDone(double time) => spring.isDone(time);
}

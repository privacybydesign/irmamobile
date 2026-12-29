import "dart:math" as math;

import "package:flutter/foundation.dart";
import "package:flutter/rendering.dart";
import "package:flutter/scheduler.dart";
import "package:material_ui/material_ui.dart";

import "../../theme/back_swipe_transitions.dart";
import "../../theme/yivi_corners.dart";
import "../../theme/yivi_motion.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/adaptive_layout.dart";
import "../../util/after_frame.dart";
import "../../util/i18n.dart";
import "../../util/laid_out_box.dart";
import "../bars/app_bar.dart";
import "../bars/compact_bar.dart";
import "../bars/route_fixed_bar.dart";
import "../bars/scroll_edge.dart";
import "../buttons/close_button.dart";
import "../buttons/pill_buttons.dart";
import "../feedback/spinner.dart";
import "../surfaces/surface.dart";
import "form_sheet_frame.dart";
import "pull_to_dismiss_physics.dart";
import "sheet_actions.dart";
import "sheet_layout.dart";
import "sheet_metrics.dart";

export "sheet_metrics.dart";

part "sheet_header.dart";
part "sheet_page.dart";
part "sheet_pages.dart";

/// Under [child] (pages in a navigator of their own, with a bar or buttons
/// over it), a sheet opens over everything: on the app's root navigator
/// instead of the nearest one.
class SheetsOverEverything extends InheritedWidget {
  const SheetsOverEverything({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SheetsOverEverything>() != null;

  @override
  bool updateShouldNotify(SheetsOverEverything oldWidget) => false;
}

/// Shows [builder]'s content in the app's one sheet: a full-width sheet
/// attached to the bottom of the screen, as tall as a native iOS sheet (its
/// top at the top of the safe area, where the Data tab's search field
/// starts), that closes on a tap outside it or a drag down. It is a page
/// route, so a [Hero] can fly into it. On tablets ([useFormSheet]) it
/// floats in the middle, 572 wide, with more air ([SheetMetrics.tablet]).
///
/// A [standalone] sheet is one thing on its own (a filter, a country, an
/// explanation) rather than the steps of a flow (adding a card, a document,
/// an e-mail address, the scanner): on a phone held sideways it is 650 wide
/// in the middle, the screen beside it, where a flow's sheet spans the safe
/// area; on a tablet it is as tall as its content ([SheetPage.fit]), where
/// a flow's sheet keeps one height on every step. Held upright on a phone
/// the two are the same.
///
/// With [compactOnTablet] (the QR scanner) a tablet's sheet keeps the
/// smaller form sheet of before (540 by at most 720) and the phone's room
/// inside ([SheetMetrics.phone]); its cross is at the top right as on any
/// tablet sheet without a way back or on.
///
/// To ask before it closes (for example while something is under way in it),
/// wrap the content in a [SheetConfirmDismiss].
///
/// The sheet adds no padding of its own: the content starts with a
/// [SheetHeader] (or is a [SheetPage]) and pads its body 16 from
/// the sides. Its bottom padding, clear of the home indicator, is in
/// `MediaQuery.paddingOf(context).bottom`, so a list can scroll under the
/// bottom edge.
Future<T?> showSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  SheetMotion motion = SheetMotion.standard,
  bool standalone = false,
  bool compactOnTablet = false,
}) {
  if (useFormSheet(context)) {
    // A page route, as on the phone, so heroes fly into the sheet (they
    // don't into a dialog's popup route).
    return Navigator.of(context, rootNavigator: true).push(
      _FormSheetRoute<T>(
        builder: builder,
        standalone: standalone,
        compact: compactOnTablet,
        barrierLabel: MaterialLocalizations.of(
          context,
        ).modalBarrierDismissLabel,
      ),
    );
  }
  return Navigator.of(
    context,
    rootNavigator: SheetsOverEverything.of(context),
  ).push(
    _SheetRoute<T>(
      builder: builder,
      motion: motion,
      standalone: standalone,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    ),
  );
}

/// How a phone sheet slides up and down: how long, on which curve, and how
/// long it waits before it goes down (a card that lands while the sheet
/// goes).
class SheetMotion {
  final Duration open;
  final Duration close;
  final Curve openCurve;
  final Curve closeCurve;
  final Duration closeDelay;

  const SheetMotion({
    required this.open,
    required this.close,
    this.openCurve = Curves.easeOutCubic,
    this.closeCurve = Curves.easeInCubic,
    this.closeDelay = Duration.zero,
  });

  /// Every other sheet.
  static const standard = SheetMotion(
    open: YiviMotion.page,
    close: Duration(milliseconds: 320),
  );

  /// A sheet over the share screen (the message, choosing what to add): it
  /// goes down a beat after it is told to.
  static const share = SheetMotion(
    open: Duration(milliseconds: 380),
    close: Duration(milliseconds: 320),
    openCurve: YiviMotion.ease,
    closeCurve: YiviMotion.leave,
    closeDelay: Duration(milliseconds: 120),
  );

  /// The sheet a card is added in.
  static const issue = SheetMotion(
    open: YiviMotion.page,
    close: Duration(milliseconds: 360),
    openCurve: YiviMotion.ease,
    closeCurve: YiviMotion.leave,
  );

  SheetMotion copyWith({Duration? closeDelay}) => SheetMotion(
    open: open,
    close: close,
    openCurve: openCurve,
    closeCurve: closeCurve,
    closeDelay: closeDelay ?? this.closeDelay,
  );
}

/// Makes the sheet at [context] wait [delay] before it goes down, the next
/// time it closes: a card is picked up first and lands while it goes.
void _delayClose(BuildContext context, Duration delay) {
  final route = _sheetRouteOf(context);
  if (route is _SheetRoute) {
    route.motion = route.motion.copyWith(closeDelay: delay);
  }
}

/// The dim over the page under a sheet: the phone's sheet and every form
/// sheet on a tablet.
const sheetDim = Color(0x470C1824);

/// The scroll physics for a list in a sheet (see [_SheetScope]).
ScrollPhysics? _sheetScrollPhysics(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<_SheetScope>()?.physics;

/// Hands a sheet's content the physics for its list: as on the credential's
/// page and in native iOS sheets, a drag that starts at the top of the list
/// pulls the sheet down with it, and far enough or fast enough closes it; a
/// drag that starts further down only scrolls.
class _SheetScope extends InheritedWidget {
  final ScrollPhysics physics;

  const _SheetScope({required this.physics, required super.child});

  @override
  bool updateShouldNotify(_SheetScope oldWidget) =>
      physics != oldWidget.physics;
}

/// The sheet on a tablet: a form sheet in the middle of the window, over a
/// dim barrier, closing on a tap outside it. A [PageRoute], so heroes fly
/// into it as into the phone's sheet ([_SheetRoute]).
class _FormSheetRoute<T> extends PageRoute<T> {
  final WidgetBuilder builder;

  /// See [showSheet].
  final bool standalone;

  /// See [showSheet]'s compactOnTablet.
  final bool compact;

  _FormSheetRoute({
    required this.builder,
    required this.standalone,
    required this.compact,
    required this.barrierLabel,
  });

  @override
  final String? barrierLabel;

  @override
  bool get opaque => false;

  @override
  bool get barrierDismissible => true;

  @override
  Color get barrierColor => sheetDim;

  // The page under it stays where it is: no page change for its bar.
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) => false;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => FormSheetFrame.duration;

  @override
  Duration get reverseTransitionDuration => FormSheetFrame.reverseDuration;

  /// Made once: a new one each frame would add a listener every time.
  late final CurvedAnimation _curved = FormSheetFrame.curve(animation!);

  @override
  void dispose() {
    _curved.dispose();
    super.dispose();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _formSheet(context, builder, standalone: standalone, compact: compact);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FormSheetFrame.transition(_curved, child);
}

/// The sheet of [_FormSheetRoute], placed in the window: 572 wide, and as
/// tall as a flow's sheet may be, or a [standalone] one at most (a page that
/// fits its content is lower, centred where the full sheet would be). What
/// the keyboard still covers the content ends above (as in the phone's
/// sheet), so its buttons stay in sight.
Widget _formSheet(
  BuildContext context,
  WidgetBuilder builder, {
  required bool standalone,
  required bool compact,
}) => FormSheetFrame(
  followKeyboard: true,
  width: compact ? FormSheetFrame.formWidth : FormSheetFrame.sheetWidth,
  height: compact
      ? FormSheetFrame.formHeight
      : standalone
      ? FormSheetFrame.standaloneHeight
      : FormSheetFrame.sheetHeight,
  builder: (context, place) => MediaQuery.removeViewInsets(
    context: context,
    removeBottom: true,
    child: Material(
      type: MaterialType.transparency,
      child: _FormSheetDrag(
        child: _SheetSurface(
          attached: false,
          height: place.size.height,
          keyboard: place.covered,
          metrics: compact ? SheetMetrics.phone : SheetMetrics.tablet,
          standalone: standalone,
          child: builder(context),
        ),
      ),
    ),
  ),
);

/// A drag down on a form sheet's header moves it down with the finger; far
/// enough or fast enough it closes (through [Navigator.maybePop], so a
/// [SheetConfirmDismiss] asks first), else it springs back. As a
/// native iPad form sheet.
class _FormSheetDrag extends StatefulWidget {
  final Widget child;

  const _FormSheetDrag({required this.child});

  @override
  State<_FormSheetDrag> createState() => _FormSheetDragState();
}

class _FormSheetDragState extends State<_FormSheetDrag>
    with SingleTickerProviderStateMixin {
  late final _offset = AnimationController.unbounded(vsync: this);

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  void _back() => _offset.animateTo(
    0,
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) => GestureDetector(
    // Kept out of the semantics tree, as the phone sheet's drag.
    excludeFromSemantics: true,
    behavior: HitTestBehavior.opaque,
    onVerticalDragUpdate: (d) =>
        _offset.value = math.max(0, _offset.value + (d.primaryDelta ?? 0)),
    onVerticalDragEnd: (d) {
      final close = PullToDismissPhysics.shouldDismiss(
        _offset.value,
        d.velocity.pixelsPerSecond.dy,
      );
      _back();
      if (close) _closeSheet(context);
    },
    onVerticalDragCancel: _back,
    child: AnimatedBuilder(
      animation: _offset,
      builder: (context, child) =>
          Transform.translate(offset: Offset(0, _offset.value), child: child),
      child: widget.child,
    ),
  );
}

/// Closes the sheet [context] is in: at once, or, while something in it does
/// not let it go ([SheetConfirmDismiss]), by asking that first. A
/// close, not a step back: a [NavigatorPopHandler] in the sheet (a flow
/// with screens of its own, that steps back on the system back) sees
/// [_sheetClosing] and leaves its screens as they are.
void _closeSheet(BuildContext context) {
  final route = _sheetRouteOf(context);
  if (route is _SheetRoute) {
    route._close();
  } else {
    (route?.navigator ?? Navigator.of(context)).maybePop();
  }
}

/// The route of the sheet [context] is in: also from a page of its
/// [SheetPages], which is a route of the pages' own navigator.
ModalRoute<dynamic>? _sheetRouteOf(BuildContext context) {
  final route = ModalRoute.of(context);
  if (route is! _SheetPageRoute) return route;
  final outer = route.navigator?.context;
  return outer == null ? null : ModalRoute.of(outer);
}

/// Whether the pop that a [PopScope] or [NavigatorPopHandler] at [context]
/// is told about is the sheet being closed, rather than the system back.
bool _sheetClosing(BuildContext context) {
  final route = _sheetRouteOf(context);
  return route is _SheetRoute && route._closeAsked;
}

/// A hand on the sheet at [context]: whether a drag or pull of it is under
/// way ([dragging], until the sheet has settled after it), and how far up
/// the sheet is meanwhile ([shown]: 1 all the way up, 0 gone). Null outside
/// a sheet.
SheetHand? _sheetHand(BuildContext context) {
  final route = _sheetRouteOf(context);
  if (route is! _SheetRoute) return null;
  return (dragging: route._hand, shown: route.animation!);
}

/// The route of a sheet: it slides up from the bottom over a dim barrier,
/// closes on a tap outside it, a drag down or a pull of its list, and is a
/// [PageRoute], so heroes fly into it (a modal bottom sheet is not).
class _SheetRoute<T> extends PageRoute<T> {
  final WidgetBuilder builder;

  /// How it slides; its close delay can change while it is open
  /// ([_delayClose]).
  SheetMotion motion;

  /// See [showSheet].
  final bool standalone;

  _SheetRoute({
    required this.builder,
    required this.barrierLabel,
    this.motion = SheetMotion.standard,
    this.standalone = false,
  }) {
    _pull.addListener(_followPull);
  }

  // How far the list is pulled down at its top.
  final _pull = ValueNotifier<double>(0);
  bool _dragStartedAtTop = false;
  bool _pulling = false;
  double _sheetHeight = 1;

  late final _physics = PullToDismissPhysics(
    pull: _pull,
    canPull: () =>
        _dragStartedAtTop &&
        !_held &&
        animation?.status != AnimationStatus.reverse,
    onRelease: _onPullReleased,
  );

  /// While something important happens in the sheet (a [PopScope] in it does
  /// not let it close, see [SheetConfirmDismiss]), a pull of its list
  /// does not move the sheet: the list just scrolls. A drag on its header
  /// still moves it, and letting go to close asks first, as a tap outside
  /// and the system back do (the issuance pages have no close button: the
  /// header is how they are left).
  bool get _held => popDisposition == RoutePopDisposition.doNotPop;

  /// The pop scopes in the sheet are being told about a close (see
  /// [_sheetClosing]).
  bool _closeAsked = false;

  /// Closes the sheet, or asks the scope that holds it first.
  void _close() {
    if (popDisposition == RoutePopDisposition.doNotPop) {
      _askToClose();
    } else {
      navigator?.pop();
    }
  }

  void _askToClose() {
    _closeAsked = true;
    try {
      onPopInvokedWithResult(false, null);
    } finally {
      _closeAsked = false;
    }
  }

  /// A drag on the sheet's header is moving it.
  bool _dragging = false;

  // From the start of a drag or pull until the sheet has settled after it:
  // the sheet then follows the finger one to one, without its curve.
  //
  // Every start must be ended exactly once. While a navigator has a user
  // gesture in progress, all its routes ignore touches and heroes wait for
  // the gesture to end, so a gesture left open freezes the app (and leaves
  // the card that flies back without its "Change" pill).
  bool _gesture = false;
  NavigatorState? _gestureNavigator;

  /// [_gesture], for the sheet's content ([_sheetHand]).
  final _hand = ValueNotifier(false);

  void _startGesture() {
    if (_gesture) return;
    _gesture = true;
    _hand.value = true;
    _gestureNavigator = navigator;
    _gestureNavigator!.didStartUserGesture();
  }

  void _stopGesture() {
    if (!_gesture) return;
    _gesture = false;
    _hand.value = false;
    _gestureNavigator?.didStopUserGesture();
    _gestureNavigator = null;
  }

  /// Closes the sheet, or springs it back open, and ends the gesture once it
  /// has settled, so the curve does not take over half way.
  ///
  /// A close that a [PopScope] in the sheet does not allow (see
  /// [SheetConfirmDismiss]) springs back and is handed to that scope
  /// instead, as a tap outside the sheet or the system back is.
  void _settle({required bool close}) {
    final vetoed = close && popDisposition == RoutePopDisposition.doNotPop;
    var settled = false;
    void done(AnimationStatus status) {
      if (settled || status.isAnimating) return;
      settled = true;
      controller?.removeStatusListener(done);
      _stopGesture();
      // Asks once the sheet is back and the gesture has ended: while a
      // gesture is open the navigator ignores touches, so a dialog could not
      // be tapped.
      if (vetoed) _askToClose();
    }

    controller!.addStatusListener(done);
    if (close && !vetoed) {
      navigator!.pop();
    } else {
      controller!.forward();
    }
    if (!controller!.isAnimating) done(controller!.status);
  }

  void _followPull() {
    if (_pull.value <= 0) {
      // Pulled back up past where it started: the list scrolls again, and
      // the sheet is back in place.
      if (_pulling) {
        _pulling = false;
        controller!.value = 1;
        _stopGesture();
      }
      return;
    }
    if (!_pulling) {
      _pulling = true;
      _startGesture();
    }
    controller!.value = 1 - _pull.value / _sheetHeight;
  }

  void _onPullReleased(double velocity) {
    final pulled = _pull.value;
    // Before the reset, which would otherwise read as a pull taken back.
    _pulling = false;
    _pull.value = 0;
    // A downward flick has a negative scroll velocity.
    _settle(close: PullToDismissPhysics.shouldDismiss(pulled, -velocity));
  }

  bool _onScrollStart(ScrollStartNotification notification) {
    if (notification.dragDetails != null) {
      final m = notification.metrics;
      _dragStartedAtTop = m.pixels <= m.minScrollExtent + 0.5;
    }
    return false;
  }

  @override
  void dispose() {
    // Closed in the middle of a gesture (e.g. by the session ending).
    _stopGesture();
    controller?.removeStatusListener(_onCoverStatus);
    _cover(false);
    _hand.dispose();
    _pull.dispose();
    _backdrop.dispose();
    super.dispose();
  }

  @override
  final String barrierLabel;

  @override
  bool get opaque => false;

  @override
  bool get barrierDismissible => true;

  /// The dim over the page under a sheet.
  static const barrier = sheetDim;

  /// This sheet is fully open: the page under it is covered (SheetCover).
  bool _covering = false;

  /// The sheet is lower than full height ([SheetPage.fit]): the page
  /// above it shows, so it is never covered.
  bool _fitted = false;

  /// The sheet is narrower than the screen (a phone held sideways): the
  /// page beside it shows, so it is never covered.
  bool _narrow = false;

  /// Whether the sheet, open as it is now, hides the page under it.
  bool get _hides =>
      controller?.status == AnimationStatus.completed && !_fitted && !_narrow;

  void _setFitted(bool fitted) {
    if (fitted == _fitted) return;
    _fitted = fitted;
    _cover(_hides);
  }

  /// Turned between upright and sideways while open: covered again or not.
  void _setNarrow(bool narrow) {
    if (narrow == _narrow) return;
    _narrow = narrow;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (isActive) _cover(_hides);
    });
  }

  /// While fully open the sheet hides the route under it: that page, which
  /// shows only as the dimmed strip above the sheet, stays built and laid
  /// out but is not drawn ([ModalRoute.offstage]), and the sheet paints the
  /// strip itself ([_backdrop]). Drawn, the page cost a third of every frame
  /// on a mid-range Android phone. It is back as soon as the sheet moves.
  final _backdrop = ValueNotifier<bool>(false);

  /// The route under this sheet.
  ModalRoute<dynamic>? _below;

  void _cover(bool covering) {
    if (covering == _covering) return;
    _covering = covering;
    SheetCover.covering.value += covering ? 1 : -1;
    _backdrop.value = covering;
    _below?.offstage = covering;
  }

  @override
  void didChangePrevious(Route<dynamic>? previousRoute) {
    super.didChangePrevious(previousRoute);
    if (_covering) _below?.offstage = false;
    _below = previousRoute is ModalRoute ? previousRoute : null;
    if (_covering) _below?.offstage = true;
  }

  void _onCoverStatus(AnimationStatus status) => _cover(_hides);

  @override
  void install() {
    super.install();
    // The controller, not [animation]: on the first frame of the push the
    // hero controller puts this route offstage to measure it, and offstage
    // its [animation] reads as completed. Taken for fully open, that hid the
    // page under the sheet as well, and the screen was black for a frame.
    controller!.addStatusListener(_onCoverStatus);
  }

  @override
  Color get barrierColor => barrier;

  // The page under it stays where it is (under the dim): a sheet coming up
  // is no page change, so the page's bar keeps its title and buttons.
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) => false;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => motion.open;

  @override
  Duration get reverseTransitionDuration => motion.closeDelay + motion.close;

  /// How far up the sheet is at route animation [t]: the wait comes first,
  /// then the slide on its curve.
  double _shown(double t, bool closing) {
    final delay = closing ? motion.closeDelay : Duration.zero;
    final run = closing ? motion.close : motion.open;
    final total = (delay + run).inMicroseconds;
    if (total == 0) return t;
    // Elapsed of the way being gone: from 0 (closed) when opening, from 1
    // (open) when closing.
    final elapsed = (closing ? 1 - t : t) * total;
    final local = ((elapsed - delay.inMicroseconds) / run.inMicroseconds).clamp(
      0.0,
      1.0,
    );
    final eased = (closing ? motion.closeCurve : motion.openCurve).transform(
      local,
    );
    return closing ? 1 - eased : eased;
  }

  /// The sheet's height, as last laid out. A scroll can start during layout
  /// (a lazy list that grows as rows are built), when the size may not be
  /// read; the last known height stands in then.
  double _measure(BuildContext context) {
    final box = context.findRenderObject();
    final layingOut =
        SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks;
    if (!layingOut && box is RenderBox && box.hasSize) {
      _sheetHeight = box.size.height;
    }
    return _sheetHeight;
  }

  /// Follows a drag of [delta] logical pixels on a sheet [height] tall.
  void _drag(double delta, double height) {
    controller!.value -= delta / height;
  }

  /// Ends a drag: closes on a fling down or past half way, else springs back.
  void _release(double velocity) => _settle(
    close:
        velocity > PullToDismissPhysics.dismissVelocity ||
        (velocity >= 0 && controller!.value < 0.5),
  );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final media = MediaQuery.of(context);
    final screen = media.size.height;
    final landscape = usePhoneLandscape(context);
    // As a native iOS sheet: from the top of the safe area to the bottom
    // (measured on iOS 27: the top edge at the top inset, 62 pt on an
    // iPhone 17 Pro). On a phone held sideways there is no top inset: 10
    // below the top.
    final height = (screen - (landscape ? 10 : media.padding.top)).clamp(
      0.0,
      screen,
    );
    // Held sideways a flow's sheet spans the safe area, from the left edge
    // of it to the right one; a stand-alone sheet is 650 wide in the middle
    // of the screen, inside the safe area. The screen shows beside either.
    final screenWidth = media.size.width;
    final safeLeft = media.padding.left;
    final safeWidth = math.max(
      0.0,
      screenWidth - safeLeft - media.padding.right,
    );
    final width = !landscape
        ? null
        : standalone
        ? math.min(650.0, safeWidth)
        : safeWidth;
    final left = width == null
        ? 0.0
        : ((screenWidth - width) / 2)
              .clamp(safeLeft, math.max(safeLeft, safeLeft + safeWidth - width))
              .toDouble();
    _setNarrow(width != null && width < screenWidth);
    // The sheet keeps its place and size when the keyboard comes up: only
    // its content ends above the keyboard (see _SheetSurface).
    return MediaQuery.removeViewInsets(
      context: context,
      removeBottom: true,
      child: Align(
        alignment: width == null
            ? Alignment.bottomCenter
            : Alignment.bottomLeft,
        // At most this high: a sheet that fits its content is lower.
        child: _placed(
          left: left,
          width: width,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: height),
            child: Material(
              type: MaterialType.transparency,
              child: LayoutBuilder(
                builder: (context, _) => GestureDetector(
                  // Dragging the sheet outside its list (its header). Kept out
                  // of the semantics tree: as a scroll action it hid the whole
                  // sheet (title, close button, content) from screen readers.
                  // They close it with the close button or the barrier.
                  excludeFromSemantics: true,
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: (_) {
                    _dragging = true;
                    _startGesture();
                  },
                  onVerticalDragUpdate: (d) {
                    if (_dragging) {
                      _drag(d.primaryDelta ?? 0, _measure(context));
                    }
                  },
                  onVerticalDragEnd: (d) {
                    if (!_dragging) return;
                    _dragging = false;
                    _release(d.velocity.pixelsPerSecond.dy);
                  },
                  // Interrupted by the system: back in place.
                  onVerticalDragCancel: () {
                    if (!_dragging) return;
                    _dragging = false;
                    if (_gesture && !_pulling) _release(0);
                  },
                  child: NotificationListener<ScrollStartNotification>(
                    onNotification: (n) {
                      _measure(context);
                      return _onScrollStart(n);
                    },
                    child: _SheetScope(
                      physics: _physics,
                      child: _SheetSurface(
                        attached: true,
                        height: height,
                        onFitted: _setFitted,
                        keyboard: media.viewInsets.bottom,
                        bottomInset: media.viewInsets.bottom > 0
                            ? 0
                            : media.padding.bottom,
                        standalone: standalone,
                        child: builder(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// [child] [width] wide, [left] from the screen's left edge; as it is
  /// when [width] is null (upright: the screen's width).
  static Widget _placed({
    required double left,
    required double? width,
    required Widget child,
  }) =>
      // The same widgets upright and sideways: turning the phone keeps the
      // sheet's state (the step a flow is at).
      Padding(
        padding: EdgeInsets.only(left: width == null ? 0 : left),
        child: SizedBox(width: width, child: child),
      );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final sheet = AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = animation.value;
        final shown = _gesture
            ? t
            : MediaQuery.disableAnimationsOf(context)
            ? (t > 0 ? 1.0 : 0.0)
            : _shown(t, animation.status == AnimationStatus.reverse);
        return FractionalTranslation(
          translation: Offset(0, 1 - shown),
          child: child,
        );
      },
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        // The dimmed page as it looked around the sheet, flat, while the
        // page itself is not drawn; a tap on it closes the sheet, as one on
        // the barrier does. The sheet stays the Stack's second child either
        // way, so it keeps its state.
        ValueListenableBuilder<bool>(
          valueListenable: _backdrop,
          builder: (context, backdrop, _) => !backdrop
              ? const SizedBox.shrink()
              : GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: _close,
                  child: ColoredBox(
                    color: Color.alphaBlend(
                      barrier,
                      YiviPalette.of(context).background,
                    ),
                  ),
                ),
        ),
        sheet,
      ],
    );
  }
}

/// The look of every sheet: solid, corners of 38 (concentric with a
/// 44 close button inset 16). Attached to the bottom edge it has square
/// bottom corners, which the screen's own corners round off.
class _SheetSurface extends StatefulWidget {
  final bool attached;

  /// Its full height; lower while a page fits its content.
  final double height;
  // Room for the home indicator, handed to the content as its bottom padding.
  final double bottomInset;

  /// The keyboard's height: the content (its scroll view and pinned buttons)
  /// ends above it, the sheet itself does not move or grow.
  final double keyboard;
  final Widget child;

  /// See [showSheet]: in a flow (not standalone) a floating sheet never
  /// gets lower from one page to the next.
  final bool standalone;

  /// Told whether the sheet is lower than [height] (or on its way there), so
  /// the route leaves the page above it uncovered.
  final ValueChanged<bool>? onFitted;

  /// The room inside it.
  final SheetMetrics metrics;

  const _SheetSurface({
    required this.attached,
    required this.height,
    this.bottomInset = 0,
    this.keyboard = 0,
    this.standalone = false,
    this.onFitted,
    this.metrics = SheetMetrics.phone,
    required this.child,
  });

  static const _radius = Radius.circular(YiviCorners.sheet);

  @override
  State<_SheetSurface> createState() => _SheetSurfaceState();
}

class _SheetSurfaceState extends State<_SheetSurface>
    with SingleTickerProviderStateMixin {
  /// The height a page that fits its content asks for ([SheetPage.fit]);
  /// null: full height.
  double? _fit;

  /// No page has said yet how high it wants the sheet: the first answer
  /// is taken at once, while the sheet is still coming up.
  bool _first = true;

  /// The height laid out now, between full and fitted while it changes.
  late final _height = AnimationController.unbounded(vsync: this);

  /// The height of the frame the last report was measured in.
  double _laidOut = 0;

  @override
  void dispose() {
    _height.dispose();
    super.dispose();
  }

  /// A page's report: [slack] is how much room its content leaves (negative
  /// when it scrolls), null when it wants the full height.
  void _report(double? slack) {
    if (!mounted) return;
    final full = widget.height;
    double? fit;
    if (slack != null) {
      final wanted = _laidOut - slack;
      // Nearly full: just full.
      fit = wanted >= full - 24 ? null : wanted;
    }
    // A tablet's sheet in a flow keeps one height on every step: it grows to
    // a taller page, and stays there.
    if (!widget.attached && !widget.standalone && !_first) {
      final now = _fit;
      if (now == null || (fit != null && fit < now)) fit = now;
    }
    if (fit == _fit && !_first) return;
    if (fit != null && _fit != null && (fit - _fit!).abs() < 0.5) return;
    final wasFirst = _first;
    _first = false;
    _fit = fit;
    final target = fit ?? full;
    if (fit != null) widget.onFitted?.call(true);
    if (wasFirst || MediaQuery.disableAnimationsOf(context)) {
      _height.value = target;
      if (fit == null) widget.onFitted?.call(false);
      setState(() {});
      return;
    }
    // Grows into the full sheet while the next page slides in (or back to
    // the fitted one as it slides out), as a low sheet grows into the one a
    // card is added in.
    _height
        .animateTo(
          target,
          duration: const Duration(milliseconds: 450),
          curve: YiviMotion.ease,
        )
        .whenCompleteOrCancel(() {
          if (mounted && _fit == null) widget.onFitted?.call(false);
        });
  }

  @override
  Widget build(BuildContext context) {
    final attached = widget.attached;
    final full = widget.height;
    if (_first || (_fit == null && !_height.isAnimating)) {
      _height.value = _fit ?? full;
    }
    final keyboard = widget.keyboard;
    final bottomInset = widget.bottomInset;
    final palette = YiviPalette.of(context);
    final radius = attached
        ? const BorderRadius.vertical(top: _SheetSurface._radius)
        : const BorderRadius.all(_SheetSurface._radius);
    final shape = RoundedRectangleBorder(borderRadius: radius);
    final media = MediaQuery.of(context);
    // Solid, at the sheet level: in light the page colour, so its white cards stand out without a shadow; in dark below
    // the raised cards in it ([YiviPaletteScope]).
    final fill = palette.sheet;
    final sheet = Surface(
      key: const Key("glass_sheet"),
      fill: fill,
      shape: shape,
      // Its content lays out by the sheet's width, not the screen's
      // (useSheetColumns).
      child: LayoutBuilder(
        builder: (context, constraints) => SheetWidthScope(
          width: constraints.maxWidth,
          child: ClipPath(
            clipper: ShapeBorderClipper(shape: shape),
            child: _SheetHeight(
              height: _height,
              onLaidOut: (h) => _laidOut = h,
              covered: (h) => attached ? keyboard : _covered(h),
              child: MediaQuery(
                data: media.copyWith(
                  padding: media.padding.copyWith(
                    top: 0,
                    bottom: 20 + bottomInset,
                    // In landscape the sheet sits between the side insets.
                    left: 0,
                    right: 0,
                  ),
                  // The device's inset where the sheet meets the bottom edge,
                  // so a button lands where it does on a full screen.
                  viewPadding: media.viewPadding.copyWith(
                    top: 0,
                    bottom: attached ? media.viewPadding.bottom : 0,
                  ),
                ),
                // Its bar has the way on at the bottom when it floats.
                child: _SheetFloating(
                  floating: !attached,
                  standalone: widget.standalone,
                  child: SheetMetricsScope(
                    metrics: widget.metrics,
                    child: _SheetFit(
                      report: _report,
                      // Cards on the sheet one level above it.
                      child: YiviPaletteScope.onSheet(child: widget.child),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (attached) return sheet;
    // Floating, a sheet lower than the full one sits in the middle of where
    // the full one would be, or of what the keyboard leaves of it.
    return AnimatedBuilder(
      animation: _height,
      child: sheet,
      builder: (context, child) => Padding(
        padding: EdgeInsets.only(top: _above(_height.value)),
        child: child,
      ),
    );
  }

  /// Floating: how far below the top of the full sheet's place a sheet
  /// [height] high starts, centred in what the keyboard leaves of it.
  double _above(double height) =>
      math.max(0.0, (widget.height - widget.keyboard - height) / 2);

  /// Floating: how much of a sheet [height] high the keyboard covers.
  double _covered(double height) => math.max(
    0.0,
    _above(height) + height - (widget.height - widget.keyboard),
  );
}

/// The sheet's height while it changes between fitting its content and
/// full. Tells [onLaidOut] the height of every layout.
class _SheetHeight extends StatelessWidget {
  final Animation<double> height;
  final ValueChanged<double> onLaidOut;

  /// How much of the sheet, at a height, the keyboard covers: the content
  /// ends above it.
  final double Function(double height) covered;
  final Widget child;

  const _SheetHeight({
    required this.height,
    required this.onLaidOut,
    required this.covered,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: height,
      child: child,
      builder: (context, child) {
        onLaidOut(height.value);
        return SizedBox(
          height: height.value,
          child: Padding(
            padding: EdgeInsets.only(bottom: covered(height.value)),
            child: child,
          ),
        );
      },
    );
  }
}

/// Where a page of a sheet tells it how high it wants to be: see
/// [SheetPage.fit].
class _SheetFit extends InheritedWidget {
  final ValueChanged<double?> report;

  const _SheetFit({required this.report, required super.child});

  static ValueChanged<double?>? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SheetFit>()?.report;

  @override
  bool updateShouldNotify(_SheetFit old) => old.report != report;
}

/// Tells a [SheetScrollView] in a page that fits its content to measure
/// it ([SheetPage.fit]); only on the page on top.
class _FitPage extends InheritedWidget {
  final ValueChanged<double?> report;

  const _FitPage({required this.report, required super.child});

  static _FitPage? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FitPage>();

  @override
  bool updateShouldNotify(_FitPage old) => old.report != report;
}

/// Whether the sheet around [context] floats in the middle of the window
/// (a tablet's sheet) rather than being attached to the bottom edge. Its
/// way on is then at the bottom, full width, unless the page is one where
/// you type ([_SheetTyping]).
///
/// It also says whether the sheet is [showSheet]'s standalone one.
class _SheetFloating extends InheritedWidget {
  final bool floating;
  final bool standalone;

  const _SheetFloating({
    required this.floating,
    required this.standalone,
    required super.child,
  });

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SheetFloating>()?.floating ??
      false;

  /// Whether the sheet around [context] stands on its own ([showSheet]).
  static bool standaloneOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_SheetFloating>()
          ?.standalone ??
      false;

  @override
  bool updateShouldNotify(_SheetFloating old) =>
      old.floating != floating || old.standalone != standalone;
}

/// Whether a sheet page shows its way on ([SheetAction]) in its bar: in a
/// wide sheet (a phone held sideways), where there is no room for a button
/// at the bottom, and on a tablet's sheet on a page where you type
/// ([SheetPage.typing]), where the keyboard would cover it. A phone held
/// upright, and a tablet's sheet on every other page, has it at the bottom,
/// full width.
bool _actionInBar(BuildContext context) => _SheetFloating.of(context)
    ? _SheetTyping.of(context)
    : useSheetColumns(context);

/// Whether the sheet page around [context] is one where you type (a search,
/// an address, a code): see [SheetPage.typing].
class _SheetTyping extends InheritedWidget {
  final bool typing;

  const _SheetTyping({required this.typing, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SheetTyping>()?.typing ??
      false;

  @override
  bool updateShouldNotify(_SheetTyping old) => old.typing != typing;
}

/// What a sideways [SheetPage] puts at the bottom of its
/// [SheetSplit]'s left column: its [SheetPage.bottom], when it is not
/// in the bar.
class SheetSplitBottom extends InheritedWidget {
  final Widget bottom;

  const SheetSplitBottom({
    super.key,
    required this.bottom,
    required super.child,
  });

  static Widget? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SheetSplitBottom>()?.bottom;

  @override
  bool updateShouldNotify(SheetSplitBottom old) => old.bottom != bottom;
}

/// Every page under it has the close button at the right of the bar where
/// the way on is at the bottom (a phone held upright, a tablet's sheet), also
/// the pages that are otherwise left by back or a drag down (adding a card:
/// the right of the bar is free there). Where the way on is in the bar the
/// pages keep their own buttons.
class SheetKeepsClose extends InheritedWidget {
  const SheetKeepsClose({super.key, required super.child});

  /// Whether [context] is in the pages of adding a card (sideways their way
  /// on takes the close button's place).
  static bool inScope(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SheetKeepsClose>() != null;

  /// Whether the pages at [context] show the close button at the right.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SheetKeepsClose>() != null &&
      !_actionInBar(context);

  @override
  bool updateShouldNotify(SheetKeepsClose oldWidget) => false;
}

/// Asks before the sheet around it closes, while [ask] is true: a tap outside
/// the sheet, its close button or the system back then runs [confirm]
/// instead, and the sheet closes only when that returns true. A drag or pull
/// down does not move the sheet then; its list just scrolls. While [ask] is
/// false the sheet closes as usual.
class SheetConfirmDismiss extends StatelessWidget {
  final bool ask;
  final Future<bool> Function() confirm;
  final Widget child;

  const SheetConfirmDismiss({
    super.key,
    required this.ask,
    required this.confirm,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !ask,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      // The sheet's navigator, also from a page of its pages.
      final navigator =
          _sheetRouteOf(context)?.navigator ?? Navigator.of(context);
      if (await confirm() && navigator.mounted) navigator.pop();
    },
    child: child,
  );
}

/// A page of [SheetPages] with screens of its own (adding a document):
/// while [enabled], a back swipe on the page goes back one of its screens,
/// following the finger, instead of back a page of the sheet.
abstract interface class SheetInnerSwipe {
  /// Whether a swipe that starts now goes back a screen in the page.
  bool get enabled;

  void start();

  /// [delta]: the part of the page's width the finger moved, to the right.
  void update(double delta);

  /// [velocity]: the finger's speed when let go, in points per second, to
  /// the right.
  void end(double velocity);
}

/// How a sheet page shows each button of its bar while pages change: the
/// button at [spot] ([child]), which is [look] (compared with the other
/// page's at the same spot).
typedef SheetButtonHold =
    Widget Function(BarSpot spot, Object look, Widget child);

/// [child], hidden while not [visible] but still laid out, animated and
/// holding its state (a page's buttons under the top page's own).
Widget _kept(bool visible, Widget child) => Visibility(
  visible: visible,
  maintainSize: true,
  maintainAnimation: true,
  maintainState: true,
  child: child,
);

/// A hand on a sheet: whether a drag or pull of it is under way
/// ([dragging], until the sheet has settled after it), and how far up the
/// sheet is meanwhile ([shown]: 1 all the way up, 0 gone).
typedef SheetHand = ({ValueListenable<bool> dragging, Animation<double> shown});

/// The sheet around a context: the phone's sheet, a tablet's form sheet,
/// or none. Each getter looks it up when it is read, and has an answer
/// outside a sheet too.
final class Sheet {
  const Sheet._(this._context);

  final BuildContext _context;

  static Sheet of(BuildContext context) => Sheet._(context);

  /// A tablet's form sheet, floating in the middle of the window.
  bool get floating => _SheetFloating.of(_context);

  /// The pop scopes in the sheet are being told about a close by its close
  /// button (not the system back).
  bool get closing => _sheetClosing(_context);

  /// The hand on the sheet; null outside one.
  SheetHand? get hand => _sheetHand(_context);

  /// Closes the sheet, through a scope that may ask first; outside a sheet
  /// the route is asked to pop.
  void close() => _closeSheet(_context);

  /// The sheet waits [delay] before it goes when it is next closed; nothing
  /// outside a sheet.
  void delayClose(Duration delay) => _delayClose(_context, delay);

  /// The way on goes in the bar: where a sheet has columns (a phone held
  /// sideways), also outside a sheet, and on a tablet's sheet on a page
  /// where you type.
  static bool actionInBar(BuildContext context) => _actionInBar(context);
}

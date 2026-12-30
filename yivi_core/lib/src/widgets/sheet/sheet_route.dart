part of "sheet.dart";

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
  Color get barrierColor => sheetDim;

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
                      sheetDim,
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

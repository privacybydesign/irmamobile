part of "sheet.dart";

/// Pages inside one sheet, as the navigation stack of a native iOS sheet:
/// routes on a navigator of the sheet's own. [pages] is the stack, the
/// first at the bottom, each with a key of its own; the last is shown.
///
/// A new last page slides in from the right over the one under it, which
/// moves 30% of the way left, at the speed and on the curves of the app's
/// pages; a removed one slides back out. A horizontal swipe anywhere on a
/// subpage takes it back the iOS way: it follows the finger, and past half
/// way or with a flick it calls [onBack], which removes it. Heroes fly
/// between the pages, also with the finger.
///
/// A [SheetPage] slides its body; its bar's buttons stay where they are
/// (one both pages have stays as it is, the others fade there) and its
/// title hands over to the other page's in the bar, as on iOS 18. Any other page slides as a whole when it is wrapped in a
/// [SheetPageMotion].
class SheetPages extends StatefulWidget {
  final List<Widget> pages;
  final VoidCallback onBack;

  const SheetPages({super.key, required this.pages, required this.onBack});

  /// How long a page slides in or out: as long as a page of the app
  /// ([YiviCupertinoPageTransitionsBuilder]), so a step in a sheet moves as
  /// fast as any page.
  static const slideDuration = Duration(milliseconds: 500);

  /// How far the page under a new one moves left, as a fraction of the
  /// width: a little less than under the app's pages (a third).
  static const underShift = 0.3;

  /// The page of these pages around [context]; null outside pages. It
  /// depends on the page's role, so a page that reads it builds again as
  /// it goes under another or comes back on top.
  static SheetPageInfo? maybeOf(BuildContext context) {
    final role = context.dependOnInheritedWidgetOfExactType<_SheetPageRole>();
    return role == null ? null : SheetPageInfo._(role);
  }

  @override
  State<SheetPages> createState() => _SheetPagesState();
}

class _SheetPagesState extends State<SheetPages> {
  final _navigator = GlobalKey<NavigatorState>();

  /// See [SheetPageInfo.memory].
  final _memory = <Object, Object?>{};

  /// See [SheetPageInfo.coming].
  late final _coming = ValueNotifier<Object?>(widget.pages.last.key);

  /// What each page has in its bar, by page key (see [_SheetPageRole.chrome]).
  final _chrome = <Object?, _Chrome>{};

  /// The pages with buttons held in place (see [SheetHold]).
  final _held = <Object?>{};

  /// The pages whose buttons fade instead (see [SheetButtonsFade]).
  final _fading = <Object?>{};

  /// The pages that take the back swipe themselves, by page key (see
  /// [SheetPageInfo.setInnerSwipe]).
  final _inner = <Object?, SheetInnerSwipe>{};

  @override
  void didUpdateWidget(SheetPages oldWidget) {
    super.didUpdateWidget(oldWidget);
    _coming.value = widget.pages.last.key;
  }

  @override
  void dispose() {
    _top?.blocks.removeListener(_blocksChanged);
    _coming.dispose();
    super.dispose();
  }

  /// The page on top, and whether something on it takes the back itself.
  _SheetPageRoute? _top;

  void _setTop(_SheetPageRoute route) {
    if (_top == route) return;
    _top?.blocks.removeListener(_blocksChanged);
    _top = route..blocks.addListener(_blocksChanged);
    _blocksChanged();
  }

  /// After the frame: a page's pop handler comes and goes as it builds.
  void _blocksChanged() => afterFrame(() {
    if (mounted) setState(() {});
  });

  /// A page's route went: taken away by the navigator (a swipe back), the
  /// pages are told, as by the back button; a page the pages dropped
  /// themselves is gone already.
  void _removed(Page<Object?> page) {
    final gone = (page as _SheetPageEntry).child;
    final still = widget.pages.any(
      (p) => p.key == null ? identical(p, gone) : p.key == gone.key,
    );
    if (still) widget.onBack();
  }

  /// The system back (Android) on a subpage: back a page, as the back
  /// button and the swipe, instead of closing the sheet. Not while another
  /// route is over the sheet, nor on a page that steps back through its own
  /// screens (its [NavigatorPopHandler] gets the back then).
  Future<bool> _systemBack() async {
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return false;
    if (widget.pages.length < 2) return false;
    final inner = _inner[widget.pages.last.key];
    if (inner != null && inner.enabled) return false;
    // A page still sliding or held: the back is used up, the slide goes on.
    final navigator = _navigator.currentState;
    if (navigator == null || BackSwipe.linear(navigator)) return true;
    widget.onBack();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    // Only under a Router: the system back reaches the app through it.
    final router = Router.maybeOf(context);
    final pages = LayoutBuilder(
      builder: (context, constraints) => _SheetPagesScope(
        state: this,
        width: constraints.maxWidth,
        // A page that steps back through screens of its own gets the back
        // (the system's, a tap outside) while it can; otherwise the sheet's
        // route gets it, as it always did.
        child: PopScope<Object?>(
          canPop: !(_top?.blocks.value ?? false),
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) _top?.onPopInvokedWithResult(false, null);
          },
          child: OwnHeroes(
            child: Navigator(
              key: _navigator,
              pages: [
                for (final (i, page) in widget.pages.indexed)
                  _SheetPageEntry(
                    key: ValueKey(("sheet_page", page.key ?? i)),
                    child: page,
                  ),
              ],
              onDidRemovePage: _removed,
            ),
          ),
        ),
      ),
    );
    return router?.backButtonDispatcher == null
        ? pages
        : BackButtonListener(onBackButtonPressed: _systemBack, child: pages);
  }
}

/// The pages' state and the width they slide across, for their routes.
class _SheetPagesScope extends InheritedWidget {
  final _SheetPagesState state;
  final double width;

  const _SheetPagesScope({
    required this.state,
    required this.width,
    required super.child,
  });

  static _SheetPagesScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SheetPagesScope>()!;

  @override
  bool updateShouldNotify(_SheetPagesScope old) =>
      state != old.state || width != old.width;
}

/// One page of [SheetPages] on its navigator.
class _SheetPageEntry extends Page<void> {
  final Widget child;

  const _SheetPageEntry({required super.key, required this.child});

  @override
  Route<void> createRoute(BuildContext context) => _SheetPageRoute(this);
}

/// The route of a page of [SheetPages]: it moves nothing itself; the page
/// gets its place in the slide ([_SheetPageRole]) and moves what it moves
/// (a [SheetPage] only its body, its bar stays).
class _SheetPageRoute extends PageRoute<void> {
  _SheetPageRoute(_SheetPageEntry entry) : super(settings: entry);

  /// Whether something on the page takes the back itself now (a page that
  /// steps back through screens of its own, with its pop handler).
  final blocks = ValueNotifier(false);
  final _entries = <PopEntry<Object?>>{};

  @override
  void registerPopEntry(PopEntry<Object?> popEntry) {
    super.registerPopEntry(popEntry);
    _entries.add(popEntry);
    popEntry.canPopNotifier.addListener(_checkBlocks);
    _checkBlocks();
  }

  @override
  void unregisterPopEntry(PopEntry<Object?> popEntry) {
    super.unregisterPopEntry(popEntry);
    _entries.remove(popEntry);
    popEntry.canPopNotifier.removeListener(_checkBlocks);
    _checkBlocks();
  }

  void _checkBlocks() =>
      blocks.value = _entries.any((e) => !e.canPopNotifier.value);

  @override
  void dispose() {
    blocks.dispose();
    super.dispose();
  }

  Widget get page => (settings as _SheetPageEntry).child;

  /// The route under this one, and the last one over it: the page this one
  /// changes with while one slides over the other.
  Route<dynamic>? below;
  Route<dynamic>? above;

  @override
  void didChangePrevious(Route<dynamic>? previousRoute) {
    below = previousRoute;
    super.didChangePrevious(previousRoute);
  }

  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    // Kept while the one over it slides out.
    if (nextRoute != null) above = nextRoute;
    super.didChangeNext(nextRoute);
  }

  @override
  Duration get transitionDuration => SheetPages.slideDuration;

  @override
  Duration get reverseTransitionDuration => SheetPages.slideDuration;

  @override
  bool get opaque => true;

  @override
  bool get maintainState => true;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => page;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _SheetPageHost(
    route: this,
    animation: animation,
    secondary: secondaryAnimation,
    child: child,
  );
}

/// A route's animation as the pages slide on it, on the curves of the
/// app's pages ([YiviCupertinoPageTransitionsBuilder]): the page on top
/// iOS's push curve, the page [under] it its own; linear while a finger
/// moves the page.
class _SheetCurve extends Animation<double>
    with AnimationWithParentMixin<double> {
  @override
  final Animation<double> parent;
  final bool under;
  final bool Function() linear;

  _SheetCurve(this.parent, {required this.under, required this.linear});

  @override
  double get value {
    final t = parent.value;
    if (t == 0 || t == 1 || linear()) return t;
    final back = parent.status == AnimationStatus.reverse;
    final curve = under
        ? PushCurves.under(reverse: back)
        : PushCurves.top(reverse: back);
    return curve.transform(t);
  }
}

/// Gives a page its place in the slide, built anew only when a slide
/// starts or ends, and takes the back swipe on it.
class _SheetPageHost extends StatefulWidget {
  final _SheetPageRoute route;
  final Animation<double> animation;
  final Animation<double> secondary;
  final Widget child;

  const _SheetPageHost({
    required this.route,
    required this.animation,
    required this.secondary,
    required this.child,
  });

  @override
  State<_SheetPageHost> createState() => _SheetPageHostState();
}

class _SheetPageHostState extends State<_SheetPageHost> {
  NavigatorState? get _navigator => widget.route.navigator;

  bool _linear() => BackSwipe.linear(_navigator);

  /// This page coming in or going out, and a page coming in over it or
  /// going out: each with the fades of what is in one page's bar alone.
  late final _own = _SheetCurve(
    widget.animation,
    under: false,
    linear: _linear,
  );
  late final _over = _SheetCurve(
    widget.secondary,
    under: true,
    linear: _linear,
  );
  late final _ownFades = _fades(_own);
  late final _overFades = _fades(_over);

  static (Animation<double>, Animation<double>) _fades(
    Animation<double> slide,
  ) => (
    slide.drive(CurveTween(curve: const Interval(0.4, 1))),
    ReverseAnimation(slide.drive(CurveTween(curve: const Interval(0, 0.6)))),
  );

  BackSwipe? _swipe;
  SheetInnerSwipe? _innerDrag;

  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(_changed);
    widget.secondary.addStatusListener(_changed);
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_changed);
    widget.secondary.removeStatusListener(_changed);
    _swipe?.abandon();
    super.dispose();
  }

  void _changed(AnimationStatus _) {
    if (mounted) setState(() {});
  }

  static Key? _keyOf(Route<dynamic>? route) =>
      route is _SheetPageRoute ? route.page.key : null;

  void _dragStart(_SheetPagesScope pages) {
    final route = widget.route;
    final inner = pages.state._inner[route.page.key];
    if (widget.animation.value == 1 &&
        widget.secondary.value == 0 &&
        inner != null &&
        inner.enabled) {
      // Back a screen inside the page, not a page of the sheet.
      _innerDrag = inner..start();
    } else if (!route.isFirst && route.isCurrent) {
      _swipe = BackSwipe.start(route);
    }
  }

  void _dragUpdate(DragUpdateDetails d, double width) {
    final delta = (d.primaryDelta ?? 0) / width;
    if (_innerDrag case final inner?) return inner.update(delta);
    _swipe?.drag(delta);
  }

  void _dragEnd(double velocity, double width) {
    if (_innerDrag case final inner?) {
      _innerDrag = null;
      return inner.end(velocity / width);
    }
    _swipe?.end(velocity / width);
    _swipe = null;
  }

  @override
  Widget build(BuildContext context) {
    final pages = _SheetPagesScope.of(context);
    final state = pages.state;
    final route = widget.route;
    // On top: nothing over it (also while it goes); under: a page over it,
    // coming or going.
    final top = widget.secondary.value == 0;
    if (top && route.isCurrent) state._setTop(route);
    final moving = top
        ? widget.animation.value < 1 && route.below != null
        : widget.secondary.value < 1;
    final (fadeIn, fadeOut) = top ? _ownFades : _overFades;
    final role = _SheetPageRole(
      top: top,
      animation: top ? _own : _over,
      moving: moving,
      reduce: MediaQuery.disableAnimationsOf(context),
      width: pages.width,
      memory: state._memory,
      coming: state._coming,
      fadeIn: fadeIn,
      fadeOut: fadeOut,
      chrome: state._chrome,
      held: state._held,
      fading: state._fading,
      inner: state._inner,
      pageKey: route.page.key,
      otherKey: !moving ? null : _keyOf(top ? route.below : route.above),
      time: top ? widget.animation : widget.secondary,
      linear: _linear,
      linearChanges: _navigator == null
          ? null
          : BackSwipe.linearListenable(_navigator!),
      // The top page is a route of its own for screen readers, so a new
      // step is announced by its title and focused.
      child: Semantics(
        scopesRoute: top,
        explicitChildNodes: true,
        // The page underneath, and a page on its way out, hold no focus: a
        // field on it gives up its keyboard, and autofocus can't take it.
        child: ExcludeFocus(
          excluding: !top || widget.animation.status == AnimationStatus.reverse,
          // The page underneath shows only while the top one moves: hidden
          // here in the same frame the top one stops moving (and stops
          // covering it with the sheet's colour), not a frame later by the
          // navigator. Its heroes stay out of flights while it is hidden.
          child: Offstage(
            offstage: !top && !moving,
            child: TickerMode(
              enabled: top || moving,
              child: HeroMode(enabled: top || moving, child: widget.child),
            ),
          ),
        ),
      ),
    );
    // A page with screens of its own takes the swipe also as the only page.
    // The detector is always there, without handlers when the page takes
    // no swipe: a wrapper that came and went as pages change would move the
    // route's page to a new parent in the frame they change, which leaves
    // the screen reader's tree pointing at the old one.
    final swipes = !route.isFirst || state._inner.containsKey(route.page.key);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      // Not a thing to land on for a screen reader: the bar has a button.
      excludeFromSemantics: true,
      onHorizontalDragStart: !swipes ? null : (_) => _dragStart(pages),
      onHorizontalDragUpdate: !swipes
          ? null
          : (d) => _dragUpdate(d, pages.width),
      onHorizontalDragEnd: !swipes
          ? null
          : (d) => _dragEnd(d.velocity.pixelsPerSecond.dx, pages.width),
      onHorizontalDragCancel: !swipes ? null : () => _dragEnd(0, pages.width),
      child: role,
    );
  }
}

/// Where a page of [SheetPages] is while pages change: on top or under
/// it, the [animation] (1 when the top page is fully in), and with [reduce] a fade
/// instead of a slide. It changes only when a slide starts or ends: the slide
/// itself moves and fades layers through [animation], so nothing rebuilds per
/// frame.
class _SheetPageRole extends InheritedWidget {
  final bool top;
  final Animation<double> animation;

  /// The top page is coming in or going out over a page under it.
  final bool moving;
  final bool reduce;

  /// The width the pages slide across.
  final double width;
  final Map<Object, Object?> memory;

  /// See [SheetPageInfo.coming].
  final ValueListenable<Object?> coming;

  /// The opacity of what is in the top page's bar alone, and of what is in
  /// the other page's alone: the one goes before the other comes, so two
  /// titles are never both half there.
  final Animation<double> fadeIn;
  final Animation<double> fadeOut;

  /// What each page has in its bar, by page key: a [SheetPage] notes
  /// its own as it builds, and reads the other page's ([otherKey]) to fade
  /// what they do not share.
  final Map<Object?, _Chrome> chrome;

  /// The pages with buttons held in place (see [SheetHold]).
  final Set<Object?> held;

  /// The pages whose buttons fade out or in, also when the other page has
  /// buttons too (see [SheetButtonsFade]).
  final Set<Object?> fading;

  /// The pages that take the back swipe themselves (see
  /// [SheetPageInfo.setInnerSwipe]).
  final Map<Object?, SheetInnerSwipe> inner;
  final Key? pageKey;

  /// The page this one changes with while [moving]; null otherwise.
  final Key? otherKey;

  /// The page on top's own animation, in the transition's time (not on a
  /// curve): this page's own on top, the one over it underneath. The bar's
  /// buttons follow it ([BarButtonMotion]).
  final Animation<double> time;

  /// Whether a finger moves the pages (or they land after one let go).
  final bool Function() linear;

  /// Where the two pages are now, 0 on the first and 1 on the second
  /// ([BarProgress]).
  double get progress => BarProgress.of(
    time.value,
    reverse: time.status == AnimationStatus.reverse,
    linear: linear(),
  );
  final Listenable? linearChanges;

  const _SheetPageRole({
    required this.top,
    required this.animation,
    required this.moving,
    required this.reduce,
    required this.width,
    required this.memory,
    required this.coming,
    required this.fadeIn,
    required this.fadeOut,
    required this.chrome,
    required this.held,
    required this.fading,
    required this.inner,
    required this.pageKey,
    required this.otherKey,
    required this.time,
    required this.linear,
    required this.linearChanges,
    required super.child,
  });

  /// What the page this one changes with has in its bar; null when pages
  /// are not changing, or it is not a [SheetPage].
  _Chrome? get other => otherKey == null ? null : chrome[otherKey];

  /// How a part of this page that the other page lacks shows: fading in on
  /// top, out underneath.
  Animation<double> get ownOpacity => top ? fadeIn : fadeOut;

  /// [child] where this page is: the content slides over, the top page in
  /// from the right as the one under it goes out to the left, side by side
  /// (or, with reduced motion, the one fades into the other).
  Widget slide(Widget child) => _slidePage(
    animation: animation,
    top: top,
    moving: moving,
    reduce: reduce,
    child: child,
  );

  /// How far [slide] has moved this page, as a fraction of [width].
  double get slidOffset {
    if (reduce) return 0;
    final t = animation.value;
    return top ? 1 - t : -t * SheetPages.underShift;
  }

  /// How the title of this page shows with Reduce motion: fading in on
  /// top, out underneath.
  Animation<double>? get titleOpacity => !moving ? null : ownOpacity;

  static _SheetPageRole? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SheetPageRole>();

  @override
  bool updateShouldNotify(_SheetPageRole old) =>
      top != old.top ||
      animation != old.animation ||
      moving != old.moving ||
      reduce != old.reduce ||
      width != old.width ||
      otherKey != old.otherKey;
}

/// [child] in the slide of two pages: on [top] it comes in from the right,
/// under it goes part of the way left. With [reduce] it fades instead.
Widget _slidePage({
  required Animation<double> animation,
  required bool top,
  required bool moving,
  required bool reduce,
  required Widget child,
}) {
  if (reduce) {
    return FadeTransition(
      opacity: top ? animation : ReverseAnimation(animation),
      child: child,
    );
  }
  // Always the same widgets, whatever the page is doing: only their
  // colour changes. A wrapper that came and went (the sheet's colour while
  // sliding in) would rebuild the page from scratch at the end of every
  // slide, restarting what it animates (the card on "Success" dropping in
  // twice) and losing its scroll.
  return _Slide(
    animation: animation,
    from: top ? 1 : 0,
    to: top ? 0 : -SheetPages.underShift,
    // The top page covers the one under it, which only moves part of
    // the way: it has the sheet's own colour.
    child: _SheetColoured(coloured: top && moving, child: child),
  );
}

/// The slide of [SheetPages] for a screen of a page with a navigator of its
/// own (adding a document): the transition of that screen's [route].
class SheetInnerSlide extends StatefulWidget {
  final PageRoute<dynamic> route;

  /// The screen coming in or going out, and one coming in over it or going
  /// out.
  final Animation<double> animation;
  final Animation<double> secondary;
  final Widget child;

  const SheetInnerSlide({
    super.key,
    required this.route,
    required this.animation,
    required this.secondary,
    required this.child,
  });

  @override
  State<SheetInnerSlide> createState() => _SheetInnerSlideState();
}

class _SheetInnerSlideState extends State<SheetInnerSlide> {
  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(_statusChanged);
    widget.secondary.addStatusListener(_statusChanged);
  }

  @override
  void didUpdateWidget(SheetInnerSlide old) {
    super.didUpdateWidget(old);
    if (old.animation != widget.animation) {
      old.animation.removeStatusListener(_statusChanged);
      widget.animation.addStatusListener(_statusChanged);
    }
    if (old.secondary != widget.secondary) {
      old.secondary.removeStatusListener(_statusChanged);
      widget.secondary.addStatusListener(_statusChanged);
    }
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_statusChanged);
    widget.secondary.removeStatusListener(_statusChanged);
    super.dispose();
  }

  // A slide that starts has not moved yet: the screen has its colour from
  // that frame on, so the one under it never shows through.
  void _statusChanged(AnimationStatus status) {
    if (mounted) setState(() {});
  }

  bool _linear() => BackSwipe.linear(widget.route.navigator);

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return _slidePage(
      animation: _SheetCurve(widget.secondary, under: true, linear: _linear),
      top: false,
      moving: widget.secondary.status != AnimationStatus.dismissed,
      reduce: reduce,
      child: _slidePage(
        animation: _SheetCurve(widget.animation, under: false, linear: _linear),
        top: true,
        moving: widget.animation.status != AnimationStatus.completed,
        reduce: reduce,
        child: widget.child,
      ),
    );
  }
}

/// What a [SheetPage] has in its bar: its buttons by spot (see
/// [SheetButtonHold]), and [title], the key of its title widget, so two
/// pages with the same one keep it in place instead of fading it.
class _Chrome {
  final Map<BarSpot, Object> buttons = {};

  /// Where each of those buttons is drawn, for the page over it: the
  /// page's own, kept as it builds again.
  final Map<BarSpot, BarButtonSource> sources;
  final Key? title;

  /// The page whose buttons this page draws over both pages while they
  /// change ([BarGhost]); that page does not draw them itself meanwhile.
  Object? drawsFor;

  _Chrome(this.title, this.sources);
}

/// A button of a [SheetPage]'s bar while pages change, as
/// [BarButtonMotion] says: the same button as the other page's at its spot
/// stays (shown by the page on top), another fades where it is.
class _HeldButton extends StatelessWidget {
  final _SheetPageRole role;

  /// Whether the other page has the same button at its spot: asked when
  /// the button is painted, once both pages have built in the frame.
  final bool Function() shared;
  final Widget child;

  const _HeldButton({
    required this.role,
    required this.shared,
    required this.source,
    required this.child,
  });

  /// Where this button is drawn, for the page over it.
  final BarButtonSource source;

  BarButtonMotion _motion() {
    final time = role.time;
    // Under the page on top, once it has moved: that page draws this one.
    if (!role.top && time.value > 0 && role.other?.drawsFor == role.pageKey) {
      return BarButtonMotion.hidden;
    }
    return BarButtonMotion.of(
      top: role.top,
      shared: shared(),
      q: role.progress,
    );
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !role.top,
    child: AnimatedBuilder(
      animation: Listenable.merge([role.time, role.linearChanges]),
      builder: (context, child) =>
          BarButtonPaint(motion: _motion, source: source, child: child!),
      child: child,
    ),
  );
}

/// What of a [SheetPage]'s bar is not a button (its title) while pages
/// change, as on iOS 18: it stays in the bar; the first page's goes 83 pt
/// left and fades by 40 %, the second page's comes from 150 pt to the right
/// from 35 % ([BarProgress]).
class _BarTitleMotion extends StatelessWidget {
  final _SheetPageRole role;
  final Widget child;

  const _BarTitleMotion({required this.role, required this.child});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([role.time, role.linearChanges]),
    builder: (context, child) {
      if (!role.moving) return child!;
      final q = role.progress;
      final (opacity, shift) = role.top
          ? (
              BarProgress.arrivingTitleOpacity(q),
              BarProgress.arrivingTitleShift(q),
            )
          : (
              BarProgress.leavingTitleOpacity(q),
              BarProgress.leavingTitleShift(q),
            );
      return Opacity(
        opacity: opacity,
        child: Transform.translate(offset: Offset(shift, 0), child: child),
      );
    },
    child: child,
  );
}

/// The buttons of the page under the top one ([other]), drawn by the top
/// page over both pages while they change, where they are: no page's edge
/// passes over them. [mine] is what the top page has itself.
class _Ghosts extends StatelessWidget {
  final _SheetPageRole role;
  final _Chrome other;
  final Map<BarSpot, Object> mine;

  const _Ghosts({required this.role, required this.other, required this.mine});

  BarButtonMotion _motion(BarSpot spot) {
    final time = role.time;
    final t = time.value;
    if (t <= 0) return BarButtonMotion.hidden;
    // A button this page has too: this page's own shows.
    final theirs = (role.other ?? other).buttons[spot];
    if (theirs == null || mine[spot] == theirs) return BarButtonMotion.hidden;
    return BarButtonMotion.of(top: false, shared: false, q: role.progress);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([role.time, role.linearChanges]),
    builder: (context, _) => Stack(
      clipBehavior: Clip.none,
      children: [
        for (final MapEntry(key: spot, value: source) in other.sources.entries)
          Positioned(
            left: 0,
            top: 0,
            child: BarGhost(source: source, motion: () => _motion(spot)),
          ),
      ],
    ),
  );
}

/// [child] on the sheet's colour while [coloured]; see-through otherwise,
/// with the same widgets either way (see [_SheetPageRole.slide]).
class _SheetColoured extends StatelessWidget {
  final bool coloured;
  final Widget child;

  const _SheetColoured({required this.coloured, required this.child});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: coloured ? YiviPalette.of(context).sheet : Colors.transparent,
    child: child,
  );
}

/// Moves [child] sideways by a fraction of its width, from [from] (slide 0)
/// to [to] (slide 1), repainting only.
class _Slide extends AnimatedWidget {
  final double from;
  final double to;
  final Widget child;

  const _Slide({
    required Animation<double> animation,
    required this.from,
    required this.to,
    required this.child,
  }) : super(listenable: animation);

  @override
  Widget build(BuildContext context) {
    final t = (listenable as Animation<double>).value;
    return FractionalTranslation(
      translation: Offset(from + (to - from) * t, 0),
      child: child,
    );
  }
}

/// The buttons of a page of [SheetPages] (its bottom bar, or the
/// actions of a [SheetSplit]): they stay in place while the content slides
/// over to the next page. When both pages have them, the new page's take
/// their place at once; when only one does, they fade.
class SheetHold extends StatefulWidget {
  final Widget child;

  const SheetHold({super.key, required this.child});

  @override
  State<SheetHold> createState() => _SheetHoldState();
}

class _SheetHoldState extends State<SheetHold> {
  _SheetPageRole? _role;

  @override
  void dispose() {
    _role?.held.remove(_role?.pageKey);
    _role?.fading.remove(_role?.pageKey);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final role = _role = _SheetPageRole.maybeOf(context);
    if (role == null) return widget.child;
    role.held.add(role.pageKey);
    if (SheetButtonsFade._isIn(context)) {
      role.fading.add(role.pageKey);
    } else {
      role.fading.remove(role.pageKey);
    }
    final otherKey = role.otherKey;
    if (otherKey == null) return widget.child;
    final fades =
        role.fading.contains(role.pageKey) || role.fading.contains(otherKey);
    final otherHeld = role.held.contains(otherKey) && !fades;
    if (!otherHeld && !role.top && !fades) {
      // The new page builds after this one: look again once it has
      // noted its buttons.
      afterFrame(() {
        if (role.held.contains(otherKey)) setState(() {});
      });
    }
    // Both pages have buttons: the top page's stand in for the other's.
    final Widget shown = otherHeld
        ? HoldsRoom(visible: role.top, child: widget.child)
        : FadeTransition(opacity: role.ownOpacity, child: widget.child);
    return IgnorePointer(
      ignoring: !role.top,
      child: AnimatedBuilder(
        animation: role.animation,
        builder: (context, child) => Transform.translate(
          offset: Offset(-role.slidOffset * role.width, 0),
          child: child,
        ),
        child: shown,
      ),
    );
  }
}

/// Around a page of [SheetPages]: its buttons fade out (or in) as the
/// other page comes, also when that page has buttons, instead of the other
/// page's taking their place at once ([SheetHold]). For a page that is
/// done with its buttons, as an offer once "Success" comes over it: the
/// new page's buttons fade in as when the page under had none.
///
/// Always there around such a page, [fade] saying when: a wrapper that
/// came and went would build the page anew.
class SheetButtonsFade extends InheritedWidget {
  final bool fade;

  const SheetButtonsFade({super.key, required this.fade, required super.child});

  static bool _isIn(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SheetButtonsFade>()?.fade ??
      false;

  @override
  bool updateShouldNotify(SheetButtonsFade oldWidget) => fade != oldWidget.fade;
}

/// A page of [SheetPages] that is not a [SheetPage] (e.g. screens
/// with their own navigator): it slides in and out as a whole.
class SheetPageMotion extends StatelessWidget {
  final Widget child;

  const SheetPageMotion({super.key, required this.child});

  @override
  Widget build(BuildContext context) =>
      _SheetPageRole.maybeOf(context)?.slide(child) ?? child;
}

/// What a page of [SheetPages] knows about its place.
final class SheetPageInfo {
  const SheetPageInfo._(this._role);

  final _SheetPageRole _role;

  /// The key of this page.
  Object? get key => _role.pageKey;

  /// Whether this page is the one on top, not the one under it.
  bool get isTop => _role.top;

  /// Values the pages keep for the next page (e.g. where a progress bar
  /// stood, so the next one fills on from there).
  Map<Object, Object?> get memory => _role.memory;

  /// The key of the page that is on top once the pages stop moving (the
  /// new page while it slides in, the one under while the top one slides
  /// out).
  ValueListenable<Object?> get coming => _role.coming;

  /// Hands the back swipe on this page to [swipe] while it is
  /// [SheetInnerSwipe.enabled] (a page with screens of its own, as
  /// adding a document); null hands it back to the sheet.
  void setInnerSwipe(SheetInnerSwipe? swipe) {
    if (swipe == null) {
      _role.inner.remove(_role.pageKey);
    } else {
      _role.inner[_role.pageKey] = swipe;
    }
  }
}

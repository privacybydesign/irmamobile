part of "sheet.dart";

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

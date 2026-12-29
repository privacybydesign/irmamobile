import "package:flutter/semantics.dart";
import "package:material_ui/material_ui.dart";

import "../theme/back_swipe_transitions.dart";

import "../theme/yivi_corners.dart";
import "../theme/yivi_motion.dart";
import "../theme/yivi_palette.dart";
import "../util/adaptive_layout.dart";
import "../widgets/sheet/form_sheet_frame.dart";
import "../widgets/sheet/sheet.dart";
import "pane_handoff.dart";

/// How a screen is presented at tablet widths (from
/// [isTabletWindow]); on phones every screen fills the window.
enum PresentationMode {
  /// A form sheet over the dimmed app (an error, Change PIN, the debug
  /// screen). A sheet opened from a sheet (an error over Change PIN) steps
  /// in inside the same frame.
  sheet,

  /// A centred column on the plain background (the lock screen,
  /// full-screen system states) on an upright tablet. Wider than high the
  /// screen gets the whole window and lays itself out sideways.
  full,

  /// The whole window, for screens with their own tablet layout (sessions,
  /// the enrollment).
  window,
}

/// How a screen comes in on a phone.
enum PhoneTransition {
  /// The platform's push: a slide from the right with a parallax on iOS
  /// (and the back swipe), the predictive back transition on Android.
  push,

  /// Slides up from the bottom, for flows that run on their own: issuance,
  /// disclosure, e-mail and phone, documents. The next step of such a flow
  /// is pushed.
  rise,
}

/// A go_router page that presents its [child] by [mode] on tablets and with
/// [phoneTransition] on phones. With "Reduce motion" on, every transition is
/// a cross-fade.
class AdaptivePage<T> extends Page<T> {
  final Widget child;
  final PresentationMode mode;
  final PhoneTransition phoneTransition;

  const AdaptivePage({
    required this.child,
    this.mode = PresentationMode.sheet,
    this.phoneTransition = PhoneTransition.push,
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
  });

  @override
  Route<T> createRoute(BuildContext context) => _AdaptiveRoute<T>(this);
}

class _AdaptiveRoute<T> extends PageRoute<T>
    with MaterialRouteTransitionMixin<T>, InstantRouteMixin<T> {
  _AdaptiveRoute(AdaptivePage<T> page) : super(settings: page);

  AdaptivePage<T> get _page => settings as AdaptivePage<T>;

  bool get _expanded => navigator != null && isTabletWindow(navigator!.context);

  bool get _sheet => _page.mode == PresentationMode.sheet && _expanded;

  // A sheet directly over another sheet steps in inside the same frame,
  // without a second dim.
  bool get _stacked =>
      _sheet &&
      _previous is _AdaptiveRoute &&
      (_previous as _AdaptiveRoute)._sheet;
  Route<dynamic>? _previous;

  @override
  void didChangePrevious(Route<dynamic>? previousRoute) {
    _previous = previousRoute;
    super.didChangePrevious(previousRoute);
  }

  /// [PhoneTransition.rise] for the first screen of a flow, a push for the
  /// steps after it.
  PhoneTransition get _phone =>
      _page.phoneTransition == PhoneTransition.rise &&
          _previous is _AdaptiveRoute &&
          (_previous as _AdaptiveRoute)._page.phoneTransition ==
              PhoneTransition.rise
      ? PhoneTransition.push
      : _page.phoneTransition;

  bool get _platformPush => !_expanded && _phone == PhoneTransition.push;

  /// The eased [animation] of the transitions, made once: a new one on every
  /// frame would add a status listener to [animation] each time.
  late final CurvedAnimation _curved = FormSheetFrame.curve(animation!);

  @override
  void dispose() {
    _curved.dispose();
    super.dispose();
  }

  // Only a sheet on a tablet shows the app around it. On a phone the screen
  // covers the window, so it is opaque (once its transition is done), which
  // takes the screens below offstage.
  @override
  bool get opaque => _page.mode != PresentationMode.sheet || !_expanded;

  @override
  bool get maintainState => true;

  // Keeps the screen below still while a sheet or a rising flow comes in.
  @override
  bool get fullscreenDialog => !_platformPush;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      _platformPush ? super.delegatedTransition : null;

  @override
  Duration get transitionDuration => _platformPush
      ? super.transitionDuration
      : _phone == PhoneTransition.rise && !_expanded
      ? YiviMotion.page
      : FormSheetFrame.duration;

  @override
  Duration get reverseTransitionDuration => _platformPush
      ? super.reverseTransitionDuration
      : FormSheetFrame.reverseDuration;

  @override
  Widget buildContent(BuildContext context) {
    final child = _page.child;
    if (!isTabletWindow(context) || _page.mode == PresentationMode.window) {
      return child;
    }
    final palette = YiviPalette.of(context);
    final size = MediaQuery.sizeOf(context);
    // Placed in the safe area: clear of a notch, the Dynamic Island or a
    // side panel (an unfolded phone held sideways).
    final insets = MediaQuery.paddingOf(context);
    final safeWidth = size.width - insets.left - insets.right;

    if (_page.mode == PresentationMode.full) {
      // Wider than high the screen has the room to lay itself out
      // sideways: the whole window, insets and all. The same widgets either
      // way up, so turning the tablet keeps the screen's state.
      final whole = isWiderThanHigh(context);
      final width = whole
          ? size.width
          : readableColumnWidth.clamp(0.0, safeWidth);
      final media = MediaQuery.of(context);
      return ColoredBox(
        color: palette.background,
        child: Padding(
          padding: whole
              ? EdgeInsets.zero
              : EdgeInsets.only(left: insets.left, right: insets.right),
          child: Center(
            child: SizedBox(
              width: width,
              // The screen inside lays out for the column, not the window.
              child: MediaQuery(
                data: whole
                    ? media
                    : media.copyWith(
                        size: Size(width, size.height),
                        padding: insets.copyWith(left: 0, right: 0),
                        viewPadding: media.viewPadding.copyWith(
                          left: 0,
                          right: 0,
                        ),
                      ),
                child: child,
              ),
            ),
          ),
        ),
      );
    }

    // Where every sheet on a tablet sits ([showSheet] too); the screen
    // inside keeps the keyboard, so the sheet stays put.
    return Stack(
      children: [
        if (!_stacked)
          Positioned.fill(
            // Read after the sheet, as the way out of it.
            child: Semantics(
              container: true,
              sortKey: const OrdinalSortKey(1),
              label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
              onTap: () => Navigator.of(context).maybePop(),
              onDismiss: () => Navigator.of(context).maybePop(),
              child: GestureDetector(
                onTap: () => Navigator.of(context).maybePop(),
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        FormSheetFrame(
          builder: (context, place) => SizedBox.fromSize(
            size: place.size,
            child: Semantics(
              container: true,
              sortKey: const OrdinalSortKey(0),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(
                      Radius.circular(YiviCorners.sheet),
                    ),
                  ),
                  shadows: _stacked
                      ? null
                      : const [
                          BoxShadow(
                            color: Color(0x4D000000),
                            blurRadius: 80,
                            offset: Offset(0, 30),
                          ),
                        ],
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.all(
                    Radius.circular(YiviCorners.sheet),
                  ),
                  // The screen inside thinks it has the whole window: give it
                  // the sheet's size and no system insets.
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      size: place.size,
                      padding: EdgeInsets.zero,
                      viewPadding: EdgeInsets.zero,
                    ),
                    // A step over another one in the same sheet comes in and
                    // goes back inside the sheet's frame, and is swiped back
                    // as the pages of a sheet are.
                    child: _stacked
                        ? _StackedStep(
                            route: this,
                            curved: _curved,
                            child: BackDragDetector(
                              route: this,
                              enabled: () =>
                                  isCurrent &&
                                  !isFirst &&
                                  popDisposition == RoutePopDisposition.pop,
                              child: child,
                            ),
                          )
                        : child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = _curved;
    if (MediaQuery.disableAnimationsOf(context)) {
      return FadeTransition(opacity: animation, child: child);
    }

    if (isTabletWindow(context)) {
      if (_page.mode != PresentationMode.sheet) {
        return FadeTransition(opacity: curved, child: child);
      }
      // Moves inside the sheet's frame instead (see [_StackedStep]).
      if (_stacked) return child;
      // The dim fades in on its own; the sheet rises and settles.
      return Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: FadeTransition(
                opacity: animation,
                child: const ColoredBox(color: sheetDim),
              ),
            ),
          ),
          FormSheetFrame.transition(curved, child),
        ],
      );
    }

    return switch (_phone) {
      PhoneTransition.push => super.buildTransitions(
        context,
        animation,
        secondaryAnimation,
        child,
      ),
      PhoneTransition.rise => SlideTransition(
        position: Tween(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    };
  }

  @override
  String get debugLabel => "${super.debugLabel}(${_page.name})";
}

/// A sheet step over another one in the same frame on a tablet: it fades in
/// with a short slide from the side, and while a finger swipes it back it
/// follows the finger across the sheet's width (then its spring), with the
/// step under it in view.
class _StackedStep extends StatelessWidget {
  final PageRoute<dynamic> route;
  final Animation<double> curved;
  final Widget child;

  const _StackedStep({
    required this.route,
    required this.curved,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final animation = route.animation!;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // Rebuilt only when a swipe starts or ends; the transitions move the
    // step per frame.
    final navigator = route.navigator!;
    return ListenableBuilder(
      listenable: BackSwipe.linearListenable(navigator),
      child: child,
      // The same widgets in every case, only other animations: the page
      // inside (and the swipe that holds it) stays as it is when a swipe
      // starts.
      builder: (context, child) {
        final swiping = BackSwipe.linear(navigator);
        final (
          Animation<double> opacity,
          Animation<Offset> position,
        ) = swiping && route.isActive
            ? (
                kAlwaysCompleteAnimation,
                Tween(
                  begin: Offset(rtl ? -1 : 1, 0),
                  end: Offset.zero,
                ).animate(animation),
              )
            : MediaQuery.disableAnimationsOf(context)
            ? (animation, const AlwaysStoppedAnimation(Offset.zero))
            : (
                curved,
                Tween(
                  begin: Offset(rtl ? -0.06 : 0.06, 0),
                  end: Offset.zero,
                ).animate(curved),
              );
        return FadeTransition(
          opacity: opacity,
          child: SlideTransition(position: position, child: child),
        );
      },
    );
  }
}

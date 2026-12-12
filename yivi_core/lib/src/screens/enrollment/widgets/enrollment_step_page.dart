import "package:material_ui/material_ui.dart";

import "../../../theme/back_swipe_transitions.dart";
import "../../../theme/page_transitions.dart";

/// One step of the enrollment as a page of its own: it comes in on a shared
/// axis instead of the iOS push. Only the content changes. The old step
/// fades out moving 30 pt to the left, the new one fades in from 30 pt to
/// the right a moment later and eases into place, with no shadow and no
/// darkening. The bar and the buttons over the pages stay where they are.
/// Back is the mirror image, and the back swipe from anywhere on the page
/// drives it with the finger ([BackDragDetector]).
class EnrollmentStepPage extends Page<void> {
  final Widget child;

  const EnrollmentStepPage({super.key, required this.child});

  @override
  Route<void> createRoute(BuildContext context) => _StepRoute(this);
}

/// How long a step change takes: the old step out (the first 40 %), the new
/// one in from a little in (22 %) to the end.
const enrollmentStepDuration = Duration(milliseconds: 410);

/// The part of a change between enrollment pages in which the old page
/// goes: the new one comes after.
const enrollmentOldOut = Interval(0, 0.4);

/// A page of the enrollment as a route: opaque and kept under the next,
/// with no barrier, as long coming as going ([duration]); it shows [child].
abstract class EnrollmentRoute extends PageRoute<void> {
  EnrollmentRoute({required super.settings});

  /// How long it takes to come in, and to go.
  Duration get duration;

  /// The page.
  Widget get child;

  @override
  Duration get transitionDuration => duration;

  @override
  Duration get reverseTransitionDuration => duration;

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
  ) => child;
}

class _StepRoute extends EnrollmentRoute with ReduceMotionFade<void> {
  _StepRoute(EnrollmentStepPage page) : super(settings: page);

  @override
  Duration get duration => enrollmentStepDuration;

  @override
  Widget get child => (settings as EnrollmentStepPage).child;

  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) =>
      nextRoute is _StepRoute;

  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) =>
      previousRoute is _StepRoute;

  @override
  Widget buildMotion(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return BackDragDetector(
      route: this,
      child: SharedAxisTransition(
        animation: animation,
        covered: secondaryAnimation,
        incoming: const Interval(0.22, 1),
        outgoing: enrollmentOldOut,
        side: () => rtl ? -1 : 1,
        linear: BackSwipe.linear(navigator),
        child: child,
      ),
    );
  }
}

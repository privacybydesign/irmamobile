import "package:material_ui/material_ui.dart";

import "../../theme/yivi_motion.dart";
import "../../theme/yivi_palette.dart";
import "../surfaces/corner_badge.dart";

/// The green check on a received or shared card or pile, ringed in the page
/// colour: on the success screens and the done screen.
class ReceivedCheck extends StatelessWidget {
  final double size;

  const ReceivedCheck({super.key, this.size = 56});

  @override
  Widget build(BuildContext context) => CornerBadge(
    icon: Icons.check,
    fill: YiviPalette.of(context).successInk,
    size: size,
    iconSize: size * 0.54,
    ring: YiviPalette.of(context).background,
    ringWidth: 4,
  );
}

/// A [ReceivedCheck] popping on: from nothing past its size and back,
/// [after] it is first shown (once the cards have landed). Just there when
/// [after] is null, or with less motion.
class ReceivedCheckPop extends StatelessWidget {
  final Duration? after;
  final Widget child;

  const ReceivedCheckPop({super.key, required this.after, required this.child});

  /// How long the pop takes.
  static const duration = Duration(milliseconds: 320);

  /// The check's scale at [t] of the pop, 0..1.
  static double scaleAt(double t) => YiviMotion.overshoot.transform(t);

  @override
  Widget build(BuildContext context) {
    final after = this.after;
    if (after == null || MediaQuery.disableAnimationsOf(context)) return child;
    final total = after + duration;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      builder: (context, t, child) {
        final at =
            (t * total.inMicroseconds - after.inMicroseconds) /
            duration.inMicroseconds;
        return Transform.scale(
          scale: scaleAt(at.clamp(0.0, 1.0)),
          child: child,
        );
      },
      child: child,
    );
  }
}

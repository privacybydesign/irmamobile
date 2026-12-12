import "package:flutter/widgets.dart";

import "../theme/yivi_motion.dart";

/// Scrolls [position] to [to]: over [duration] on [curve], or at once when
/// the user asked for less motion ([YiviMotion.duration]).
void scrollToOrJump(
  BuildContext context,
  ScrollPosition position,
  double to, {
  required Duration duration,
  required Curve curve,
}) {
  final time = YiviMotion.duration(context, duration);
  if (time == Duration.zero) {
    position.jumpTo(to);
  } else {
    position.animateTo(to, duration: time, curve: curve);
  }
}

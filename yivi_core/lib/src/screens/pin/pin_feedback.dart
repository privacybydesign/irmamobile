import "package:flutter/foundation.dart";

import "../../models/authentication_events.dart";
import "../../util/haptics.dart";

/// When the block after the wrong PIN of [event] ends: its blocked
/// duration from now, plus [slack]; null when [blocked] says the PIN is not
/// blocked. Unlocking and changing the PIN each keep their own rule and
/// slack.
DateTime? pinBlockedUntil(
  AuthenticationFailedEvent event, {
  required bool Function(AuthenticationFailedEvent event) blocked,
  Duration slack = Duration.zero,
}) => blocked(event)
    ? DateTime.now().add(Duration(seconds: event.blockedDuration) + slack)
    : null;

/// The buzz for the answer to a PIN: success, or an error (wrong, blocked,
/// failed).
void pinResultHaptic(AuthenticationEvent event) =>
    event is AuthenticationSuccessEvent ? Haptics.success() : Haptics.error();

/// What a PIN pad is told after a try.
@immutable
class PinFeedback {
  const PinFeedback({
    this.clearCount = 0,
    this.wrong = false,
    this.left,
    this.blockedUntil,
    this.busy = false,
  });

  /// Goes up by one per wrong PIN, block or error: a change clears the pad.
  final int clearCount;

  /// The last PIN was wrong.
  final bool wrong;

  /// The tries left.
  final int? left;
  final DateTime? blockedUntil;

  /// The PIN is being checked.
  final bool busy;

  PinFeedback copyWith({bool? busy}) => PinFeedback(
    clearCount: clearCount,
    wrong: wrong,
    left: left,
    blockedUntil: blockedUntil,
    busy: busy ?? this.busy,
  );
}

import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../../models/authentication_events.dart";
import "../../../models/session.dart";
import "../../../providers/irma_repository_provider.dart";
import "../../../util/haptics.dart";
import "../pin_feedback.dart";

/// App-unlock authentication state. Replaces the old `PinBloc`: a single
/// [Notifier] holds the auth state, [unlock] talks to the keyshare server,
/// and the blocked countdown lives in pinCountdownProvider instead of a
/// manual `CountdownTimer` + `BehaviorSubject`.
@immutable
class PinUnlockState {
  final bool authenticated;
  final bool authenticateInProgress;
  final bool pinInvalid;
  final DateTime? blockedUntil;
  final int? remainingAttempts;
  final SessionError? error;

  /// One more with every wrong PIN and every error: the pad starts empty
  /// again (also under the error's screen, so it is empty on the way back).
  final int clearCount;

  const PinUnlockState({
    this.authenticated = false,
    this.authenticateInProgress = false,
    this.pinInvalid = false,
    this.blockedUntil,
    this.remainingAttempts,
    this.error,
    this.clearCount = 0,
  });

  /// What the pad shows of this.
  PinFeedback get feedback => PinFeedback(
    clearCount: clearCount,
    wrong: pinInvalid,
    left: remainingAttempts,
    blockedUntil: blockedUntil,
    busy: authenticateInProgress,
  );
}

class PinUnlockNotifier extends Notifier<PinUnlockState> {
  @override
  PinUnlockState build() {
    final lock = ref.watch(appLockProvider);

    // Reset to a clean locked state whenever irmago reports the app locked,
    // but keep any active server-side block (so locking can't race the
    // blockedUntil seed below into clearing a real block).
    final sub = lock.locked.listen((locked) {
      if (locked) {
        state = PinUnlockState(
          blockedUntil: state.blockedUntil,
          clearCount: state.clearCount,
        );
      }
    });
    ref.onDispose(sub.cancel);

    // Every block the app is locked with reaches the pad, also one that
    // comes while this provider already lives (the change-PIN lockout).
    // A cancel-on-dispose subscription, not a fire-and-forget `.first`:
    // blockedUntil is an unseeded subject that may never emit, and a pending
    // `.first` throws "Bad state: No element" when the repo closes.
    final blockSub = lock.blockedUntil.listen((blockedUntil) {
      if (blockedUntil != null && blockedUntil != state.blockedUntil) {
        state = PinUnlockState(
          blockedUntil: blockedUntil,
          clearCount: state.clearCount,
        );
      }
    });
    ref.onDispose(blockSub.cancel);

    // A block already in force is known from the first frame on, before
    // the stream above delivers it: the lock screen must not scan then.
    return PinUnlockState(blockedUntil: lock.blockedNow);
  }

  Future<void> unlock(String pin) async {
    if (state.authenticateInProgress) return;
    final lock = ref.read(appLockProvider);

    final clearCount = state.clearCount;
    state = PinUnlockState(
      authenticateInProgress: true,
      clearCount: clearCount,
    );

    final event = await lock.unlock(pin);
    state = switch (event) {
      AuthenticationSuccessEvent() => PinUnlockState(
        authenticated: true,
        clearCount: clearCount,
      ),
      // To have some timing slack we add some time to the blocked duration.
      AuthenticationFailedEvent(
        :final remainingAttempts,
        :final blockedDuration,
      )
          when blockedDuration > 0 =>
        PinUnlockState(
          pinInvalid: true,
          remainingAttempts: remainingAttempts,
          blockedUntil: DateTime.now().add(
            Duration(seconds: blockedDuration + 5),
          ),
          clearCount: clearCount + 1,
        ),
      AuthenticationFailedEvent(:final remainingAttempts) => PinUnlockState(
        pinInvalid: true,
        remainingAttempts: remainingAttempts,
        clearCount: clearCount + 1,
      ),
      AuthenticationErrorEvent(:final error) => PinUnlockState(
        error: error,
        clearCount: clearCount + 1,
      ),
      _ => throw Exception("Unexpected subtype of AuthenticationResult"),
    };
    // Here, where the answer arrives: a pad shown twice (the lock screen
    // under the scanner sheet) buzzes once.
    if (state.authenticated) {
      Haptics.success();
    } else {
      Haptics.error();
    }
  }
}

final pinUnlockProvider = NotifierProvider<PinUnlockNotifier, PinUnlockState>(
  PinUnlockNotifier.new,
);

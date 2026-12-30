import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../data/idle_lock.dart";
import "../models/enrollment_status.dart";
import "../models/update_schemes_event.dart";
import "../platform/privacy_screen.dart";
import "../util/card_movement.dart";
import "irma_repository_provider.dart";
import "preferences_provider.dart";

// What the app does by itself, outside any screen. Each provider is switched
// on by one `ref.watch` in the app's build, and undoes itself on dispose.

/// How often the schemes are updated, at the most.
const _schemeUpdateInterval = Duration(hours: 3);

/// Updates the schemes when the last update is more than
/// [_schemeUpdateInterval] ago: at the start, and again on every return
/// to the app.
final schemeUpdateProvider = Provider<void>((ref) {
  final repo = ref.watch(irmaRepositoryProvider);
  final prefs = ref.watch(preferencesProvider);

  Future<void> update() async {
    final lastSchemeUpdate = await prefs.lastSchemeUpdate.stream.first;
    if (DateTime.now().difference(lastSchemeUpdate) > _schemeUpdateInterval) {
      prefs.lastSchemeUpdate.set(DateTime.now());
      repo.bridgedDispatch(UpdateSchemesEvent());
    }
  }

  update();
  final listener = AppLifecycleListener(
    onStateChange: (state) {
      if (state == AppLifecycleState.resumed) update();
    },
  );
  ref.onDispose(listener.dispose);
});

/// Tells irmago each time the app returns to the foreground: time passed
/// while nothing ran, so a card may have become expiring soon or expired.
/// irmago looks once by itself at the start.
final appResumedProvider = Provider<void>((ref) {
  final repo = ref.watch(irmaRepositoryProvider);
  final listener = AppLifecycleListener(
    onStateChange: (state) {
      if (state == AppLifecycleState.resumed) repo.appResumed();
    },
  );
  ref.onDispose(listener.dispose);
});

/// Keeps [CardMovement.off] in step with the "Card movement" setting.
final cardMovementEffectProvider = Provider<void>((ref) {
  final subscription = ref
      .watch(preferencesProvider)
      .cardMovement
      .stream
      .listen((on) => CardMovement.off.value = !on);
  ref.onDispose(subscription.cancel);
});

/// The privacy screen (no screenshots or recordings, a blur as soon as the
/// app is no longer active) follows the screenshot preference. The app is
/// covered in the background whatever it says, see [PrivacyScreen.reveal].
final privacyScreenProvider = Provider<void>((ref) {
  final subscription = ref
      .watch(preferencesProvider)
      .screenshotsEnabled
      .stream
      .listen((enabled) async {
        if (enabled) {
          await PrivacyScreen.disablePrivacyScreen();
        } else {
          await PrivacyScreen.enablePrivacyScreen();
        }
      });
  ref.onDispose(subscription.cancel);
});

/// How long the app may be left alone, in the background or open, before it
/// locks.
const _idleLockAfter = Duration(minutes: 5);

/// How long the app may stay in the background before it locks.
/// Integration tests make it short.
final idleLockThresholdProvider = Provider<Duration>((ref) => _idleLockAfter);

/// How long the app may stay open and untouched before it locks.
final foregroundIdleLockThresholdProvider = Provider<Duration>(
  (ref) => _idleLockAfter,
);

/// Locks the app when it was left alone (see [IdleLock]). The lock overlay
/// follows the lock; no navigation is needed here. Use of the app reaches it
/// through [IdleLock.noteUse], from an [IdleUseListener] around the app.
final idleLockProvider = Provider<IdleLock>((ref) {
  final repo = ref.watch(irmaRepositoryProvider);
  final lock = ref.watch(appLockProvider);

  /// Only a wallet that exists and is open can be locked. Decided from what is
  /// known right now, without an await: on the way back from the background
  /// the lock has to be in the first frame that is drawn.
  void lockIfOpen() {
    if (repo.enrollmentStatus != EnrollmentStatus.enrolled) return;
    if (lock.isLocked) return;
    lock.lock();
  }

  final idle = IdleLock(
    background: ref.watch(idleLockThresholdProvider),
    foreground: ref.watch(foregroundIdleLockThresholdProvider),
    lock: lockIfOpen,
    reveal: PrivacyScreen.reveal,
  );
  ref.onDispose(idle.dispose);
  return idle;
});

/// Once unenrolled, the name-changed notice is switched off for good: it is
/// meant for those who used the app under its old name.
final nameChangedResetProvider = Provider<void>((ref) {
  final repo = ref.watch(irmaRepositoryProvider);
  final prefs = ref.watch(preferencesProvider);
  if (!prefs.showNameChangedNotification.value) return;
  StreamSubscription<EnrollmentStatus>? subscription;
  subscription = repo.getEnrollmentStatus().listen((status) {
    if (status == EnrollmentStatus.unenrolled) {
      prefs.showNameChangedNotification.set(false);
      subscription?.cancel();
    }
  });
  ref.onDispose(() => subscription?.cancel());
});

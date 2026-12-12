import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:local_auth/local_auth.dart";

import "../../../platform/privacy_screen.dart";
import "../../../providers/irma_repository_provider.dart";
import "../../../providers/preferences_provider.dart";
import "pin_countdown_provider.dart";
import "pin_unlock_provider.dart";

/// The local_auth entry point, behind a provider so tests can override it.
final localAuthProvider = Provider<LocalAuthentication>(
  (ref) => LocalAuthentication(),
);

/// Whether this device supports biometrics AND has at least one enrolled.
/// Any failure (unsupported, none enrolled, OS denies, plugin missing) maps to
/// `false` — the UI then hides the biometric button and Settings toggle and
/// the app falls back to PIN unlock.
final biometricAvailableProvider = FutureProvider<bool>((ref) async {
  final auth = ref.watch(localAuthProvider);
  try {
    if (!await auth.isDeviceSupported()) return false;
    final canCheck = await auth.canCheckBiometrics;
    final enrolled = await auth.getAvailableBiometrics();
    return canCheck && enrolled.isNotEmpty;
  } catch (_) {
    return false;
  }
});

/// The device's primary enrolled biometric type — face for Face ID / face
/// unlock, fingerprint for Touch ID and fingerprint sensors, null if none or
/// only Android's generic strong/weak (where the OS hides the sensor). The UI
/// maps this to an icon. Differs per platform for free — iOS reports `face`
/// for Face ID and `fingerprint` for Touch ID.
final biometricTypeProvider = FutureProvider<BiometricType?>((ref) async {
  final auth = ref.watch(localAuthProvider);
  try {
    final enrolled = await auth.getAvailableBiometrics();
    if (enrolled.contains(BiometricType.face)) return BiometricType.face;
    if (enrolled.contains(BiometricType.fingerprint)) {
      return BiometricType.fingerprint;
    }
  } catch (_) {}
  return null;
});

/// Biometric actions. A successful prompt only flips the local `appLocked`
/// flag via [AppLock.unlockLocally] — it never authenticates against
/// the keyshare server, so the first session afterwards still requires the
/// PIN. (Storing the PIN for a biometric-gated keyshare unlock is deliberately
/// not done.)
class BiometricService {
  BiometricService(this._ref);
  final Ref _ref;

  /// Shows the OS biometric prompt and returns whether it succeeded. No side
  /// effects — used to confirm the user can authenticate before persisting
  /// `enabled = true` (enrollment, the opt-in dialog, the Settings toggle).
  /// [localizedReason] is shown in the OS prompt.
  Future<bool> authenticate({required String localizedReason}) async {
    final auth = _ref.read(localAuthProvider);
    // The OS biometric prompt makes the app resign-active. On iOS that fires
    // the privacy-screen blur, which then covers the whole screen for the full
    // duration of the Face ID scan (it's only removed once the app becomes
    // active again) — making Face ID look slow behind a lingering blur. Hold
    // the privacy screen back for the prompt; leaving the app while it is up
    // still blurs. See PrivacyScreenPlugin.swift.
    // The try wraps the suspension too, not just the prompt: suspendDuring makes
    // its own channel calls, and a throw from those must not escape a method
    // whose contract is to report success as a bool.
    try {
      return await PrivacyScreen.suspendDuring(
        () => auth.authenticate(
          localizedReason: localizedReason,
          biometricOnly: true,
          persistAcrossBackgrounding: true, // was stickyAuth in local_auth <3
        ),
      );
    } catch (_) {
      return false;
    }
  }

  /// Lock-screen biometric button: authenticate and, on success, unlock the
  /// app shell locally (no keyshare — sessions still require the PIN).
  /// While wrong PINs block an unlock nothing happens: no prompt, no unlock.
  Future<bool> authenticateAndUnlock({required String localizedReason}) async {
    if (_blocked()) return false;
    final didAuthenticate = await authenticate(
      localizedReason: localizedReason,
    );
    if (didAuthenticate) {
      final repo = _ref.read(irmaRepositoryProvider);
      // A block that arrived while the prompt was up (the change-PIN
      // lockout) still wins: biometric must not skip it.
      if (_blocked()) return didAuthenticate;
      // Backstop invariant: a biometric unlock must never dismiss a lock screen
      // that has a session pending OR in flight. Either a pointer arrived while
      // the OS prompt was up, or a link that opened the app while it was
      // unlocked-in-background already started a session before the resume
      // idle-lock re-locked. In both cases leave the app locked; only a PIN
      // admits the session (biometric doesn't refresh the keyshare token the
      // idle-lock cleared).
      if (repo.pendingPointers.current != null ||
          repo.sessions.hasInFlightSession) {
        return didAuthenticate;
      }
      _ref.read(appLockProvider).unlockLocally();
    }
    return didAuthenticate;
  }

  /// Whether wrong PINs block an unlock: one the app was locked with, or one
  /// the lock screen's own PIN pad just got.
  bool _blocked() {
    if (_ref.read(appLockProvider).isBlocked) return true;
    return pinBlockedAt(_ref.read(pinUnlockProvider).blockedUntil);
  }

  /// The translation key of the [localizedReason] when turning biometric
  /// unlock on ([confirmAndEnable]): from the opt-in prompt and from the
  /// enrollment's Face ID step.
  static const confirmReasonKey = "pin.biometric_confirm_reason";

  /// Turns biometric unlock on once the user confirmed it with a biometric
  /// check ([localizedReason]); true when that succeeded. Either way the
  /// opt-in question is answered for now; only a success stops it coming
  /// back at a later lock.
  Future<bool> confirmAndEnable({required String localizedReason}) async {
    final ok = await authenticate(localizedReason: localizedReason);
    if (ok) {
      // In the background (the preference's in-memory value updates at
      // once): the caller moves on without waiting for the disk.
      unawaited(setEnabled(true));
      unawaited(dismissPrompt());
    }
    return ok;
  }

  Future<void> setEnabled(bool value) =>
      _ref.read(preferencesProvider).biometricEnabled.set(value);

  Future<void> dismissPrompt() =>
      _ref.read(preferencesProvider).biometricPromptDismissed.set(true);
}

final biometricServiceProvider = Provider<BiometricService>(
  BiometricService.new,
);

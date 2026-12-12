import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../models/session.dart";
import "../../providers/has_in_flight_session_provider.dart";
import "../../providers/irma_repository_provider.dart";
import "../../providers/pending_pointer_provider.dart";
import "../../providers/preferences_provider.dart";
import "../../providers/startup_url_resolved_provider.dart";
import "../../providers/waiting_request_provider.dart";
import "../../theme/yivi_palette.dart";
import "../../util/after_frame.dart";
import "../../util/i18n.dart";
import "../../widgets/bars/app_bar.dart";
import "../../widgets/buttons/close_button.dart";
import "../error/session_error_screen.dart";
import "pin_entry.dart";
import "providers/biometric_provider.dart";
import "providers/pin_countdown_provider.dart";
import "providers/pin_unlock_provider.dart";
import "widgets/biometric_glyph.dart";
import "widgets/waiting_request_announcement.dart";
import "yivi_pin_screen.dart";

class PinScreen extends ConsumerStatefulWidget {
  final Function() onAuthenticated;
  final Widget? leading;

  /// Optional override for the "Forgot PIN?" link. The default uses
  /// `context.pushResetPinScreen()`, which goes via GoRouter. Hosts
  /// that mount `PinScreen` outside the GoRouter scope (e.g. the
  /// `LockGate` overlay's local Navigator) should pass a callback
  /// that navigates through the GoRouter instance directly.
  final void Function()? onForgotPin;

  const PinScreen({
    super.key,
    required this.onAuthenticated,
    this.leading,
    this.onForgotPin,
  });

  @override
  ConsumerState<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends ConsumerState<PinScreen>
    with WidgetsBindingObserver {
  // Bumped on a wrong/blocked attempt to remount YiviPinScreen with an empty
  // buffer — clears the entered digits and their dots. Same pattern as
  // SessionPinEntryScreen.

  // "Scan on launch": guards the one auto-fire of the biometric prompt per
  // foreground. Set true once fired; stays true after a cancel/fail so we don't
  // re-prompt in a loop within the same foreground. Re-armed (set false) when
  // the app is backgrounded (see [didChangeAppLifecycleState]) so re-opening
  // the app scans again, and reset for free whenever LockGate remounts a fresh
  // PinScreen on a new lock appearance.
  bool _autoTriggered = false;

  // True while a biometric prompt is on screen. On some platforms the prompt
  // itself backgrounds the app; this stops the lifecycle re-arm below from
  // firing a second scan while one is already running (which would loop on
  // cancel).
  bool _scanInProgress = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    // Re-arm on a real backgrounding (`paused`) — not the transient `inactive`
    // the biometric prompt causes, and not while a scan is already running.
    // On `resumed`, rebuild so the auto-trigger guard in build() re-evaluates
    // and fires the scan for the re-opened app.
    if (state == AppLifecycleState.paused && !_scanInProgress) {
      _autoTriggered = false;
      // A re-open is fresh intent to use the app, so drop the logout
      // suppression too: it only covers the lock screen shown directly after an
      // explicit logout, not a later re-open. No-op if already consumed.
      ref.read(appLockProvider).consumeLogoutAutoScanSuppressed();
    } else if (state == AppLifecycleState.resumed) {
      setState(() {});
    }
  }

  void _goToSessionErrorScreen(SessionError? error) {
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => SessionErrorScreen(
          error: error,
          onTapClose: Navigator.of(context).pop,
        ),
      ),
    );
  }

  void _handleStateChange(PinUnlockState state) {
    if (state.authenticated) {
      widget.onAuthenticated();
      return;
    }
    // A wrong PIN or a block is said on the pad itself (PinEntry); an
    // error has a screen of its own.
    if (!state.pinInvalid && state.error != null) {
      _goToSessionErrorScreen(state.error);
    }
  }

  Future<void> _biometricUnlock() async {
    final reason = context.tr("pin.biometric_reason");
    // On success the service flips appLocked locally (no keyshare), which
    // drops the lock overlay; sessions still require the PIN.
    _scanInProgress = true;
    try {
      await ref
          .read(biometricServiceProvider)
          .authenticateAndUnlock(localizedReason: reason);
    } finally {
      _scanInProgress = false;
    }
  }

  // Cancel a waiting session from the lock screen: confirm, then clear the
  // queued pointer AND dismiss any in-flight session behind the lock (one a link
  // kicked off before the app idle-locked, at any non-terminal status — not just
  // requestPermission). Both revert the screen to normal unlock — biometric
  // reappears once no session is in flight.
  Future<void> _confirmCancelPending(BuildContext context) async {
    final confirmed = await confirmStopWaitingRequest(
      context,
      ref.read(waitingRequestProvider).value,
    );
    if (confirmed && mounted) {
      ref.read(pendingPointerQueueProvider).clear();
      ref.read(sessionRepositoryProvider).dismissAllInFlightSessions();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PinUnlockState>(
      pinUnlockProvider,
      (_, next) => _handleStateChange(next),
    );

    final state = ref.watch(pinUnlockProvider);

    // Hide pin screen once authenticated.
    if (state.authenticated) return Container();

    final blockedUntil = ref.watch(
      pinUnlockProvider.select((s) => s.blockedUntil),
    );
    final blockedFor = ref.watch(pinCountdownProvider(blockedUntil)).value;
    // Until the countdown's first tick (the first frame), the block time
    // itself says whether it holds: the auto-scan must not fire then.
    final blocked = blockedFor != null
        ? blockedFor.inSeconds > 0
        : blockedUntil != null && DateTime.now().isBefore(blockedUntil);

    final biometricAvailable =
        ref.watch(biometricAvailableProvider).value ?? false;
    final biometricEnabled = ref.watch(biometricEnabledProvider);
    // Hide biometric when a session is pending: biometric unlock doesn't refresh
    // the keyshare token, so the session would still demand the PIN — a second
    // prompt. Entering the PIN here refreshes the token and the session proceeds.
    final hasPendingSession = ref.watch(pendingPointerProvider) != null;
    // Also hide it while a session is in flight. If the app was unlocked when it
    // went to the background, a link arriving then starts the session
    // immediately (clearing the pending pointer) before the resume idle-lock
    // re-locks — so `hasPendingSession` is already false by the time this lock
    // screen builds. That in-flight session needs the keyshare token, which the
    // idle-lock cleared, so it must be admitted by PIN, not biometric (#654).
    final hasInFlightSession = ref.watch(hasInFlightSessionProvider);
    // A pending pointer or an in-flight session both mean "a session is waiting
    // behind this lock" — used to hide biometric and to show the ✕ that cancels
    // it and returns to the normal unlock screen.
    final hasSession = hasPendingSession || hasInFlightSession;
    // Hold biometric back until native has acknowledged the launch handshake.
    // On a cold start opened by a universal link, the session pointer is queued
    // just before this flips true, so by the time biometric is allowed
    // `hasPendingSession` already reflects it and hides biometric. Without this
    // gate the biometric auto-scan could win the race and unlock the app before
    // the pointer arrived, letting a link session ride in on a biometric-only
    // unlock (issue #644). Once resolved it stays true, so later idle-locks
    // auto-scan normally.
    final startupUrlResolved = ref.watch(startupUrlResolvedProvider);
    // Hide biometric while blocked — otherwise it would bypass the temporary
    // lockout that the wrong-PIN rate limiter just imposed.
    final showBiometric =
        biometricAvailable &&
        biometricEnabled &&
        !blocked &&
        !hasSession &&
        startupUrlResolved;
    final biometricType = ref.watch(biometricTypeProvider).value;

    // "Scan on launch": fire the biometric prompt automatically the first time
    // the lock screen is shown with biometric allowed. `.value ?? false` means
    // it waits for the providers to resolve on cold start rather than firing
    // early. Reuses `showBiometric`, so blocked/pending-session/unavailable and
    // the unresolved-launch-URL window are already excluded. On cancel/fail
    // nothing happens and `_autoTriggered` stays true — the user falls back to
    // the PIN pad or the manual button.
    final biometricImmediate = ref.watch(biometricImmediateProvider);
    //
    // Only once the app is active: the lock screen is already built on the
    // first step back from the background, before the app can be seen, and a
    // prompt raised then would come up over the cover that still hides the
    // app. `resumed` rebuilds this (see [didChangeAppLifecycleState]). Not
    // known (null) is a start of the app, which is active.
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final active = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    if (showBiometric && biometricImmediate && !_autoTriggered && active) {
      _autoTriggered = true;
      final lock = ref.read(appLockProvider);
      afterFrame(() {
        // Skip the auto-scan if this lock followed an explicit logout; the
        // one-shot flag is consumed so a later idle-lock auto-scans normally.
        if (lock.consumeLogoutAutoScanSuppressed()) return;
        _biometricUnlock();
      });
    }

    // A request waits behind the lock: who it is from and what they want
    // take the logo's place, and the heading says what the PIN is for.
    final waiting = hasSession ? ref.watch(waitingRequestProvider).value : null;

    return YiviPinScaffold(
      appBar: YiviAppBar(
        titleString: "",
        // Hide the leading button (the lock screen's QR scanner) while a session
        // is waiting — pending or in flight — scanning another is pointless; the
        // user should just enter their PIN.
        leading: hasSession ? null : widget.leading,
        // When a session is waiting, offer a trailing ✕ to cancel it and return
        // to the normal unlock screen.
        // PopScope here if hardware-back parity is ever requested.
        actions: hasSession
            ? [YiviCloseButton(onTap: () => _confirmCancelPending(context))]
            : const [],
      ),
      // Only the spinner while the PIN is being verified.
      body: PinEntry(
        mode: UnlockEntry(
          waiting: waiting,
          onBiometricUnlock: showBiometric ? _biometricUnlock : null,
          biometricGlyph: showBiometric
              // Tinted as the keypad's delete key.
              ? BiometricGlyph(
                  type: biometricType,
                  color: YiviPalette.of(context).isDark
                      ? YiviPalette.of(context).heading
                      : YiviPalette.of(context).text,
                )
              : null,
        ),
        feedback: state.feedback,
        onSubmit: ref.read(pinUnlockProvider.notifier).unlock,
        onForgotPin: widget.onForgotPin,
      ),
    );
  }
}

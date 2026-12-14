import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";

import "../../../routing.dart";
import "../../providers/app_locked_provider.dart";
import "../../providers/preferences_provider.dart";
import "../../providers/store_review_provider.dart";
import "../../routing/route_paths.dart";
import "../../util/after_frame.dart";
import "../../util/rebuild_when_safe.dart";
import "../../widgets/flight/flight.dart";
import "../data/wallet/issuance_flight.dart";
import "store_review_gate_dialog.dart";

/// Watches for the moment the user is back on an idle home screen with enough
/// successful sessions behind them, then shows the sentiment gate once. Sits in
/// `MaterialApp.router`'s builder next to [LockGate] and, like it, listens to
/// the router ([routerProvider]) so it re-checks on every navigation. Does
/// nothing when no store-review service is injected (the F-Droid build).
class StoreReviewGate extends ConsumerStatefulWidget {
  final Widget child;
  const StoreReviewGate({super.key, required this.child});

  @override
  ConsumerState<StoreReviewGate> createState() => _StoreReviewGateState();
}

class _StoreReviewGateState extends ConsumerState<StoreReviewGate>
    with RebuildWhenSafe {
  // Guards against scheduling a second attempt while one is already in flight
  // (the async availability check and the dialog span multiple frames).
  bool _asking = false;

  late final GoRouter _router = ref.read(routerProvider);

  @override
  void initState() {
    super.initState();
    _router.routerDelegate.addListener(rebuildWhenSafe);
    IssuanceFlight.state.addListener(rebuildWhenSafe);
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(rebuildWhenSafe);
    IssuanceFlight.state.removeListener(rebuildWhenSafe);
    super.dispose();
  }

  /// Home is idle: on the home route, unlocked, and no card on its way in
  /// (the issuance success flight lands on home, so the route alone says
  /// nothing about it).
  bool get _idleHome =>
      mounted &&
      !ref.read(appLockedProvider) &&
      _router.routerDelegate.currentConfiguration.uri.path == RoutePaths.home &&
      IssuanceFlight.state.value == null &&
      !Flight.isFlying;

  /// How long home stays idle before the prompt: past a landing card and
  /// the data tab settling under it.
  static const _settle = Duration(milliseconds: 1500);

  Future<void> _maybeAsk() async {
    if (_asking) return;
    final service = ref.read(storeReviewServiceProvider);
    if (service == null) return;

    final prefs = ref.read(preferencesProvider);
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!shouldAskForReview(
      done: prefs.reviewDone.value,
      timesAsked: prefs.reviewTimesAsked.value,
      successCount: prefs.reviewSuccessCount.value,
      lastAskEpochMs: prefs.reviewLastAskEpochMs.value,
      nowEpochMs: now,
    )) {
      return;
    }

    _asking = true;
    // Wait until home has been idle for [_settle]: a card flying in starts
    // the wait over; leaving home (a new session, locking) puts the prompt
    // off to the next return.
    var idleFor = Duration.zero;
    const step = Duration(milliseconds: 250);
    while (idleFor < _settle) {
      await Future<void>.delayed(step);
      if (!mounted ||
          ref.read(appLockedProvider) ||
          _router.routerDelegate.currentConfiguration.uri.path !=
              RoutePaths.home) {
        _asking = false;
        return;
      }
      idleFor = _idleHome ? idleFor + step : Duration.zero;
    }
    // Skip entirely when the native review API can't be shown (e.g. Android
    // without Play services) rather than popping a gate that leads nowhere.
    final available = await service.isAvailable();
    if (!available || !_idleHome) {
      _asking = false;
      return;
    }

    // Record the ask before showing so a dismiss (tap-outside/back) still
    // counts towards the at-most-two-asks rule.
    await prefs.recordReviewAsked(nowEpochMs: now);

    final ctx = rootNavigatorKey.currentContext;
    if (ctx != null && ctx.mounted) {
      await showStoreReviewGateDialog(ctx);
    }
    _asking = false;
  }

  @override
  Widget build(BuildContext context) {
    // The threshold is always crossed mid-session (off /home); the router
    // listener re-runs this build on the return navigation to /home, which is
    // where the prompt is meant to appear anyway.
    final locked = ref.watch(appLockedProvider);

    // The only route on which the review prompt may appear: the idle home
    // screen. An exact match means nothing is stacked above the dashboard
    // (a session, the success screen, a sub-page), so the prompt never lands
    // mid-flow. A card still flying in is waited out in [_maybeAsk].
    final path = _router.routerDelegate.currentConfiguration.uri.path;
    if (!locked && path == RoutePaths.home) {
      afterFrame(() => _maybeAsk());
    }

    return widget.child;
  }
}

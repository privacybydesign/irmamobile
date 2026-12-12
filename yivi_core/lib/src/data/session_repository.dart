import "dart:collection";

import "package:flutter/foundation.dart";
import "package:rxdart/rxdart.dart";

import "../models/event.dart";
import "../models/session.dart";
import "../models/session_events.dart";
import "../models/session_state.dart";
import "../models/session_user_interaction.dart";
import "irma_preferences.dart";
import "recent_session_parties.dart";

/// SessionRepository manages session states, and sends what the user does
/// in a session to the bridge.
///
/// It listens for [SessionStateEvent]s and:
/// - Stores the latest [SessionState] per session ID
/// - Emits new session IDs on [newSessionIds] when a previously unseen session appears
/// - Provides per-session state streams via [getSessionState]
class SessionRepository {
  /// Sends an event to the bridge and to the app's own listeners.
  final void Function(BridgeEvent event) _dispatch;
  final IrmaPreferences _preferences;

  final _states =
      BehaviorSubject<UnmodifiableMapView<int, SessionState>>.seeded(
        UnmodifiableMapView({}),
      );

  /// Emits session IDs the first time a [SessionStateEvent] is received for them.
  final _newSessionIdsSubject = PublishSubject<int>();

  /// Session IDs whose last user interaction has been dispatched to Go but
  /// for which no follow-up [SessionStateEvent] has yet arrived.
  final _awaitingInteraction = BehaviorSubject<Set<int>>.seeded({});

  /// Session IDs that have been started ([NewSessionEvent]) but have not yet
  /// reached a terminal status. Tracked from the *start* — not the first
  /// `requestPermission` state, which only arrives after a Go round-trip — so
  /// the lock screen can withhold biometric the instant a link starts a session,
  /// before Go replies (issue #654). See [hasInFlightSessionStream].
  final _inFlightSessionIds = BehaviorSubject<Set<int>>.seeded({});

  /// Who recent sessions were with, finished or not. See
  /// [RecentSessionParties].
  final recentParties = RecentSessionParties();

  SessionRepository({
    required Stream<Event> eventStream,
    required void Function(BridgeEvent event) dispatch,
    required IrmaPreferences preferences,
  }) : _dispatch = dispatch,
       _preferences = preferences {
    eventStream.listen(_handleEvent);
  }

  // Resets to 0 on Flutter hot-restart while Go still holds prior ids.
  // `sessionManager.NewSession` evicts the old entry but its goroutines may
  // linger until they observe the eviction. Dev-only nuisance, not a
  // production concern (production app starts from a clean Go state too).
  int _nextSessionId = 0;

  /// Allocates a session id for an outgoing [NewSessionEvent]. Dart owns id
  /// allocation so [SessionScreen] can be pushed synchronously, before Go has
  /// emitted the first session state.
  int _allocateSessionId() => ++_nextSessionId;

  /// Starts a session for [pointer]: allocates its id and asks Go for it
  /// with a [NewSessionEvent]. Returns the id.
  int startSession(SessionPointer pointer) {
    final sessionId = _allocateSessionId();
    _dispatch(NewSessionEvent(sessionId: sessionId, request: pointer));
    return sessionId;
  }

  /// Stops session [sessionId].
  void dismissSession(int sessionId) =>
      _dispatch(SessionUserInteractionEvent.dismiss(sessionId: sessionId));

  /// Goes on with session [sessionId] with the PIN the user entered.
  void enterSessionPin(int sessionId, String pin) => _dispatch(
    SessionUserInteractionEvent.pin(
      sessionId: sessionId,
      pin: pin,
      proceed: true,
    ),
  );

  /// Says yes to session [sessionId], sharing [choices]: one per choice of
  /// its disclosure plan (none when it has no plan or no choices).
  void grantSession(
    int sessionId, [
    List<ChoiceSelection> choices = const [],
  ]) => _dispatch(
    SessionUserInteractionEvent.permission(
      sessionId: sessionId,
      granted: true,
      choices: choices,
    ),
  );

  /// Starts the follow-up request of session [sessionId], which succeeded
  /// with [SessionState.nextSessionPending].
  void continueNextSession(int sessionId) => _dispatch(
    SessionUserInteractionEvent.continueNextSession(sessionId: sessionId),
  );

  /// Says yes to the offer of session [sessionId], with the
  /// [transactionCode] the issuer asked for.
  void grantPreAuthorizedCode(int sessionId, String? transactionCode) =>
      _dispatch(
        SessionUserInteractionEvent.preAuthorizedCodePermission(
          sessionId: sessionId,
          transactionCode: transactionCode,
          proceed: true,
        ),
      );

  /// Hands the issuer login's callback [url] (OpenID4VCI's authorization
  /// code) to the session that started the login. Only its `state` is read
  /// here, to find the session; Go reads the rest, also an OAuth error
  /// (`?state=X&error=access_denied`, without a `code`), so the URL goes on
  /// even when it carries a failure. Throws a [MissingPointer] without a
  /// `state` or a session for it.
  void answerAuthCallback(String url) {
    final state = Uri.parse(url).queryParameters["state"];
    if (state == null) {
      throw MissingPointer(
        details:
            'expected "state" to be present in query parameters, but wasn\'t',
      );
    }

    final session = _sessionStateByOpenID4VCIState(state);
    if (session == null) {
      throw MissingPointer(
        details: 'No session found for state value "$state"',
      );
    }

    _dispatch(
      SessionUserInteractionEvent.authCallback(
        sessionId: session.id,
        callbackUrl: url,
        proceed: true,
      ),
    );
  }

  /// Dismisses all sessions that are currently in the requestPermission state.
  @visibleForTesting
  void dismissAllActiveSessions() {
    for (final sessionId in _activeSessionIds()) {
      dismissSession(sessionId);
    }
  }

  /// Dismisses every in-flight session (started, not yet terminal). Unlike
  /// [dismissAllActiveSessions] this also covers a session that has not yet
  /// reached `requestPermission`, so the lock-screen ✕ cancels exactly the set
  /// that [hasInFlightSession] hides biometric for.
  void dismissAllInFlightSessions() {
    for (final sessionId in inFlightSessionIds) {
      dismissSession(sessionId);
    }
  }

  void _handleEvent(Event event) {
    if (event is SessionStateEvent) {
      _handleSessionStateEvent(event);
    } else if (event is NewSessionEvent) {
      recentParties.start(event.sessionId, event.request.u);
      // Mark the session in flight from its start, so the lock screen can
      // withhold biometric before Go replies (see [_inFlightSessionIds]).
      _inFlightSessionIds.add(
        Set<int>.from(_inFlightSessionIds.value)..add(event.sessionId),
      );
    } else if (event is SessionUserInteractionEvent &&
        event.type != UserInteractionType.dismiss) {
      _markAwaitingInteraction(event.sessionId);
    }
  }

  void _handleSessionStateEvent(SessionStateEvent event) {
    final state = event.sessionState;
    final prevStates = _states.value;
    final isNew = !prevStates.containsKey(state.id);

    recentParties.record(
      state.id,
      state.requestor,
      completed: state.status == SessionStatus.success,
    );

    // Count a session exactly once, on its transition into success: any
    // SessionStatus.success (disclosure, issuance or signature) drives the
    // review prompt. Failed/dismissed sessions never count. The prompt itself
    // is gated on an injected store-review service, so this counter growing in
    // the F-Droid build (which injects none) is harmless.
    if (state.status == SessionStatus.success &&
        prevStates[state.id]?.status != SessionStatus.success) {
      _preferences.incrementReviewSuccessCount();
    }

    final nextStates = Map<int, SessionState>.from(prevStates);
    nextStates[state.id] = state;
    _states.add(UnmodifiableMapView(nextStates));

    if (isNew) {
      _newSessionIdsSubject.add(state.id);
    }

    // Any new state for this session resolves a pending interaction. Terminal
    // statuses (success/error/dismissed) are also state events, so the entry
    // is cleared on normal session completion as well.
    if (_awaitingInteraction.value.contains(state.id)) {
      final next = Set<int>.from(_awaitingInteraction.value)..remove(state.id);
      _awaitingInteraction.add(next);
    }

    // Mirror Go's session eviction on terminal status: emit the terminal state
    // first so consumers (SessionScreen, integration tests) observe it, then
    // drop the entry from the map. The second emit is filtered out by
    // [getSessionState]'s `containsKey` guard, so subscribers see exactly one
    // terminal emission. Prevents `_states` from growing unboundedly across
    // the app lifetime.
    if (state.status.isTerminal) {
      final cleaned = Map<int, SessionState>.from(nextStates)..remove(state.id);
      _states.add(UnmodifiableMapView(cleaned));

      // A terminal session is no longer in flight, so the lock screen may offer
      // biometric again (this is also how the lock-screen ✕ releases it: the
      // dismiss produces a terminal state here).
      if (_inFlightSessionIds.value.contains(state.id)) {
        _inFlightSessionIds.add(
          Set<int>.from(_inFlightSessionIds.value)..remove(state.id),
        );
      }
    }
  }

  void _markAwaitingInteraction(int sessionId) {
    if (_awaitingInteraction.value.contains(sessionId)) return;
    final next = Set<int>.from(_awaitingInteraction.value)..add(sessionId);
    _awaitingInteraction.add(next);
  }

  /// Stream of whether [sessionId] is currently waiting for the next state.
  Stream<bool> isAwaitingInteraction(int sessionId) => _awaitingInteraction
      .stream
      .map((set) => set.contains(sessionId))
      .distinct();

  /// Synchronous read of the current awaiting-interaction state. Used as a
  /// fallback for the first build after a SessionScreen remounts, before the
  /// stream subscription has delivered its seed value.
  bool isAwaitingInteractionNow(int sessionId) =>
      _awaitingInteraction.value.contains(sessionId);

  /// Stream that emits session IDs when a new session is first seen.
  @visibleForTesting
  Stream<int> get newSessionIds => _newSessionIdsSubject.stream;

  /// Returns a stream of [SessionState] for the given session ID.
  Stream<SessionState> getSessionState(int sessionId) {
    return _states
        .where((map) => map.containsKey(sessionId))
        .map((map) => map[sessionId]!);
  }

  /// The request waiting under [sessionId]: the most recent other session
  /// that started before it, asks for data (has a disclosure plan) and is
  /// still in `requestPermission`. Null while there is none, e.g. for an
  /// issuance the user started on its own.
  Stream<SessionState?> underlyingDisclosure(int sessionId) =>
      _states.map((map) {
        SessionState? found;
        for (final s in map.values) {
          if (s.id < sessionId &&
              s.status == .requestPermission &&
              s.disclosurePlan != null &&
              (found == null || s.id > found.id)) {
            found = s;
          }
        }
        return found;
      }).distinct();

  /// Synchronous lookup of a [SessionState] by its OpenID4VCI `state` value
  /// (the OAuth `state` parameter we minted when starting the auth-code flow).
  /// Returns `null` if no matching in-flight session exists — e.g. the wallet
  /// was restarted between launching the browser and the callback firing.
  SessionState? _sessionStateByOpenID4VCIState(String sessionState) {
    for (final state in _states.value.values) {
      if (state.openID4VCIState == sessionState) return state;
    }
    return null;
  }

  /// Returns the IDs of all sessions currently in the requestPermission state.
  List<int> _activeSessionIds() {
    return _states.value.entries
        .where((e) => e.value.status == .requestPermission)
        .map((e) => e.key)
        .toList();
  }

  /// Returns whether any session is currently in the requestPermission state.
  /// Optionally excludes a specific session ID from the check.
  bool hasActiveSessions({int? excludeSessionId}) {
    final states = _states.value;
    return states.entries.any(
      (e) => e.key != excludeSessionId && e.value.status == .requestPermission,
    );
  }

  /// Whether session [sessionId] waits for the user's permission.
  bool isActiveSession(int sessionId) =>
      _states.value[sessionId]?.status == .requestPermission;

  /// Whether any session is currently in flight (started, not yet terminal).
  bool get hasInFlightSession => _inFlightSessionIds.value.isNotEmpty;

  /// The IDs of all sessions currently in flight (started, not yet terminal).
  /// Superset of [_activeSessionIds]: also covers a session between its start
  /// and Go's first `requestPermission` reply. Used to cancel from the lock
  /// screen — the same set that makes [hasInFlightSession] hide biometric.
  Set<int> get inFlightSessionIds => _inFlightSessionIds.value;

  /// Stream of [hasInFlightSession]. The lock screen watches this to withhold
  /// biometric while a session is in flight — including one a link started just
  /// before the app idle-locked — so it stays PIN-gated (issue #654).
  Stream<bool> get hasInFlightSessionStream =>
      _inFlightSessionIds.map((s) => s.isNotEmpty).distinct();

  Future<void> close() async {
    await Future.wait([
      _states.close(),
      _newSessionIdsSubject.close(),
      _awaitingInteraction.close(),
      _inFlightSessionIds.close(),
    ]);
  }
}

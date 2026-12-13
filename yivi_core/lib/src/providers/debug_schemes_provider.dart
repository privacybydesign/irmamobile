import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:rxdart/rxdart.dart";

import "../models/debug_schemes.dart";
import "../models/scheme_rules.dart";
import "irma_repository_provider.dart";

/// Asks the bridge for the schemes, and again after every [SchemeRulesEvent]
/// (Go sends one after each scheme change).
final debugSchemesProvider = StreamProvider.autoDispose<DebugSchemes>((ref) {
  final repo = ref.watch(irmaRepositoryProvider);
  void ask() => repo.bridgedDispatch(RequestDebugSchemesEvent());

  final asks = repo.getEvents().whereType<SchemeRulesEvent>().listen(
    (_) => ask(),
  );
  ref.onDispose(asks.cancel);
  // Asked once listened to, so the answer cannot come before the listener.
  return repo
      .getEvents()
      .whereType<DebugSchemesEvent>()
      .map((event) => event.schemes)
      .doOnListen(ask);
});

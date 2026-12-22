import "package:flutter/foundation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:http/http.dart" as http;

import "../data/proof_of_age.dart";

final ageVerificationClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// The passport issuers that have age verification switched on, as far as they
/// answered since the app started.
final ageVerificationProvider =
    NotifierProvider<AgeVerificationNotifier, Set<String>>(
      AgeVerificationNotifier.new,
    );

class AgeVerificationNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  Future<void> refresh(Set<String> passportIssuers) async {
    final client = ref.read(ageVerificationClientProvider);
    for (final issuer in passportIssuers) {
      final on = await fetchAgeVerificationOn(client, issuer);
      if (!ref.mounted) return;
      final updated = switch (on) {
        true => {...state, issuer},
        false => state.difference({issuer}),
        null => state,
      };
      // A new set with the same content would rebuild the list for nothing.
      if (!setEquals(updated, state)) state = updated;
    }
  }
}

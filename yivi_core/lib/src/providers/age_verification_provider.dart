import "dart:convert";

import "package:flutter/foundation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:http/http.dart" as http;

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

// null: the passport issuer could not tell, so the last answer stays.
Future<bool?> fetchAgeVerificationOn(http.Client client, String base) async {
  try {
    final response = await client
        .get(Uri.parse("$base/api/age-verification-config"))
        .timeout(const Duration(seconds: 10));
    return switch (response.statusCode) {
      200 => _enabledIn(response.body),
      404 => false,
      _ => null,
    };
  } catch (_) {
    return null;
  }
}

// Only {"enabled": true} counts as on: a passport issuer without the route
// answers unknown paths with its web page, also with 200.
bool _enabledIn(String body) {
  try {
    final answer = jsonDecode(body);
    return answer is Map && answer["enabled"] == true;
  } on FormatException {
    return false;
  }
}

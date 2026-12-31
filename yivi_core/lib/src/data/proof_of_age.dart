/// Proof of age: an age verification mdoc, not an IRMA credential, so no scheme
/// lists it. Temporary, until the wallet config has a credential catalogue for
/// credentials like this one.
library;

import "dart:convert";

import "package:flutter/widgets.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:http/http.dart" as http;
import "package:vcmrtd/vcmrtd.dart";

import "../models/schemaless/credential_store.dart";
import "../models/session.dart";
import "../providers/irma_repository_provider.dart";
import "../providers/passport_issuer_provider.dart";
import "../providers/schemaless_credential_store_provider.dart";

/// The doctype of the EU age verification mdoc.
const proofOfAgeId = "eu.europa.ec.av.1";

// The documents the EU age verification spec names as a source: ICAO 9303
// passports and ID cards.
const _productionDocuments = ["pbdf.pbdf.passport", "pbdf.pbdf.idcard"];
const _stagingDocuments = [
  "pbdf-staging.pbdf.passport",
  "pbdf-staging.pbdf.idcard",
];

/// Proof of age from one passport issuer.
class ProofOfAgeOffering {
  final String passportIssuer;
  final bool staging;

  /// The documents it can be read from.
  final List<CredentialDescriptor> documents;

  ProofOfAgeOffering({
    required this.passportIssuer,
    required this.staging,
    required this.documents,
  });
}

List<ProofOfAgeOffering> proofOfAgeOfferings(List<CredentialStoreItem> store) {
  final credentials = {
    for (final item in store) item.credential.credentialId: item.credential,
  };
  final byIssuer = <String, ProofOfAgeOffering>{};
  for (final id in [..._productionDocuments, ..._stagingDocuments]) {
    final document = credentials[id];
    final issueURL = Uri.tryParse(document?.issueURL ?? "");
    if (document == null || issueURL == null || issueURL.host.isEmpty) continue;
    if (!issueURL.isScheme("https") && !issueURL.isScheme("http")) continue;
    byIssuer
        .putIfAbsent(
          issueURL.origin,
          () => ProofOfAgeOffering(
            passportIssuer: issueURL.origin,
            staging: _stagingDocuments.contains(id),
            documents: [],
          ),
        )
        .documents
        .add(document);
  }
  return byIssuer.values.toList();
}

final proofOfAgeClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// Whether the passport issuer has age verification switched on. Only
/// `{"enabled": true}` is on: a passport issuer without the route answers
/// unknown paths with its web page, also with 200.
final proofOfAgeEnabledProvider = FutureProvider.autoDispose
    .family<bool, String>((ref, passportIssuer) async {
      try {
        final response = await ref
            .watch(proofOfAgeClientProvider)
            .get(Uri.parse("$passportIssuer/api/age-verification-config"))
            .timeout(const Duration(seconds: 10));
        if (response.statusCode != 200) return false;
        final answer = jsonDecode(response.body);
        return answer is Map && answer["enabled"] == true;
      } catch (_) {
        return false;
      }
    });

/// The offerings whose passport issuer has age verification switched on.
final proofOfAgeOfferingsProvider =
    Provider.autoDispose<List<ProofOfAgeOffering>>((ref) {
      final store = ref.watch(credentialStoreProvider).value ?? const [];
      return [
        for (final offering in proofOfAgeOfferings(store))
          if (ref
                  .watch(proofOfAgeEnabledProvider(offering.passportIssuer))
                  .value ??
              false)
            offering,
      ];
    });

/// Opens the flow that reads [document], for proof of age instead of the
/// document's own credential.
Future<void> startProofOfAge(
  BuildContext context,
  WidgetRef ref,
  CredentialDescriptor document,
) {
  final opened = IrmaRepositoryProvider.of(
    context,
  ).openIssueURL(context, document.credentialId, document.issueURL, ref);
  // After openIssueURL, which resets it to the document's own credential.
  ref.read(documentIssuanceProvider.notifier).set(issueProofOfAge);
  return opened;
}

/// The [DocumentIssuance] for proof of age.
Future<SessionPointer> issueProofOfAge(
  PassportIssuer issuer,
  RawDocumentData data,
  DocumentType type,
) async {
  final offer = await issuer.startAgeVerification(data);
  final pointer =
      Pointer.fromString(offer.openIdCredentialOfferUri) as SessionPointer;
  return SessionPointer(
    u: pointer.u,
    irmaqr: pointer.irmaqr,
    protocol: pointer.protocol,
    continueOnSecondDevice: true,
    openid4vciRedirectUri: pointer.openid4vciRedirectUri,
    transactionCode: offer.txCode,
  );
}

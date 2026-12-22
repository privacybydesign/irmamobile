import "../models/schemaless/credential_store.dart";
import "../models/schemaless/schemaless_events.dart";
import "../models/session.dart";
import "../models/translated_value.dart";

/// The doctype of the EU age verification mdoc. Schemes only list IRMA
/// credentials, so the app adds proof of age to the list of data to add itself.
const proofOfAgeId = "eu.europa.ec.av.1";

const _name = TranslatedValue({
  "en": "Proof of age",
  "nl": "Leeftijdsbewijs",
  "de": "Altersnachweis",
  "fr": "Preuve d'âge",
});

const _passportSuffix = ".pbdf.passport";

bool isProofOfAge(String credentialId) => credentialId == proofOfAgeId;

/// The scheme [credential] belongs to; for proof of age, which is in none, that
/// of the passport it was added for.
String schemeOf(CredentialDescriptor credential) =>
    (isProofOfAge(credential.credentialId)
            ? credential.issuer.id
            : credential.credentialId)
        .split(".")
        .first;

// The documents the EU age verification spec names as a source: ICAO 9303
// passports and ID cards.
const _documentKinds = ["passport", "idcard"];

List<CredentialDescriptor> proofOfAgeDocuments(
  List<CredentialStoreItem> store,
  CredentialDescriptor proofOfAge,
) {
  final scheme = schemeOf(proofOfAge);
  final byId = {for (final item in store) item.credential.credentialId: item};
  return [
    for (final kind in _documentKinds)
      if (byId["$scheme.pbdf.$kind"] case final item?) item.credential,
  ];
}

String? passportIssuerBase(String? issueURL) {
  final uri = Uri.tryParse(issueURL ?? "");
  if (uri == null || !uri.hasAuthority) return null;
  return Uri(
    scheme: uri.scheme,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
  ).toString();
}

Set<String> passportIssuers(List<CredentialStoreItem> items) => {
  for (final item in items)
    if (item.credential.credentialId.endsWith(_passportSuffix))
      ?passportIssuerBase(item.credential.issueURL),
};

/// [items] with proof of age after each passport whose issuer has it on.
/// [logos] holds the logo per scheme; the name is in [language].
List<CredentialStoreItem> withProofOfAge(
  List<CredentialStoreItem> items,
  String language, {
  required Set<String> ageVerificationOn,
  required Map<String, LogoImage?> logos,
}) => [
  for (final item in items) ...[
    item,
    if (item.credential.credentialId.endsWith(_passportSuffix) &&
        ageVerificationOn.contains(
          passportIssuerBase(item.credential.issueURL),
        ))
      CredentialStoreItem(
        credential: CredentialDescriptor(
          credentialId: proofOfAgeId,
          name: _name.translate(language),
          issuer: item.credential.issuer,
          category: item.credential.category,
          image: logos[schemeOf(item.credential)],
          issueURL: item.credential.issueURL,
          attributes: const [],
        ),
        faq: Faq(intro: null, purpose: null, content: null, howTo: null),
      ),
  ],
];

// Started in the app like the passport session: ends on the success screen.
SessionPointer proofOfAgeSessionPointer(
  String offerUri,
  String transactionCode,
) {
  final offer = Pointer.fromString(offerUri) as SessionPointer;
  return SessionPointer(
    u: offer.u,
    irmaqr: offer.irmaqr,
    protocol: offer.protocol,
    continueOnSecondDevice: true,
    openid4vciRedirectUri: offer.openid4vciRedirectUri,
    transactionCode: transactionCode,
  );
}

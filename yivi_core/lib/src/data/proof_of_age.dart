import "dart:convert";

import "package:flutter/services.dart";
import "package:http/http.dart" as http;

import "../../package_name.dart";

import "../models/schemaless/credential_store.dart";
import "../models/schemaless/schemaless_events.dart";
import "../models/session.dart";

// Proof of age is an age verification mdoc from the EU issuer, not an IRMA
// credential, so no scheme lists it: the app adds it to the credential store
// itself, next to the passport it is read from.
const _proofOfAgeSuffix = ".av.proofofage";
const _passportSuffix = ".pbdf.passport";

bool isProofOfAge(String credentialId) =>
    credentialId.endsWith(_proofOfAgeSuffix);

// The documents the EU age verification spec names as a source: ICAO 9303
// passports and ID cards.
const _documentKinds = ["passport", "idcard"];

List<CredentialDescriptor> proofOfAgeDocuments(
  List<CredentialStoreItem> store,
  String proofOfAgeId,
) {
  final scheme = proofOfAgeId.split(".").first;
  final byId = {for (final item in store) item.credential.credentialId: item};
  return [
    for (final kind in _documentKinds)
      if (byId["$scheme.pbdf.$kind"] case final item?) item.credential,
  ];
}

LogoImage? _icon;

Future<void> loadProofOfAgeIcon(AssetBundle bundle) async {
  final svg = await bundle.loadString(yiviAsset("ui/age.svg"));
  _icon = LogoImage(
    base64: base64Encode(utf8.encode(svg)),
    mimeType: "image/svg+xml",
  );
}

// The wallet lists an mdoc under its doctype.
const _ageVerificationDocType = "eu.europa.ec.av.1";

LogoImage? proofOfAgeImage(String credentialId, LogoImage? image) =>
    credentialId == _ageVerificationDocType ? _icon ?? image : image;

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

// null: the passport issuer could not tell, so the remembered answer stays.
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

List<CredentialStoreItem> withProofOfAge(
  List<CredentialStoreItem> items,
  String language, {
  required Set<String> ageVerificationOn,
}) {
  final dutch = language == "nl";
  return [
    for (final item in items) ...[
      item,
      if (item.credential.credentialId.endsWith(_passportSuffix) &&
          ageVerificationOn.contains(
            passportIssuerBase(item.credential.issueURL),
          ))
        CredentialStoreItem(
          credential: CredentialDescriptor(
            credentialId:
                "${item.credential.credentialId.split(".").first}$_proofOfAgeSuffix",
            name: dutch ? "Leeftijdsbewijs" : "Proof of age",
            issuer: item.credential.issuer,
            category: item.credential.category,
            image: _icon,
            issueURL: item.credential.issueURL,
            attributes: [
              Attribute(
                claimPath: const ["eu.europa.ec.av.1", "age_over_18"],
                displayName: dutch ? "18 jaar of ouder" : "Age over 18",
                value: AttributeValue(type: .boolean),
              ),
            ],
          ),
          faq: Faq(intro: null, purpose: null, content: null, howTo: null),
        ),
    ],
  ];
}

// Started in the app like the passport session: ends on the success screen.
Pointer proofOfAgeSessionPointer(String offerUri) {
  final pointer = Pointer.fromString(offerUri);
  if (pointer is SessionPointer) {
    pointer.continueOnSecondDevice = true;
  }
  return pointer;
}

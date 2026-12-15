import "dart:convert";

import "package:flutter/services.dart";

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
  final svg = await bundle.loadString(yiviAsset("ui/proof_of_age.svg"));
  _icon = LogoImage(
    base64: base64Encode(utf8.encode(svg)),
    mimeType: "image/svg+xml",
  );
}

// The wallet lists an mdoc under its doctype.
const _ageVerificationDocType = "eu.europa.ec.av.1";

LogoImage? proofOfAgeImage(String credentialId, LogoImage? image) =>
    credentialId == _ageVerificationDocType ? _icon ?? image : image;

List<CredentialStoreItem> withProofOfAge(
  List<CredentialStoreItem> items,
  String language,
) {
  final dutch = language == "nl";
  return [
    for (final item in items) ...[
      item,
      if (item.credential.credentialId.endsWith(_passportSuffix))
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

import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/data/proof_of_age.dart";
import "package:yivi_core/src/models/schemaless/credential_store.dart";
import "package:yivi_core/src/models/schemaless/schemaless_events.dart";
import "package:yivi_core/src/util/nfc_credentials.dart";

final _issuer = TrustedParty(
  id: "pbdf.pbdf",
  name: "Yivi",
  url: null,
  parent: null,
  verified: true,
);

CredentialStoreItem _item(String credentialId, {String? issueURL}) =>
    CredentialStoreItem(
      credential: CredentialDescriptor(
        credentialId: credentialId,
        name: credentialId,
        issuer: _issuer,
        category: "Personal data",
        attributes: const [],
        issueURL: issueURL,
      ),
      faq: Faq(intro: null, purpose: null, content: null, howTo: null),
    );

void main() {
  test("adds proof of age right after each passport, with its issuer", () {
    final items = withProofOfAge([
      _item("pbdf.pbdf.email"),
      _item(
        "pbdf.pbdf.passport",
        issueURL: "https://passport-issuer.yivi.app/",
      ),
      _item(
        "pbdf-staging.pbdf.passport",
        issueURL: "https://passport-issuer.staging.yivi.app/",
      ),
    ], "en");

    expect(items.map((i) => i.credential.credentialId), [
      "pbdf.pbdf.email",
      "pbdf.pbdf.passport",
      "pbdf.av.proofofage",
      "pbdf-staging.pbdf.passport",
      "pbdf-staging.av.proofofage",
    ]);
    final staging = items.last.credential;
    expect(staging.name, "Proof of age");
    expect(staging.issueURL, "https://passport-issuer.staging.yivi.app/");
    expect(staging.issuer.id, "pbdf.pbdf");
    expect(staging.attributes.single.claimPath, [
      "eu.europa.ec.av.1",
      "age_over_18",
    ]);
  });

  test("names it in the app language", () {
    final items = withProofOfAge([_item("pbdf.pbdf.passport")], "nl");
    expect(items.last.credential.name, "Leeftijdsbewijs");
  });

  test("adds nothing without a passport to read it from", () {
    final items = withProofOfAge([_item("pbdf.pbdf.email")], "en");
    expect(items, hasLength(1));
  });

  test("goes straight to the document scan, like the passport", () {
    expect(isProofOfAge("pbdf-staging.av.proofofage"), isTrue);
    expect(isProofOfAge("pbdf-staging.pbdf.passport"), isFalse);
    expect(credentialRequiresNfc("pbdf-staging.av.proofofage"), isTrue);
  });

  test("offers the documents it can be read from, of its own environment", () {
    final store = [
      _item("pbdf.pbdf.passport"),
      _item("pbdf-staging.pbdf.drivinglicence"),
      _item("pbdf-staging.pbdf.residencepermit"),
      _item("pbdf-staging.pbdf.passport"),
      _item("pbdf-staging.pbdf.idcard"),
      _item("pbdf-staging.pbdf.email"),
    ];
    expect(
      proofOfAgeDocuments(
        store,
        "pbdf-staging.av.proofofage",
      ).map((d) => d.credentialId),
      [
        "pbdf-staging.pbdf.passport",
        "pbdf-staging.pbdf.idcard",
      ],
    );
  });
}

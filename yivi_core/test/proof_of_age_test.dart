import "dart:convert";

import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/data/proof_of_age.dart";
import "package:yivi_core/src/models/protocol.dart";
import "package:yivi_core/src/models/schemaless/credential_store.dart";
import "package:yivi_core/src/models/schemaless/schemaless_events.dart";
import "package:yivi_core/src/models/session.dart";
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
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadProofOfAgeIcon(rootBundle);
  });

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

  test("shows its own icon, not the passport's", () {
    final items = withProofOfAge([_item("pbdf.pbdf.passport")], "en");
    final image = items.last.credential.image!;
    expect(image.mimeType, "image/svg+xml");
    expect(utf8.decode(base64Decode(image.base64)), startsWith("<svg"));
  });

  test(
    "gives the issued age verification mdoc the icon, whatever it came with",
    () {
      final issuerLogo = LogoImage(base64: "abc", mimeType: "image/png");
      expect(
        proofOfAgeImage("eu.europa.ec.av.1", issuerLogo)!.mimeType,
        "image/svg+xml",
      );
      expect(
        proofOfAgeImage("eu.europa.ec.av.1", null)!.mimeType,
        "image/svg+xml",
      );
      expect(
        proofOfAgeImage("pbdf.pbdf.passport", issuerLogo),
        same(issuerLogo),
      );
      expect(proofOfAgeImage("pbdf.pbdf.passport", null), isNull);
    },
  );

  test("opens the offer as a session the app started itself", () {
    const offer =
        'openid-credential-offer://?credential_offer={"credential_issuer":"https://issuer.example","credential_configuration_ids":["eu.europa.ec.eudi.age_verification_mdoc"]}';
    final pointer = proofOfAgeSessionPointer(offer) as SessionPointer;
    expect(pointer.protocol, Protocol.openid4vci);
    expect(
      pointer.continueOnSecondDevice,
      isTrue,
      reason: "like the passport session, so it ends on the success screen",
    );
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
      ["pbdf-staging.pbdf.passport", "pbdf-staging.pbdf.idcard"],
    );
  });
}

import "dart:convert";

import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:http/http.dart" as http;
import "package:http/testing.dart";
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

const _production = "https://passport-issuer.yivi.app";
const _staging = "https://passport-issuer.staging.yivi.app";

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
    final items = withProofOfAge(
      [
        _item("pbdf.pbdf.email"),
        _item(
          "pbdf.pbdf.passport",
          issueURL: "https://passport-issuer.yivi.app/",
        ),
        _item(
          "pbdf-staging.pbdf.passport",
          issueURL: "https://passport-issuer.staging.yivi.app/",
        ),
      ],
      "en",
      ageVerificationOn: {_production, _staging},
    );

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
    final items = withProofOfAge(
      [_item("pbdf.pbdf.passport", issueURL: "$_production/")],
      "en",
      ageVerificationOn: {_production},
    );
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
    final items = withProofOfAge(
      [_item("pbdf.pbdf.passport", issueURL: "$_production/")],
      "nl",
      ageVerificationOn: {_production},
    );
    expect(items.last.credential.name, "Leeftijdsbewijs");
  });

  test("adds nothing without a passport to read it from", () {
    final items = withProofOfAge(
      [_item("pbdf.pbdf.email")],
      "en",
      ageVerificationOn: {_production},
    );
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

  group("age verification switched off at the passport issuer", () {
    final store = [
      _item("pbdf.pbdf.passport", issueURL: "$_production/"),
      _item("pbdf-staging.pbdf.passport", issueURL: "$_staging/"),
    ];

    test("leaves proof of age out where it is off", () {
      final items = withProofOfAge(
        store,
        "en",
        ageVerificationOn: {_production},
      );
      expect(items.map((i) => i.credential.credentialId), [
        "pbdf.pbdf.passport",
        "pbdf.av.proofofage",
        "pbdf-staging.pbdf.passport",
      ]);
    });

    test("leaves it out while nothing is known yet", () {
      final items = withProofOfAge(store, "en", ageVerificationOn: {});
      expect(
        items.where((i) => isProofOfAge(i.credential.credentialId)),
        isEmpty,
      );
    });
  });

  test("finds the passport issuer from the passport's issue URL", () {
    expect(passportIssuerBase("$_staging/some/path?x=1"), _staging);
    expect(
      passportIssuerBase("http://10.0.0.1:8081/x"),
      "http://10.0.0.1:8081",
    );
    expect(passportIssuerBase(null), isNull);
    expect(passportIssuerBase(""), isNull);
  });

  group("asking the passport issuer", () {
    Future<bool?> ask(MockClientHandler handler) =>
        fetchAgeVerificationOn(MockClient(handler), _production);

    test("asks GET /api/age-verification-config", () async {
      late http.Request seen;
      await ask((request) async {
        seen = request;
        return http.Response("", 200);
      });
      expect(seen.method, "GET");
      expect(seen.url.toString(), "$_production/api/age-verification-config");
    });

    test("200 with enabled true is on, 404 is off", () async {
      expect(
        await ask((_) async => http.Response('{"enabled": true}', 200)),
        isTrue,
      );
      expect(await ask((_) async => http.Response("", 404)), isFalse);
    });

    test(
      "any other 200 is off, like the web page of an issuer without the route",
      () async {
        expect(
          await ask(
            (_) async => http.Response("<!doctype html><html></html>", 200),
          ),
          isFalse,
        );
        expect(await ask((_) async => http.Response("", 200)), isFalse);
        expect(
          await ask((_) async => http.Response('{"enabled": false}', 200)),
          isFalse,
        );
      },
    );

    test("anything else is unknown, so the remembered answer stays", () async {
      expect(await ask((_) async => http.Response("", 500)), isNull);
      expect(
        await ask((_) async => throw http.ClientException("offline")),
        isNull,
      );
    });
  });
}

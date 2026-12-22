import "dart:convert";
import "dart:io";

import "package:flutter_test/flutter_test.dart";
import "package:http/http.dart" as http;
import "package:http/testing.dart";
import "package:yivi_core/src/data/proof_of_age.dart";
import "package:yivi_core/src/models/protocol.dart";
import "package:yivi_core/src/models/schemaless/credential_store.dart";
import "package:yivi_core/src/models/schemaless/schemaless_events.dart";
import "package:yivi_core/src/providers/age_verification_provider.dart";
import "package:yivi_core/src/providers/proof_of_age_logos_provider.dart";

TrustedParty _issuer(String scheme) => TrustedParty(
  id: "$scheme.pbdf",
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
        issuer: _issuer(credentialId.split(".").first),
        category: "Personal data",
        attributes: const [],
        issueURL: issueURL,
      ),
      faq: Faq(intro: null, purpose: null, content: null, howTo: null),
    );

void main() {
  test("opens the offer as a session the app started itself", () {
    const offer =
        'openid-credential-offer://?credential_offer={"credential_issuer":"https://issuer.example","credential_configuration_ids":["eu.europa.ec.eudi.age_verification_mdoc"]}';
    final pointer = proofOfAgeSessionPointer(offer, "123456");
    expect(pointer.protocol, Protocol.openid4vci);
    expect(
      pointer.continueOnSecondDevice,
      isTrue,
      reason: "like the passport session, so it ends on the success screen",
    );
    expect(pointer.toJson()["transaction_code"], "123456");
  });

  final passports = [
    _item("pbdf.pbdf.email"),
    _item("pbdf.pbdf.passport", issueURL: "$_production/en"),
    _item("pbdf-staging.pbdf.passport", issueURL: "$_staging/en"),
    _item("pbdf-staging.pbdf.idcard", issueURL: "$_staging/en"),
    _item("pbdf-staging.pbdf.drivinglicence", issueURL: "$_staging/en"),
  ];

  List<CredentialDescriptor> proofsOfAge({
    required Set<String> on,
    Map<String, LogoImage?> logos = const {},
  }) => [
    for (final item in withProofOfAge(
      passports,
      "en",
      ageVerificationOn: on,
      logos: logos,
    ))
      if (isProofOfAge(item.credential.credentialId)) item.credential,
  ];

  test("adds proof of age for each passport issuer that has it on", () {
    expect(proofsOfAge(on: {_production, _staging}).map(schemeOf), [
      "pbdf",
      "pbdf-staging",
    ]);
    expect(proofsOfAge(on: {_staging}).map(schemeOf), ["pbdf-staging"]);
    expect(proofsOfAge(on: {}), isEmpty);
  });

  test("is named in the app language, in English for any other", () {
    String nameIn(String language) =>
        withProofOfAge(
              passports,
              language,
              ageVerificationOn: {_production},
              logos: const {},
            )
            .singleWhere((i) => isProofOfAge(i.credential.credentialId))
            .credential
            .name;

    expect(nameIn("en"), "Proof of age");
    expect(nameIn("nl"), "Leeftijdsbewijs");
    expect(nameIn("de"), "Altersnachweis");
    expect(nameIn("fr"), "Preuve d'âge");
    expect(nameIn("es"), "Proof of age");
  });

  test("shows the logo of its own scheme", () {
    final logo = LogoImage(base64: "abc", mimeType: "image/png");
    final [production, staging] = proofsOfAge(
      on: {_production, _staging},
      logos: {"pbdf": null, "pbdf-staging": logo},
    );
    expect(production.image, isNull);
    expect(staging.image, same(logo));
  });

  test("offers the documents it can be read from, of its own environment", () {
    expect(
      proofOfAgeDocuments(
        passports,
        proofsOfAge(on: {_staging}).single,
      ).map((d) => d.credentialId),
      ["pbdf-staging.pbdf.passport", "pbdf-staging.pbdf.idcard"],
    );
  });

  test("reads the logo from the scheme", () async {
    final schemes = Directory.systemTemp.createTempSync();
    addTearDown(() => schemes.deleteSync(recursive: true));
    File("${schemes.path}/pbdf-staging/pbdf/Issues/ageVerification/logo.png")
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);

    final logo = await readProofOfAgeLogo(schemes.path, "pbdf-staging");
    expect(base64Decode(logo!.base64), [1, 2, 3]);
    expect(await readProofOfAgeLogo(schemes.path, "pbdf"), isNull);
  });

  test("asks the passport issuers only", () {
    expect(passportIssuers(passports), {_production, _staging});
    expect(passportIssuers([passports.first]), isEmpty);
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

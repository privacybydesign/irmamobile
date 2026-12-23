import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:http/http.dart" as http;
import "package:http/testing.dart";
import "package:vcmrtd/vcmrtd.dart";
import "package:yivi_core/src/data/proof_of_age.dart";
import "package:yivi_core/src/models/protocol.dart";
import "package:yivi_core/src/models/schemaless/credential_store.dart";
import "package:yivi_core/src/models/schemaless/schemaless_events.dart";
import "package:yivi_core/src/providers/passport_issuer_provider.dart";
import "package:yivi_core/src/providers/schemaless_credential_store_provider.dart";

const _production = "https://passport-issuer.yivi.app";
const _staging = "https://passport-issuer.staging.yivi.app";

CredentialStoreItem _item(String credentialId, {String? issueURL}) =>
    CredentialStoreItem(
      credential: CredentialDescriptor(
        credentialId: credentialId,
        name: credentialId,
        issuer: TrustedParty(
          id: "pbdf.pbdf",
          name: "Yivi",
          url: null,
          parent: null,
          verified: true,
        ),
        category: "Personal data",
        attributes: const [],
        issueURL: issueURL,
      ),
      faq: Faq(intro: null, purpose: null, content: null, howTo: null),
    );

final _store = [
  _item("pbdf-staging.pbdf.idcard", issueURL: "$_staging/en"),
  _item("pbdf.pbdf.email", issueURL: "https://email.example/en"),
  _item("pbdf-staging.pbdf.passport", issueURL: "$_staging/en"),
  _item("pbdf-staging.pbdf.drivinglicence", issueURL: "$_staging/en"),
  _item("pbdf.pbdf.passport", issueURL: "$_production/en"),
];

class _OfferingIssuer extends ErrorThrowingPassportIssuer {
  _OfferingIssuer() : super(errorToThrowOnIssuance: "not for proof of age");

  @override
  Future<AgeVerificationOffer> startAgeVerification(
    RawDocumentData documentDataResult,
  ) async => AgeVerificationOffer(
    openIdCredentialOfferUri:
        'openid-credential-offer://?credential_offer={"credential_issuer":"https://issuer.example","credential_configuration_ids":["eu.europa.ec.eudi.age_verification_mdoc"]}',
    avVciUri: "av-vci://",
    txCode: "123456",
  );
}

void main() {
  test("the read document becomes a session the app started itself", () async {
    final pointer = await issueProofOfAge(
      _OfferingIssuer(),
      RawDocumentData(
        dataGroups: const {},
        efSod: "",
        nonce: null,
        sessionId: "",
        aaSignature: null,
      ),
      DocumentType.passport,
    );

    expect(pointer.protocol, Protocol.openid4vci);
    expect(
      pointer.continueOnSecondDevice,
      isTrue,
      reason: "like the passport session, so it ends on the success screen",
    );
    expect(pointer.toJson()["transaction_code"], "123456");
  });

  group("offerings", () {
    test("one per passport issuer, production first, with its passport and ID "
        "card", () {
      final [production, staging] = proofOfAgeOfferings(_store);

      expect(production.passportIssuer, _production);
      expect(production.staging, isFalse);
      expect(production.documents.map((d) => d.credentialId), [
        "pbdf.pbdf.passport",
      ]);
      expect(staging.passportIssuer, _staging);
      expect(staging.staging, isTrue);
      expect(staging.documents.map((d) => d.credentialId), [
        "pbdf-staging.pbdf.passport",
        "pbdf-staging.pbdf.idcard",
      ]);
    });

    test("none for a document without a usable issue URL", () {
      expect(
        proofOfAgeOfferings([
          _item("pbdf.pbdf.passport"),
          _item("pbdf.pbdf.idcard", issueURL: ""),
          _item("pbdf-staging.pbdf.passport", issueURL: "app://issuer/en"),
        ]),
        isEmpty,
      );
    });
  });

  group("the switch on the passport issuer", () {
    late Future<http.Response> Function(http.Request) answer;
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer(
        overrides: [
          credentialStoreProvider.overrideWith((ref) => Stream.value(_store)),
          proofOfAgeClientProvider.overrideWithValue(
            MockClient((request) => answer(request)),
          ),
        ],
      );
      addTearDown(container.dispose);
    });

    // Opens the list, lets the passport issuers answer, and closes it again.
    Future<List<String>> offered() async {
      final subscription = container.listen(
        proofOfAgeOfferingsProvider,
        (_, _) {},
      );
      await pumpEventQueue();
      final issuers = [
        for (final offering in subscription.read()) offering.passportIssuer,
      ];
      subscription.close();
      await pumpEventQueue();
      return issuers;
    }

    http.Response on() => http.Response('{"enabled": true}', 200);

    test("is asked of each passport issuer for itself", () async {
      final asked = <String>[];
      answer = (request) async {
        asked.add("${request.method} ${request.url}");
        return request.url.host == Uri.parse(_staging).host
            ? on()
            : http.Response("", 404);
      };

      expect(await offered(), [_staging]);
      expect(asked, [
        "GET $_production/api/age-verification-config",
        "GET $_staging/api/age-verification-config",
      ]);
    });

    for (final (description, respond) in <(String, http.Response Function())>[
      ("enabled false", () => http.Response('{"enabled": false}', 200)),
      ("a web page", () => http.Response("<!doctype html>", 200)),
      ("an empty answer", () => http.Response("", 200)),
      ("a server error", () => http.Response('{"enabled": true}', 500)),
      ("a failed request", () => throw http.ClientException("offline")),
    ]) {
      test("$description is off", () async {
        answer = (_) async => respond();
        expect(await offered(), isEmpty);
      });
    }

    test("is asked again each time the list opens, without remembering the "
        "last answer", () async {
      answer = (_) async => on();
      expect(await offered(), [_production, _staging]);
      answer = (_) async => throw http.ClientException("offline");
      expect(await offered(), isEmpty);
    });
  });
}

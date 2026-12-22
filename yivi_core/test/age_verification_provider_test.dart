import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:http/http.dart" as http;
import "package:http/testing.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:yivi_core/src/data/irma_preferences.dart";
import "package:yivi_core/src/models/schemaless/credential_store.dart";
import "package:yivi_core/src/models/schemaless/schemaless_events.dart";
import "package:yivi_core/src/providers/age_verification_provider.dart";
import "package:yivi_core/src/providers/preferences_provider.dart";
import "package:yivi_core/src/providers/proof_of_age_logos_provider.dart";
import "package:yivi_core/src/providers/schemaless_credential_store_provider.dart";

const _issuer = "https://passport-issuer.yivi.app";

CredentialStoreItem _item(String credentialId) => CredentialStoreItem(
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
    category: "Personal",
    attributes: const [],
    issueURL: "$_issuer/en",
  ),
  faq: Faq(intro: null, purpose: null, content: null, howTo: null),
);

void main() {
  late http.Response Function() answer;
  late ProviderContainer container;

  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  setUp(() async {
    final preferences = await IrmaPreferences.fromInstance(
      mostRecentTermsUrlNl: "",
      mostRecentTermsUrlEn: "",
    );
    container = ProviderContainer(
      overrides: [
        schemeCredentialStoreProvider.overrideWith(
          (ref) => Stream.value([_item("pbdf.pbdf.passport")]),
        ),
        proofOfAgeLogosProvider.overrideWith((ref) => const {}),
        preferencesProvider.overrideWithValue(preferences),
        ageVerificationClientProvider.overrideWithValue(
          MockClient((_) async => answer()),
        ),
      ],
    );
    addTearDown(container.dispose);
  });

  // Opens the list, lets the passport issuer answer, and closes it again.
  Future<List<String>> openStore() async {
    final subscription = container.listen(credentialStoreProvider, (_, _) {});
    await pumpEventQueue();
    final ids = [
      for (final item in subscription.read().requireValue)
        item.credential.credentialId,
    ];
    subscription.close();
    await pumpEventQueue();
    return ids;
  }

  http.Response on() => http.Response('{"enabled": true}', 200);
  http.Response off() => http.Response("", 404);
  http.Response failed() => http.Response("", 500);

  test(
    "the store holds proof of age when the passport issuer has it on",
    () async {
      answer = on;
      expect(await openStore(), ["pbdf.pbdf.passport", "eu.europa.ec.av.1"]);
    },
  );

  test("the store leaves proof of age out when it is off", () async {
    answer = off;
    expect(await openStore(), ["pbdf.pbdf.passport"]);
  });

  test(
    "the store leaves it out while the passport issuer never answered",
    () async {
      answer = failed;
      expect(await openStore(), ["pbdf.pbdf.passport"]);
    },
  );

  test("asks again each time the list opens", () async {
    answer = on;
    await openStore();
    answer = off;
    expect(await openStore(), ["pbdf.pbdf.passport"]);
  });

  test("a failed request keeps the last answer", () async {
    answer = on;
    await openStore();
    answer = failed;
    expect(await openStore(), ["pbdf.pbdf.passport", "eu.europa.ec.av.1"]);
  });
}

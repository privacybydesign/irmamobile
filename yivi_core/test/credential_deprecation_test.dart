import "package:flutter_i18n/flutter_i18n_delegate.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:yivi_core/src/data/irma_bridge.dart";
import "package:yivi_core/src/data/irma_preferences.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/event.dart";
import "package:yivi_core/src/models/irma_configuration.dart";
import "package:yivi_core/src/models/log_entry.dart";
import "package:yivi_core/src/models/schemaless/credential_store.dart";
import "package:yivi_core/src/models/schemaless/schemaless_events.dart"
    as schemaless;
import "package:yivi_core/src/models/translated_value.dart";
import "package:yivi_core/src/providers/irma_configuration_provider.dart";
import "package:yivi_core/src/providers/irma_repository_provider.dart";
import "package:yivi_core/src/theme/theme.dart";
import "package:yivi_core/src/widgets/credential_card/models/credential_card_status.dart";
import "package:yivi_core/src/widgets/credential_card/yivi_credential_card.dart";

import "helpers/test_translation_loader.dart";

// The scheme as it was after iDIN shut down (YIV-764): the credential types
// are deprecated but keep the issue URL of the issuer that is gone.
const _idin = "pbdf.pbdf.idin";
const _ageLimits = "pbdf.pbdf.ageLimits";
const _email = "pbdf.sidn-pbdf.email";
const _idinIssueUrl = "https://idin-issuer.yivi.app/";

/// Go's zero time, as irmago sends DeprecatedSince when it is not set.
const _notDeprecated = -62135596800;

int _unix(DateTime time) => time.millisecondsSinceEpoch ~/ 1000;

final _past = _unix(DateTime.now().subtract(const Duration(days: 10)));
final _future = _unix(DateTime.now().add(const Duration(days: 10)));

Issuer _issuer(String fullId, {int? deprecatedSince}) {
  final [scheme, id] = fullId.split(".");
  return Issuer(
    id: id,
    name: const TranslatedValue.empty(),
    schemeManagerId: scheme,
    contactAddress: "",
    contactEmail: "",
    deprecatedSince: deprecatedSince,
  );
}

CredentialType _type(String fullId, {int? deprecatedSince}) {
  final [scheme, issuer, id] = fullId.split(".");
  return CredentialType(
    id: id,
    name: const TranslatedValue.empty(),
    issuerId: issuer,
    schemeManagerId: scheme,
    isSingleton: true,
    description: const TranslatedValue.empty(),
    issueUrl: TranslatedValue({"en": _idinIssueUrl, "nl": _idinIssueUrl}),
    deprecatedSince: deprecatedSince,
  );
}

IrmaConfiguration _config({
  required Map<String, CredentialType> credentialTypes,
  Map<String, Issuer> issuers = const {},
}) => IrmaConfiguration(
  schemeManagers: const {},
  requestorSchemes: const {},
  requestors: const {},
  issuers: issuers,
  credentialTypes: credentialTypes,
  attributeTypes: const {},
  issueWizards: const {},
  path: "",
);

final _idinConfig = _config(
  credentialTypes: {
    _idin: _type(_idin, deprecatedSince: _past),
    _ageLimits: _type(_ageLimits, deprecatedSince: _past),
    _email: _type(_email, deprecatedSince: _notDeprecated),
  },
);

schemaless.Credential _expiredCredential(String credentialId) =>
    schemaless.Credential(
      credentialId: credentialId,
      hash: "hash",
      name: "Bank data",
      issuer: schemaless.TrustedParty(
        id: "pbdf.pbdf",
        name: "Yivi",
        url: null,
        parent: null,
        verified: true,
      ),
      credentialInstanceIds: const {CredentialFormat.idemix: "hash"},
      batchInstanceCountsRemaining: const {CredentialFormat.idemix: null},
      attributes: const [],
      revoked: false,
      revocationSupported: false,
      issueUrl: _idinIssueUrl,
      expiryDate: _unix(DateTime.now().subtract(const Duration(days: 1))),
    );

Widget _app({required Widget home, required List overrides}) => ProviderScope(
  overrides: [...overrides],
  child: IrmaTheme(
    builder: (_) => MaterialApp(
      localizationsDelegates: [
        FlutterI18nDelegate(
          translationLoader: TestTranslationLoader(
            basePath: "assets/locales",
            forcedLocale: const Locale("en", "US"),
          ),
        ),
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: Scaffold(body: home),
    ),
  ),
);

class _FakeBridge extends IrmaBridge {
  @override
  void dispatch(Event event) {}

  void receive(Event event) => addEvent(event);
}

void main() {
  group("IrmaConfiguration.isDeprecated", () {
    test("a credential type with a past DeprecatedSince", () {
      expect(_idinConfig.isDeprecated(_idin), isTrue);
    });

    test("Go's zero time means not deprecated", () {
      expect(_idinConfig.isDeprecated(_email), isFalse);
      expect(_idinConfig.deprecatedSince(_email), isNull);
    });

    test("a DeprecatedSince in the future is not yet in effect", () {
      final config = _config(
        credentialTypes: {_idin: _type(_idin, deprecatedSince: _future)},
      );
      expect(config.isDeprecated(_idin), isFalse);
      expect(
        config.isDeprecated(
          _idin,
          now: DateTime.now().add(const Duration(days: 11)),
        ),
        isTrue,
      );
    });

    test("a deprecated issuer deprecates its credential types", () {
      final config = _config(
        credentialTypes: {_email: _type(_email)},
        issuers: {
          "pbdf.sidn-pbdf": _issuer("pbdf.sidn-pbdf", deprecatedSince: _past),
        },
      );
      expect(config.isDeprecated(_email), isTrue);
    });

    test("a type that is not in the configuration is not deprecated", () {
      expect(_idinConfig.isDeprecated("pbdf.pbdf.unknown"), isFalse);
    });

    test("reads DeprecatedSince from irmago's JSON", () {
      final type = CredentialType.fromJson({
        "ID": "idin",
        "Name": {"en": "iDIN"},
        "IssuerID": "pbdf",
        "SchemeManagerID": "pbdf",
        "IsSingleton": true,
        "Description": {"en": ""},
        "DeprecatedSince": 1795169911,
      });
      expect(
        type.deprecatedSinceDate,
        DateTime.fromMillisecondsSinceEpoch(1795169911000, isUtc: true),
      );
    });
  });

  group("CredentialCardStatus", () {
    CredentialCardStatus expired({String? issueUrl = _idinIssueUrl}) =>
        CredentialCardStatus(
          expiryDateUnix: _unix(
            DateTime.now().subtract(const Duration(days: 1)),
          ),
          revoked: false,
          batchInstanceCountsRemaining: const {},
          credentialId: _idin,
          issueUrl: issueUrl,
        );

    test("an expired credential offers to reobtain it", () {
      final status = expired();
      expect(status.showReobtain, isTrue);
      expect(status.showDeprecated, isFalse);
    });

    test("a deprecated one explains why it cannot be renewed instead", () {
      final status = expired().withDeprecated(true);
      expect(status.showReobtain, isFalse);
      expect(status.showNotObtainable, isFalse);
      expect(status.showDeprecated, isTrue);
      // It is still expired: deprecation does not hide that.
      expect(status.isExpired, isTrue);
    });

    test("replaces the not-obtainable box too", () {
      final status = expired(issueUrl: null).withDeprecated(true);
      expect(status.showNotObtainable, isFalse);
      expect(status.showDeprecated, isTrue);
    });

    test("says nothing about deprecation while the credential is valid", () {
      final status = CredentialCardStatus(
        expiryDateUnix: _future,
        revoked: false,
        batchInstanceCountsRemaining: const {},
        credentialId: _idin,
        issueUrl: _idinIssueUrl,
        deprecated: true,
      );
      expect(status.showDeprecated, isFalse);
      expect(status.showReobtain, isFalse);
    });
  });

  group("YiviCredentialCard", () {
    Widget card(String credentialId) => _app(
      overrides: [
        irmaConfigurationProvider.overrideWith(
          (ref) => Stream.value(_idinConfig),
        ),
      ],
      home: YiviCredentialCard.fromCredential(
        credential: _expiredCredential(credentialId),
        compact: false,
      ),
    );

    testWidgets("an expired iDIN credential no longer offers to reobtain it", (
      tester,
    ) async {
      await tester.pumpWidget(card(_idin));
      await tester.pumpAndSettle();

      expect(find.text("Reobtain"), findsNothing);
      expect(
        find.byKey(const Key("credential_deprecated_info")),
        findsOneWidget,
      );
      expect(find.textContaining("no longer issued"), findsOneWidget);
    });

    testWidgets("an expired credential that is still issued does", (
      tester,
    ) async {
      await tester.pumpWidget(card(_email));
      await tester.pumpAndSettle();

      expect(find.text("Reobtain"), findsOneWidget);
      expect(find.byKey(const Key("credential_deprecated_info")), findsNothing);
    });
  });

  group("IrmaRepository.openIssueURL", () {
    testWidgets("explains instead of opening the issue URL of a deprecated "
        "credential type", (tester) async {
      SharedPreferences.setMockInitialValues({});
      final bridge = _FakeBridge();
      final repo = IrmaRepository(
        client: bridge,
        preferences: await IrmaPreferences.fromInstance(
          mostRecentTermsUrlNl: "",
          mostRecentTermsUrlEn: "",
        ),
      );
      addTearDown(repo.close);
      bridge.receive(IrmaConfigurationEvent(irmaConfiguration: _idinConfig));
      await tester.pump();

      expect(repo.isCredentialTypeDeprecated(_idin), isTrue);
      expect(repo.isCredentialTypeDeprecated(_email), isFalse);

      await tester.pumpWidget(
        _app(
          overrides: [irmaRepositoryProvider.overrideWithValue(repo)],
          home: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () =>
                  repo.openIssueURL(context, _idin, _idinIssueUrl, ref),
              child: const Text("reobtain"),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text("reobtain"));
      await tester.pumpAndSettle();

      expect(find.text("No longer available"), findsOneWidget);
      // This dialog can open from Add data, so it does not point there.
      expect(
        find.text("This data is no longer issued, so you cannot get it."),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key("credential_no_longer_issued_ok")));
      await tester.pumpAndSettle();
      expect(find.text("No longer available"), findsNothing);
    });
  });

  group("IrmaRepository.getCredentialStoreItems", () {
    CredentialStoreItem item(String credentialId) => CredentialStoreItem(
      credential: CredentialDescriptor(
        credentialId: credentialId,
        name: credentialId,
        issuer: schemaless.TrustedParty(
          id: "pbdf.pbdf",
          name: "Yivi",
          url: null,
          parent: null,
          verified: true,
        ),
        category: null,
        attributes: const [],
        issueURL: _idinIssueUrl,
      ),
      faq: Faq(intro: null, purpose: null, content: null, howTo: null),
    );

    test("leaves out types the scheme no longer issues", () async {
      SharedPreferences.setMockInitialValues({});
      final bridge = _FakeBridge();
      final repo = IrmaRepository(
        client: bridge,
        preferences: await IrmaPreferences.fromInstance(
          mostRecentTermsUrlNl: "",
          mostRecentTermsUrlEn: "",
        ),
      );
      addTearDown(repo.close);

      bridge.receive(IrmaConfigurationEvent(irmaConfiguration: _idinConfig));
      bridge.receive(
        SchemalessCredentialStoreEvent(
          credentials: [item(_idin), item(_email), item(_ageLimits)],
        ),
      );

      final items = await repo.getCredentialStoreItems().first;
      expect(items.map((i) => i.credential.credentialId), [_email]);
    });
  });
}

import "package:flutter_i18n/flutter_i18n_delegate.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/log_entry.dart";
import "package:yivi_core/src/models/schemaless/schemaless_events.dart"
    as schemaless;
import "package:yivi_core/src/models/schemaless/session_state.dart";
import "package:yivi_core/src/theme/theme.dart";
import "package:yivi_core/src/widgets/credential_card/models/credential_card_status.dart";
import "package:yivi_core/src/widgets/credential_card/yivi_credential_card.dart";

import "helpers/test_translation_loader.dart";

// After iDIN shut down (YIV-764), its credential types are deprecated in the
// scheme. irmago reports that as `deprecated` on the credentials the user
// holds, and sends no issue URL for them, because the one in the scheme leads
// to an issuer that is gone.
const _idin = "pbdf.pbdf.idin";
const _email = "pbdf.sidn-pbdf.email";
const _emailIssueUrl = "https://email-issuer.example.com/";

int _unix(DateTime time) => time.millisecondsSinceEpoch ~/ 1000;

int _daysFromNow(int days) => _unix(DateTime.now().add(Duration(days: days)));

const _issuerJson = {
  "id": "pbdf.pbdf",
  "name": "Yivi",
  "url": null,
  "parent": null,
  "verified": true,
};

final _issuer = schemaless.TrustedParty(
  id: "pbdf.pbdf",
  name: "Yivi",
  url: null,
  parent: null,
  verified: true,
);

schemaless.Credential _credential(
  String credentialId, {
  required bool deprecated,
  String? issueUrl,
}) => schemaless.Credential(
  credentialId: credentialId,
  hash: "hash",
  name: "Bank data",
  issuer: _issuer,
  credentialInstanceIds: const {CredentialFormat.idemix: "hash"},
  batchInstanceCountsRemaining: const {CredentialFormat.idemix: null},
  attributes: const [],
  revoked: false,
  revocationSupported: false,
  issueUrl: issueUrl,
  expiryDate: _daysFromNow(-1),
  deprecated: deprecated,
);

Widget _app(Widget home) => ProviderScope(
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

void main() {
  group("reads deprecated from irmago", () {
    Map<String, dynamic> credentialJson({bool? deprecated}) => {
      "credential_id": _idin,
      "hash": "hash",
      "name": "iDIN",
      "issuer": _issuerJson,
      "credential_instance_ids": {"idemix": "hash"},
      "batch_instance_counts_remaining": {"idemix": null},
      "attributes": <Object>[],
      "revoked": false,
      "revocation_supported": false,
      "issue_url": null,
      if (deprecated != null) "deprecated": deprecated,
    };

    test("on a credential", () {
      expect(
        schemaless.Credential.fromJson(
          credentialJson(deprecated: true),
        ).deprecated,
        isTrue,
      );
    });

    test("as false from an irmago that does not send it", () {
      expect(
        schemaless.Credential.fromJson(credentialJson()).deprecated,
        isFalse,
      );
    });

    test("on an option to share", () {
      final instance = SelectableCredentialInstance.fromJson({
        "credential_id": _idin,
        "hash": "hash",
        "name": "iDIN",
        "issuer": _issuerJson,
        "format": "idemix",
        "attributes": <Object>[],
        "revoked": false,
        "revocation_supported": false,
        "deprecated": true,
      });
      expect(instance.deprecated, isTrue);
    });
  });

  group("CredentialCardStatus", () {
    CredentialCardStatus status({
      required int expiryDateUnix,
      bool deprecated = false,
      String? issueUrl,
      bool revoked = false,
    }) => CredentialCardStatus(
      expiryDateUnix: expiryDateUnix,
      revoked: revoked,
      batchInstanceCountsRemaining: const {},
      credentialId: deprecated ? _idin : _email,
      issueUrl: issueUrl,
      deprecated: deprecated,
    );

    test(
      "an expired credential that is still issued offers to reobtain it",
      () {
        final s = status(
          expiryDateUnix: _daysFromNow(-1),
          issueUrl: _emailIssueUrl,
        );
        expect(s.showReobtain, isTrue);
        expect(s.showDeprecated, isFalse);
      },
    );

    test("an expired deprecated one explains why it cannot be renewed", () {
      final s = status(expiryDateUnix: _daysFromNow(-1), deprecated: true);
      expect(s.showReobtain, isFalse);
      expect(s.showNotObtainable, isFalse);
      expect(s.showDeprecated, isTrue);
      // It is still expired: deprecation does not hide that.
      expect(s.isExpired, isTrue);
    });

    test("so does one that is about to expire", () {
      final s = status(expiryDateUnix: _daysFromNow(2), deprecated: true);
      expect(s.hasWarning, isTrue);
      expect(s.showDeprecated, isTrue);
    });

    test("and a revoked one", () {
      final s = status(
        expiryDateUnix: _daysFromNow(100),
        deprecated: true,
        revoked: true,
      );
      expect(s.showDeprecated, isTrue);
    });

    test("never offers to reobtain it, even with an issue URL", () {
      final s = status(
        expiryDateUnix: _daysFromNow(-1),
        deprecated: true,
        issueUrl: _emailIssueUrl,
      );
      expect(s.showReobtain, isFalse);
      expect(s.showDeprecated, isTrue);
    });

    test("says nothing about deprecation while the credential is valid", () {
      final s = status(expiryDateUnix: _daysFromNow(100), deprecated: true);
      expect(s.showDeprecated, isFalse);
      expect(s.showReobtain, isFalse);
      expect(s.showNotObtainable, isFalse);
    });
  });

  group("YiviCredentialCard", () {
    testWidgets("an expired deprecated credential explains instead of "
        "offering to reobtain it", (tester) async {
      await tester.pumpWidget(
        _app(
          YiviCredentialCard.fromCredential(
            credential: _credential(_idin, deprecated: true),
            compact: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text("Reobtain"), findsNothing);
      expect(
        find.byKey(const Key("credential_deprecated_info")),
        findsOneWidget,
      );
      expect(find.textContaining("no longer issued"), findsOneWidget);
    });

    testWidgets("an expired credential that is still issued offers to "
        "reobtain it", (tester) async {
      await tester.pumpWidget(
        _app(
          YiviCredentialCard.fromCredential(
            credential: _credential(
              _email,
              deprecated: false,
              issueUrl: _emailIssueUrl,
            ),
            compact: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text("Reobtain"), findsOneWidget);
      expect(find.byKey(const Key("credential_deprecated_info")), findsNothing);
    });

    testWidgets("an expired deprecated option to share explains too", (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          YiviCredentialCard.fromSelectableInstance(
            instance: SelectableCredentialInstance(
              credentialId: _idin,
              hash: "hash",
              name: "Bank data",
              issuer: _issuer,
              format: CredentialFormat.idemix,
              attributes: const [],
              revoked: false,
              revocationSupported: false,
              expiryDate: _daysFromNow(-1),
              deprecated: true,
            ),
            compact: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key("credential_deprecated_info")),
        findsOneWidget,
      );
    });
  });
}

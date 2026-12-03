import "package:flutter_riverpod/misc.dart" show Override;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/session_state.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/data/credential_detail/credential_detail_screen.dart";

import "helpers/credential_factory.dart";
import "support/onboarding_v2_harness.dart";

// A credential type the scheme no longer issues (irmago marks it
// `deprecated` and sends no issue URL): its card can still be shared, but
// not got again. The card's details say so when the user would want a new
// one, instead of offering to get it again.

class _FixedOrder extends CredentialOrderController {
  _FixedOrder(this.items);
  final List<Credential> items;
  @override
  Future<List<Credential>> build() async => items;
}

const _noLongerIssued =
    "This data is no longer issued, so you cannot renew it. Go to Add data "
    "to see which data you can get now.";

/// Seconds since the epoch, [days] from now.
int _inDays(int days) =>
    DateTime.now().add(Duration(days: days)).millisecondsSinceEpoch ~/ 1000;

void main() {
  late IrmaRepository repo;

  setUp(() async {
    repo = IrmaRepository(
      client: RecordingBridge(),
      preferences: await freshPreferences(),
    );
  });
  tearDown(() async => repo.close());

  Future<void> pump(WidgetTester tester, Credential card) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 2400);
    addTearDown(tester.view.reset);
    await pumpHome(
      tester,
      repo: repo,
      overrides: <Override>[
        credentialOrderControllerProvider.overrideWith(
          () => _FixedOrder([card]),
        ),
      ],
      home: CredentialDetailPane(
        hash: card.hash,
        onSwitch: (_) {},
        onDeleted: () {},
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets("an expired card that is no longer issued says why it "
      "cannot be renewed, and offers no way to get it again", (tester) async {
    await pump(
      tester,
      testCredential(
        type: "pbdf.pbdf.idin",
        hash: "idin",
        expiryDate: _inDays(-3),
        deprecated: true,
      ),
    );

    expect(find.byKey(const Key("credential_detail_deprecated")), findsOne);
    expect(find.text(_noLongerIssued), findsOneWidget);
    expect(find.byKey(const Key("credential_detail_reobtain")), findsNothing);
  });

  testWidgets("one that is still valid says nothing about it", (tester) async {
    await pump(
      tester,
      testCredential(
        type: "pbdf.pbdf.idin",
        hash: "idin",
        expiryDate: _inDays(300),
        deprecated: true,
      ),
    );

    expect(find.byKey(const Key("credential_detail_deprecated")), findsNothing);
  });

  testWidgets("an expired card that is still issued offers to get it again", (
    tester,
  ) async {
    await pump(
      tester,
      testCredential(
        type: "pbdf.sidn-pbdf.email",
        hash: "email",
        expiryDate: _inDays(-3),
        issueUrl: "https://example.com/issue",
      ),
    );

    expect(find.byKey(const Key("credential_detail_deprecated")), findsNothing);
    expect(find.byKey(const Key("credential_detail_reobtain")), findsOne);
  });

  test("irmago's `deprecated` is read on a card and on a candidate, and is "
      "false from an irmago that does not send it", () {
    Map<String, dynamic> json({bool? deprecated}) => {
      "credential_id": "pbdf.pbdf.idin",
      "hash": "h",
      "name": "iDIN",
      "issuer": {"id": "i", "name": "Issuer", "verified": true},
      "credential_instance_ids": <String, String>{},
      "batch_instance_counts_remaining": <String, int>{},
      "attributes": <dynamic>[],
      "revoked": false,
      "revocation_supported": false,
      "issue_url": null,
      "format": "idemix",
      "deprecated": ?deprecated,
    };
    expect(Credential.fromJson(json(deprecated: true)).deprecated, isTrue);
    expect(Credential.fromJson(json()).deprecated, isFalse);
    expect(
      SelectableCredentialInstance.fromJson(json(deprecated: true)).deprecated,
      isTrue,
    );
    expect(SelectableCredentialInstance.fromJson(json()).deprecated, isFalse);
  });
}

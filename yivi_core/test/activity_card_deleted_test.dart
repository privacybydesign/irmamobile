import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/log_entry.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/activity/widgets/activity_card.dart";
import "package:yivi_core/src/screens/activity/widgets/activity_detail_parts.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";
import "package:yivi_core/src/widgets/surfaces/party_avatar.dart";

import "helpers/credential_factory.dart";
import "support/onboarding_v2_harness.dart";

TrustedParty _party(String name) =>
    TrustedParty(id: name, name: name, url: null, parent: null, verified: true);

LogCredential _credential(String name) => LogCredential(
  credentialId: "pbdf.sidn-pbdf.$name",
  formats: const [CredentialFormat.idemix],
  name: name,
  issuer: _party("Issuer"),
  attributes: [stringAttr(name, "$name value")],
  revoked: false,
  revocationSupported: false,
);

LogInfo _removal(List<String> names) => LogInfo(
  id: "r",
  type: LogType.removal,
  time: DateTime(2026, 12, 11, 14, 5),
  issuanceLog: null,
  disclosureLog: null,
  signedMessageLog: null,
  removalLog: RemovalLog(credentials: [for (final n in names) _credential(n)]),
);

void main() {
  late IrmaRepository repo;

  setUp(() async {
    repo = IrmaRepository(
      client: RecordingBridge(),
      preferences: await freshPreferences(),
    );
  });
  tearDown(() => repo.close());

  Future<void> pump(WidgetTester tester, LogInfo log) => pumpHome(
    tester,
    repo: repo,
    overrides: [walletCardsProvider.overrideWithValue(const [])],
    home: Scaffold(
      body: ActivityCard(logEntry: log, onTap: () {}),
    ),
  );

  testWidgets("deleted cards: the row shows the cards, named, and no "
      "issuer (logo or name)", (tester) async {
    await pump(tester, _removal(["email"]));
    await tester.pump();
    final lead = find.byKey(const Key("activity_row_deleted_cards"));
    expect(lead, findsOneWidget);
    expect(
      find.descendant(of: lead, matching: find.byType(CredentialCardArt)),
      findsOneWidget,
    );
    expect(find.byType(ActivityPartyLogo), findsNothing);
    expect(find.byType(PartyAvatar), findsNothing);
    expect(find.text("email"), findsOneWidget);
    expect(find.text("Issuer"), findsNothing);
    // The cards are at the start only: no second row of them.
    expect(find.byType(ActivityCardThumbs), findsNothing);
  });

  testWidgets("two deleted cards: both at the start, both named", (
    tester,
  ) async {
    await pump(tester, _removal(["email", "mobile"]));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const Key("activity_row_deleted_cards")),
        matching: find.byType(CredentialCardArt),
      ),
      findsNWidgets(2),
    );
    expect(find.text("email, mobile"), findsOneWidget);
  });
}

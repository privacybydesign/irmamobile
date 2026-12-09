import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_riverpod/misc.dart" show Override;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/log_entry.dart";
import "package:yivi_core/src/models/protocol.dart";
import "package:yivi_core/src/providers/activity_providers.dart";
import "package:yivi_core/src/providers/preferences_provider.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/activity/widgets/activity_card.dart";
import "package:yivi_core/src/screens/data/credential_detail/card_activity_section.dart";
import "package:yivi_core/src/screens/data/credential_detail/credential_detail_screen.dart";
import "package:yivi_core/src/screens/home/widgets/home_tab.dart";
import "package:yivi_core/src/screens/session/issuance/issuer_source_line.dart";

import "helpers/credential_factory.dart";
import "support/onboarding_v2_harness.dart";

class _FixedOrder extends CredentialOrderController {
  _FixedOrder(this.items);
  final List<Credential> items;
  @override
  Future<List<Credential>> build() async => items;
}

final _card = testCredential(
  type: "pbdf.sidn-pbdf.email",
  hash: "email-card",
  name: "Email address",
  attributes: [stringAttr("email", "s.devries@werk.example")],
);

TrustedParty _party(String name) =>
    TrustedParty(id: name, name: name, url: null, parent: null, verified: true);

LogCredential _logged() => LogCredential(
  credentialId: "pbdf.sidn-pbdf.email",
  formats: const [CredentialFormat.idemix],
  name: "Email address",
  issuer: _party("Yivi"),
  attributes: [stringAttr("email", "s.devries@werk.example")],
  revoked: false,
  revocationSupported: false,
  hash: "email-card",
);

LogInfo _shared(String id, String who, DateTime time) => LogInfo(
  id: id,
  type: LogType.disclosure,
  time: time,
  issuanceLog: null,
  disclosureLog: DisclosureLog(
    protocol: Protocol.irma,
    credentials: [_logged()],
    verifier: _party(who),
  ),
  signedMessageLog: null,
  removalLog: null,
);

void main() {
  late IrmaRepository repo;
  late RecordingBridge bridge;
  final log = [
    for (var i = 0; i < 7; i++)
      _shared("e$i", "Shop $i", DateTime.utc(2026, 10, 20 - i, 12)),
  ];

  setUp(() async {
    bridge = RecordingBridge()
      ..respond = (event) => switch (event) {
        QueryLogsEvent() => LogPageEvent(
          requestId: event.requestId,
          page: LogPage(
            entries: log.take(event.query.limit ?? 20).toList(),
            counts: LogCounts(total: log.length, byType: const {}),
          ),
        ),
        ListPartiesEvent() => PartiesEvent(
          requestId: event.requestId,
          parties: [
            for (final e in log)
              PartySummary(
                key: e.requestor!.id,
                party: e.requestor!,
                lastTime: e.time,
                count: 1,
                byType: const {LogType.disclosure: 1},
              ),
          ],
        ),
        _ => null,
      };
    repo = IrmaRepository(
      client: bridge,
      preferences: await freshPreferences(),
    );
  });
  tearDown(() async {
    await repo.close();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pump(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1400);
    addTearDown(tester.view.reset);
    await pumpHome(
      tester,
      repo: repo,
      overrides: <Override>[
        credentialOrderControllerProvider.overrideWith(
          () => _FixedOrder([_card]),
        ),
      ],
      home: SingleChildScrollView(
        child: CardActivitySection(credential: _card),
      ),
    );
    await settle(tester);
  }

  testWidgets("who issued the card: under its name Issued by, the issuer's "
      "logo, its trust badge and the name on one line when it fits; the "
      "issuer's page behind it", (tester) async {
    tester.view.devicePixelRatio = 1;
    // The test font draws every letter an em wide: wide enough for
    // the line to fit.
    tester.view.physicalSize = const Size(800, 2400);
    addTearDown(tester.view.reset);
    await pumpHome(
      tester,
      repo: repo,
      overrides: <Override>[
        // Not the default: the logo line, to see it.
        issuedLookProvider.overrideWithValue(IssuedLook.logo),
        credentialOrderControllerProvider.overrideWith(
          () => _FixedOrder([_card]),
        ),
      ],
      home: CredentialDetailPane(
        hash: _card.hash,
        onSwitch: (_) {},
        onDeleted: () {},
      ),
    );
    await settle(tester);

    expect(find.byKey(const Key("credential_detail_issuer")), findsNothing);
    final issuer = find.byKey(const Key("credential_detail_issuer_line"));
    expect(issuer, findsOneWidget);
    final line = tester.widget<Text>(
      find.descendant(
        of: issuer,
        matching: find.byWidgetPredicate(
          (w) => w is Text && w.textSpan != null,
        ),
      ),
    );
    final text = line.textSpan!.toPlainText();
    expect(text, startsWith("Issued by"));
    expect(text, contains(_card.issuer.name));
    expect(
      find.descendant(
        of: issuer,
        matching: find.byKey(const Key("issuance_source_issued_label")),
      ),
      findsNothing,
    );
    // Read out as who issued it.
    expect(
      tester.getSemantics(find.byKey(const Key("issuance_source"))).label,
      startsWith("Issued by ${_card.issuer.name}"),
    );
    expect(
      find.descendant(
        of: issuer,
        matching: find.byKey(const Key("issuance_source_badge")),
      ),
      findsOneWidget,
    );
    await tester.tap(issuer);
    await tester.pumpAndSettle();
    // The issuer's page, pushed over the card's details.
    expect(find.byKey(const Key("requestor_trust_page")), findsOneWidget);
  });

  testWidgets("when Issued by and the name don't fit on one line, Issued by "
      "goes above the logo and the name", (tester) async {
    await pumpHome(
      tester,
      repo: repo,
      home: Center(
        child: SizedBox(
          width: 160,
          child: IssuerSourceLine.issuer(
            issuer: _card.issuer,
            issued: true,
            onTap: () {},
          ),
        ),
      ),
    );
    await settle(tester);
    final label = find.byKey(const Key("issuance_source_issued_label"));
    expect(label, findsOneWidget);
    final logo = find.byKey(const Key("issuance_source_logo"));
    expect(
      tester.getRect(label).bottom,
      lessThanOrEqualTo(tester.getRect(logo).top),
    );
    final line = tester.widget<Text>(
      find.byWidgetPredicate((w) => w is Text && w.textSpan != null),
    );
    expect(line.textSpan!.toPlainText(), isNot(contains("Issued by")));
  });

  testWidgets("the text look too: when Issued by and the name don't fit on "
      "one line, Issued by goes above the name", (tester) async {
    await pumpHome(
      tester,
      repo: repo,
      home: Center(
        child: SizedBox(
          width: 120,
          child: IssuerSourceLine.issuer(
            issuer: _card.issuer,
            issued: true,
            look: IssuedLook.text,
            onTap: () {},
          ),
        ),
      ),
    );
    await settle(tester);
    final label = find.byKey(const Key("issuance_source_issued_label"));
    expect(label, findsOneWidget);
    final name = find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText().contains("Test issuer"),
    );
    expect(
      tester.getRect(label).bottom,
      lessThanOrEqualTo(tester.getRect(name).top),
    );
    expect(
      tester.widget<RichText>(name).text.toPlainText(),
      isNot(contains("Issued by")),
    );
  });

  for (final (look, text) in [
    (IssuedLook.text, "Issued by Test issuer"),
    (IssuedLook.name, "Test issuer"),
  ]) {
    testWidgets("the ${look.name} look (debugging): one line of text, no "
        "logo", (tester) async {
      await pumpHome(
        tester,
        repo: repo,
        home: Center(
          child: IssuerSourceLine.issuer(
            issuer: _card.issuer,
            issued: true,
            look: look,
            onTap: () {},
          ),
        ),
      );
      await settle(tester);
      final line = tester.widget<Text>(
        find.byWidgetPredicate((w) => w is Text && w.textSpan != null),
      );
      expect(line.textSpan!.toPlainText(), startsWith(text));
      expect(find.byKey(const Key("issuance_source_logo")), findsNothing);
      expect(
        find.byKey(const Key("issuance_source_issued_label")),
        findsNothing,
      );
    });
  }

  testWidgets("a card lists its newest five, with a summary", (tester) async {
    await pump(tester);

    // irmago is asked for this card's entries only.
    final query = bridge.dispatched.whereType<QueryLogsEvent>().last.query;
    expect(query.filter.credentialHash, "email-card");
    expect(query.limit, cardActivityLimit);

    expect(find.text("Shop 0"), findsOneWidget);
    expect(find.text("Shop 4"), findsOneWidget);
    expect(find.text("Shop 5"), findsNothing);
    expect(
      tester.getTopLeft(find.text("Shop 0")).dy,
      lessThan(tester.getTopLeft(find.text("Shop 1")).dy),
    );
    expect(
      find.textContaining("Shared 7 times with 7 parties"),
      findsOneWidget,
    );
    expect(find.text("See all (7)"), findsOneWidget);
  });

  testWidgets("the card's rows say only what happened, no fields or card "
      "pictures (the card is the page), with a chevron; the same row on the "
      "Activity tab shows both, without one", (tester) async {
    await pump(tester);
    expect(find.byType(ActivityCard), findsWidgets);
    expect(find.byType(ActivityCardThumbs), findsNothing);
    expect(find.text("Shared", findRichText: true), findsNWidgets(5));
    expect(find.textContaining(" · ", findRichText: true), findsNothing);
    // Among rows that only show something, the chevron says these open.
    expect(
      find.descendant(
        of: find.byType(ActivityCard),
        matching: find.byIcon(Icons.chevron_right_rounded),
      ),
      findsNWidgets(5),
    );

    await pumpHome(
      tester,
      repo: repo,
      overrides: <Override>[
        credentialOrderControllerProvider.overrideWith(
          () => _FixedOrder([_card]),
        ),
      ],
      home: ActivityCard(logEntry: log.first, onTap: () {}),
    );
    await settle(tester);
    expect(find.byType(ActivityCardThumbs), findsOneWidget);
    expect(
      find.textContaining("Shared · ", findRichText: true),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
  });

  testWidgets("a row opens the entry over the card; back returns", (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key("card_activity_e0")));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key("card_activity_entry")), findsOneWidget);

    await tester.tap(find.byKey(const Key("card_activity_entry_back")));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key("card_activity_entry")), findsNothing);
    expect(find.text("Shop 0"), findsOneWidget);
  });

  testWidgets("next to a pane the entry's close closes the entry only", (
    tester,
  ) async {
    // Held sideways the card is the pane's pick, not a page: the close has
    // no card to close. A pop of the home page (as Android's back) would
    // send the app to the background.
    var homePops = 0;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(844, 390);
    addTearDown(tester.view.reset);
    await pumpHome(
      tester,
      repo: repo,
      overrides: <Override>[
        credentialOrderControllerProvider.overrideWith(
          () => _FixedOrder([_card]),
        ),
      ],
      home: PopScope(
        canPop: false,
        onPopInvokedWithResult: (_, _) => homePops++,
        child: SingleChildScrollView(
          child: CardActivitySection(credential: _card),
        ),
      ),
    );
    await settle(tester);

    await tester.tap(find.byKey(const Key("card_activity_e0")));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key("card_activity_entry_close")));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key("card_activity_entry")), findsNothing);
    expect(find.text("Shop 0"), findsOneWidget);
    expect(homePops, 0);
  });

  testWidgets("See all opens Activity, asking about this card", (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key("card_activity_see_all")));
    await settle(tester);
    expect(_tabs(tester).read(homeTabProvider), HomeTab.activity);

    final last = bridge.dispatched.whereType<QueryLogsEvent>().last.query;
    expect(last.filter.credentialHash, "email-card");
    expect(last.limit, activityPageSize);
  });
}

/// The provider container the app under test reads its tab from.
ProviderContainer _tabs(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp).first));

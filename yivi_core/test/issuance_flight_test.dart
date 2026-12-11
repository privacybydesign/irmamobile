import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/providers/credentials_provider.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/data/data_tab.dart";
import "package:yivi_core/src/screens/data/wallet/issuance_flight.dart";
import "package:yivi_core/src/screens/home/widgets/home_tab.dart";
import "package:yivi_core/src/screens/session/result/issuance_success_screen.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";
import "package:yivi_core/src/widgets/flight/flight.dart";

import "helpers/credential_factory.dart";
import "support/onboarding_v2_harness.dart";

class _FixedOrder extends CredentialOrderController {
  _FixedOrder(this.items);

  final List<Credential> items;

  @override
  Future<List<Credential>> build() async => items;
}

final _received = testCredential(type: "pbdf.sidn-pbdf.email", hash: "new");
final _older = [
  testCredential(type: "pbdf.gemeente.personalData", hash: "old1"),
  testCredential(type: "pbdf.sidn-pbdf.mobilenumber", hash: "old2"),
];

void main() {
  late IrmaRepository repo;

  setUp(() async {
    repo = IrmaRepository(
      client: RecordingBridge(),
      preferences: await freshPreferences(),
    );
  });
  tearDown(() async {
    IssuanceFlight.reset();
    await repo.close();
  });

  final sourceKey = GlobalKey(debugLabel: "source");
  final otherKey = GlobalKey(debugLabel: "other");
  late BuildContext sourceContext;

  /// The data tab with, on top of it, the success screen's card that the
  /// flight starts from.
  Future<void> pump(
    WidgetTester tester, {
    required List<Credential> wallet,
    bool reduceMotion = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1200);
    addTearDown(tester.view.reset);
    await pumpHome(
      tester,
      repo: repo,
      overrides: [
        credentialsProvider.overrideWith(
          (ref) => Stream.value((credentials: wallet, problematic: [])),
        ),
        credentialOrderControllerProvider.overrideWith(
          () => _FixedOrder(wallet),
        ),
      ],
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reduceMotion),
          child: Stack(
            children: [
              Positioned.fill(child: DataTab()),
              Positioned(
                left: 40,
                top: 700,
                child: Builder(
                  builder: (context) {
                    sourceContext = context;
                    return CredentialCardArt(
                      key: sourceKey,
                      credential: _received,
                      width: 300,
                    );
                  },
                ),
              ),
              // Another received card, under the first on "Success".
              Positioned(
                left: 60,
                top: 680,
                child: CredentialCardArt(
                  key: otherKey,
                  credential: _older.first,
                  width: 300,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await settle(tester);
    await tester.pumpAndSettle();
  }

  Finder tile(Credential c) => find.byKey(Key("${c.credentialId}_tile"));
  final flyingCard = find.byKey(const Key("issuance_flight_card"));

  bool hidden(WidgetTester tester, Credential c) => tester
      .widgetList<Opacity>(
        find.ancestor(of: tile(c), matching: find.byType(Opacity)),
      )
      .any((o) => o.opacity == 0);

  testWidgets("stack: flies into the first slot, the others make room", (
    tester,
  ) async {
    await pump(tester, wallet: [_received, ..._older]);
    _tabs(tester).read(homeTabProvider.notifier).select(HomeTab.activity);

    final firstSlot = tester.getTopLeft(tile(_received));
    final secondSlot = tester.getTopLeft(tile(_older.first));
    expect(
      IssuanceFlight.start(
        sourceContext,
        received: _received,
        source: sourceKey,
      ),
      isTrue,
    );
    await tester.pump();
    expect(_tabs(tester).read(homeTabProvider), HomeTab.data);

    // It starts on the success card, and the list has not made room yet.
    expect(tester.getTopLeft(flyingCard), const Offset(40, 700));
    expect(tile(_received), findsNothing);
    expect(tester.getTopLeft(tile(_older.first)), firstSlot);

    // From 190 ms, as it is picked up, the new card is in the list,
    // hidden, and the others slide down: as for a card dragged there, past
    // all of its place, so it lands on none of them.
    await tester.pump(const Duration(milliseconds: 200));
    expect(tile(_received), findsOneWidget);
    expect(hidden(tester, _received), isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    final card = tester.getSize(tile(_received)).height;
    final made = tester.getTopLeft(tile(_older.first)).dy;
    expect(made, greaterThan(firstSlot.dy + card));
    expect(made, greaterThan(secondSlot.dy));
    final under = tester.getTopLeft(tile(_older.last)).dy;
    expect(under - made, closeTo(secondSlot.dy - firstSlot.dy, 0.5));

    // After the 950 ms flight the real card shows on the first slot; the
    // copy goes two frames later.
    await tester.pump(const Duration(milliseconds: 260));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(flyingCard, findsNothing);
    expect(IssuanceFlight.state.value, isNull);
    expect(hidden(tester, _received), isFalse);
    expect(tester.getTopLeft(tile(_received)), firstSlot);

    // Then the others close up over it.
    expect(tester.getTopLeft(tile(_older.first)).dy, made);
    await tester.pump(const Duration(milliseconds: 120));
    final closing = tester.getTopLeft(tile(_older.first)).dy;
    expect(closing, lessThan(made));
    expect(closing, greaterThan(secondSlot.dy));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(tile(_older.first)), secondSlot);
  });

  testWidgets("reduce motion: nothing flies, the session closes as usual", (
    tester,
  ) async {
    await pump(tester, wallet: [_received, ..._older], reduceMotion: true);

    expect(
      IssuanceFlight.start(
        sourceContext,
        received: _received,
        source: sourceKey,
      ),
      isFalse,
    );
    await tester.pump();
    expect(flyingCard, findsNothing);
    expect(tile(_received), findsOneWidget);
    expect(IssuanceFlight.state.value, isNull);
  });

  testWidgets("from the Add data sheet: the card that leads the wallet flies", (
    tester,
  ) async {
    await pump(tester, wallet: [_received, ..._older]);

    // Of several received cards, the one that is first in the wallet.
    expect(
      IssuanceFlight.startFirstOf(
        sourceContext,
        received: [_older.last, _received],
        sources: [GlobalKey(), sourceKey],
        curtain: false,
      ),
      isTrue,
    );
    await tester.pump();
    expect(tester.getTopLeft(flyingCard), const Offset(40, 700));
    await tester.pumpAndSettle();
    expect(flyingCard, findsNothing);
    expect(tile(_received), findsOneWidget);
    expect(hidden(tester, _received), isFalse);
  });

  testWidgets("the other received cards fly along to their own place, "
      "hidden there until they land", (tester) async {
    await pump(tester, wallet: [_received, ..._older]);
    final other = _older.first;
    expect(
      IssuanceFlight.startFirstOf(
        sourceContext,
        received: [_received, other],
        sources: [sourceKey, otherKey],
        curtain: false,
      ),
      isTrue,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(IssuanceFlight.along.value, {other.hash});
    expect(hidden(tester, other), isTrue);
    // A card that did not come along stays as it was.
    expect(hidden(tester, _older.last), isFalse);
    await tester.pumpAndSettle();
    expect(IssuanceFlight.along.value, isEmpty);
    expect(hidden(tester, other), isFalse);
    expect(Flight.isFlying, isFalse);
  });

  testWidgets("from the Add data sheet with reduce motion: nothing at all", (
    tester,
  ) async {
    await pump(tester, wallet: [_received, ..._older], reduceMotion: true);
    expect(
      IssuanceFlight.startFirstOf(
        sourceContext,
        received: [_received],
        sources: [sourceKey],
        curtain: false,
      ),
      isFalse,
    );
    await tester.pump();
    expect(flyingCard, findsNothing);
    expect(IssuanceFlight.state.value, isNull);
  });

  testWidgets("no flight when the new card is not the first one", (
    tester,
  ) async {
    // Re-issued in place: the instance keeps its old position.
    await pump(tester, wallet: [..._older, _received]);

    expect(
      IssuanceFlight.start(
        sourceContext,
        received: _received,
        source: sourceKey,
      ),
      isFalse,
    );
    await tester.pump();
    expect(flyingCard, findsNothing);
    expect(IssuanceFlight.state.value, isNull);
  });

  testWidgets("Done closes as usual when the card cannot fly", (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1200);
    addTearDown(tester.view.reset);
    var dismissed = 0;
    // An empty wallet: the received card is not in the list to fly to.
    await pumpHome(
      tester,
      repo: repo,
      overrides: [
        credentialOrderControllerProvider.overrideWith(
          () => _FixedOrder(const []),
        ),
      ],
      home: IssuanceSuccessScreen(
        credentials: [_received],
        flyHome: true,
        onDismiss: (_) => dismissed++,
      ),
    );
    await settle(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key("ok_button")));
    await tester.pump();
    expect(dismissed, 1);
    expect(flyingCard, findsNothing);
  });
}

/// The provider container the app under test reads its tab from.
ProviderContainer _tabs(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp).first));

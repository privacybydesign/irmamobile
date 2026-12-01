import "package:flutter_riverpod/misc.dart" show Override;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/data/card_transition/card_transition.dart";
import "package:yivi_core/src/screens/data/credential_detail/credential_detail_screen.dart";
import "package:yivi_core/src/widgets/sheet/pull_to_dismiss_physics.dart";

import "helpers/credential_factory.dart";
import "support/card_details_host.dart";
import "support/onboarding_v2_harness.dart";

class _FixedOrder extends CredentialOrderController {
  _FixedOrder(this.items);
  final List<Credential> items;
  @override
  Future<List<Credential>> build() async => items;
}

final _card = testCredential(
  type: "pbdf.sidn-pbdf.email",
  hash: "email",
  name: "Email address",
  // Enough to scroll.
  attributes: [
    stringAttr("email", "s.devries@werk.example"),
    for (var i = 0; i < 20; i++) stringAttr("extra$i", "value $i"),
  ],
);

/// iOS bounces at the top, Android stretches: the pull works on both.
final _platforms = TargetPlatformVariant(const {
  TargetPlatform.iOS,
  TargetPlatform.android,
});

void main() {
  late IrmaRepository repo;

  setUp(() async {
    repo = IrmaRepository(
      client: RecordingBridge(),
      preferences: await freshPreferences(),
    );
  });
  tearDown(() => repo.close());

  final host = CardDetailsHost();

  Future<void> openDetail(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await pumpHome(
      tester,
      repo: repo,
      overrides: <Override>[
        credentialOrderControllerProvider.overrideWith(
          () => _FixedOrder([_card]),
        ),
      ],
      home: host.build(),
    );
    await settle(tester);
    host.open("email");
    await tester.pumpAndSettle();
    expect(find.byType(CredentialDetailScreen), findsOneWidget);
  }

  testWidgets("pulling down at the top dismisses the page", (tester) async {
    await openDetail(tester);

    await tester.drag(
      find.byType(ListView),
      const Offset(0, 260),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();

    expect(find.byType(CredentialDetailScreen), findsNothing);
  }, variant: _platforms);

  testWidgets("swiping to the right dismisses the page", (tester) async {
    await openDetail(tester);

    await tester.drag(
      find.byType(ListView),
      const Offset(200, 0),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();

    expect(find.byType(CredentialDetailScreen), findsNothing);
  }, variant: _platforms);

  testWidgets("a short swipe springs back", (tester) async {
    await openDetail(tester);
    final list = find.byType(ListView);
    final start = tester.getTopLeft(list);

    final gesture = await tester.startGesture(tester.getCenter(list));
    for (var i = 0; i < 4; i++) {
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
    }
    // The page follows the finger.
    expect(tester.getTopLeft(list).dx, greaterThan(start.dx + 40));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byType(CredentialDetailScreen), findsOneWidget);
    expect(tester.getTopLeft(list), start);
  }, variant: _platforms);

  testWidgets("a drag that starts scrolled down only scrolls, past the top "
      "too", (tester) async {
    await openDetail(tester);
    final list = find.byType(ListView);
    final top = tester.getTopLeft(list);
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)),
        )
        .position;
    position.jumpTo(200);
    await tester.pump();

    // One drag down: back to the top and on, far enough to dismiss.
    final gesture = await tester.startGesture(tester.getCenter(list));
    for (var i = 0; i < 12; i++) {
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump();
    }
    // At the top, or bouncing past it on iOS.
    expect(position.pixels, lessThanOrEqualTo(position.minScrollExtent));
    // The page did not move down: no pull, only the usual stretch.
    expect(tester.getTopLeft(list), top);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byType(CredentialDetailScreen), findsOneWidget);
  }, variant: _platforms);

  testWidgets("scrolled down: the band comes in behind the close button, "
      "which stays put", (tester) async {
    await openDetail(tester);
    final close = find.byKey(const Key("credential_detail_done"));
    final corner = tester.getRect(close);
    tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          ),
        )
        .position
        .jumpTo(300);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key("scroll_edge_band")), findsOneWidget);
    expect(tester.getRect(close), corner);
  });

  testWidgets("scrolled so far down that the card is not built, closing "
      "still takes the card back", (tester) async {
    await openDetail(tester);
    final position = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          ),
        )
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    final transition = host.current!;
    // The list dropped the card at its top.
    expect(transition.cardKey.currentContext, isNull);

    await tester.tap(find.byKey(const Key("credential_detail_done")));
    await tester.pump();
    // It comes back from just above the screen, alone on the page.
    expect(transition.pickedRect.bottom, closeTo(0, 1));
    expect(transition.detailsOpacity, 0);
    await tester.pump(const Duration(milliseconds: 100));
    // Not gone at once: the card is on its way back.
    expect(host.current, same(transition));
    expect(transition.phase, TransitionPhase.closing);
    expect(position.pixels, position.minScrollExtent);
    await tester.pumpAndSettle();
    expect(host.current, isNull);
  });

  testWidgets("a short pull springs back", (tester) async {
    await openDetail(tester);
    final top = tester.getTopLeft(find.byType(ListView));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ListView)),
    );
    await gesture.moveBy(const Offset(0, 20));
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump();
    // The page follows the finger.
    expect(tester.getTopLeft(find.byType(ListView)).dy, greaterThan(top.dy));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byType(CredentialDetailScreen), findsOneWidget);
    expect(tester.getTopLeft(find.byType(ListView)), top);
  }, variant: _platforms);

  test("scrolled down, a drag scrolls; only at the top it pulls", () {
    final pull = ValueNotifier<double>(0);
    final physics = PullToDismissPhysics(
      pull: pull,
      canPull: () => true,
      onRelease: (_) {},
    );
    FixedScrollMetrics at(double pixels) => FixedScrollMetrics(
      minScrollExtent: 0,
      maxScrollExtent: 1000,
      pixels: pixels,
      viewportDimension: 800,
      axisDirection: AxisDirection.down,
      devicePixelRatio: 1,
    );

    // Scrolled down: dragging down scrolls back up, no pull.
    expect(physics.applyPhysicsToUserOffset(at(300), 40), 40);
    expect(pull.value, 0);

    // At the top: dragging down pulls instead of scrolling.
    expect(physics.applyPhysicsToUserOffset(at(0), 40), 0);
    expect(pull.value, greaterThan(0));

    // Dragging back up takes the pull away first.
    physics.applyPhysicsToUserOffset(at(0), -1000);
    expect(pull.value, 0);
  });
}

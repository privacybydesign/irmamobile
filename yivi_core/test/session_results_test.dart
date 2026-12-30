import "package:flutter_riverpod/misc.dart" show Override;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/log_entry.dart";
import "package:yivi_core/src/models/return_url.dart";
import "package:yivi_core/src/models/session_state.dart";
import "package:yivi_core/src/providers/irma_repository_provider.dart";
import "package:yivi_core/src/providers/preferences_provider.dart";
import "package:yivi_core/src/providers/session_state_provider.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/session/call_info_screen.dart";
import "package:yivi_core/src/screens/session/models/session_outcome.dart";
import "package:yivi_core/src/screens/session/pairing_required.dart";
import "package:yivi_core/src/screens/session/requestor/party_hero.dart";
import "package:yivi_core/src/screens/session/requestor/requestor_card.dart";
import "package:yivi_core/src/screens/session/result/disclosure_feedback_screen.dart";
import "package:yivi_core/src/screens/session/result/done_flight.dart";
import "package:yivi_core/src/screens/session/result/issuance_success_screen.dart";
import "package:yivi_core/src/screens/session/result/received_card_pile.dart";
import "package:yivi_core/src/screens/session/session_screen.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";
import "package:yivi_core/src/widgets/credential_card/received_check.dart";
import "package:yivi_core/src/widgets/flight/flight.dart";

import "helpers/credential_factory.dart";
import "missing_data_fixtures.dart";
import "support/devices.dart";
import "support/onboarding_v2_harness.dart";
import "support/pump_translated.dart";
import "support/test_app.dart";
import "support/wallet.dart";

// The screens at the end of a session: cards added (also inside a
// request), shared, the call screen and the pairing code.

/// The big cards of the done screen's pile (the small ones are 58 wide).
final _bigCards = find.byWidgetPredicate(
  (w) => w is CredentialCardArt && w.width == 260,
);

/// The small cards on the logo's corner at the end.
Finder _smallCards() => find.descendant(
  of: find.byKey(const Key("share_done_minis")),
  matching: find.byType(CredentialCardArt),
);

/// The repository and preferences a whole [SessionScreen] needs.
Future<List<Override>> _app() async {
  final prefs = await freshPreferences();
  final repo = IrmaRepository(client: RecordingBridge(), preferences: prefs);
  addTearDown(repo.close);
  return [
    preferencesProvider.overrideWithValue(prefs),
    irmaRepositoryProvider.overrideWithValue(repo),
  ];
}

Attribute _value(String path, String name, String value) => Attribute(
  claimPath: [path],
  displayName: name,
  value: AttributeValue(type: AttributeType.string, string: value),
);

SelectableCredentialInstance _shared(
  String id,
  String name, {
  int? left,
  List<Attribute> attributes = const [],
}) => SelectableCredentialInstance(
  credentialId: id,
  hash: "hash-$id",
  name: name,
  issuer: testParty("Yivi"),
  format: CredentialFormat.idemix,
  attributes: attributes,
  revoked: false,
  revocationSupported: false,
  batchInstanceCountRemaining: left,
);

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  List<Override> overrides = const [],
  bool settle = true,
}) async {
  await pumpTranslated(
    tester,
    testApp(
      home,
      overrides: [
        credentialOrderControllerProvider.overrideWith(FixedOrder.new),
        ...overrides,
      ],
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(seconds: 1));
  }
}

/// The scale the check [key] is drawn at.
double _checkScale(WidgetTester tester, Key key) => tester
    .widget<Transform>(
      find
          .ancestor(of: find.byKey(key), matching: find.byType(Transform))
          .first,
    )
    .transform
    .storage[0];

void main() {
  testWidgets("the check pops on past its size and back, after its wait", (
    tester,
  ) async {
    const key = Key("check");
    await tester.pumpWidget(
      testApp(
        const ReceivedCheckPop(
          after: Duration(milliseconds: 600),
          child: ReceivedCheck(key: key),
        ),
      ),
    );
    // The app loads its words first: the wait counts from the check's frame.
    while (find.byKey(key).evaluate().isEmpty) {
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 600));
    expect(_checkScale(tester, key), moreOrLessEquals(0, epsilon: 0.001));
    await tester.pump(const Duration(milliseconds: 177));
    expect(_checkScale(tester, key), moreOrLessEquals(1.053, epsilon: 0.002));
    await tester.pump(const Duration(milliseconds: 143));
    expect(_checkScale(tester, key), 1);
  });

  group("cards added", () {
    testWidgets("one card on its own: its name, and OK", (tester) async {
      await _pump(
        tester,
        IssuanceSuccessScreen(
          credentials: [missingDataCredential("email")],
          onDismiss: () {},
        ),
      );

      expect(find.text("Cred email has been added to Yivi."), findsOneWidget);
      expect(find.byKey(const Key("received_check")), findsOneWidget);
      expect(find.byType(ReceivedCardPile), findsNothing);
      expect(find.text("OK"), findsOneWidget);
    });

    testWidgets("several cards: the pile with one check", (tester) async {
      await _pump(
        tester,
        IssuanceSuccessScreen(
          credentials: [missingDataCredential("a"), missingDataCredential("b")],
          onDismiss: () {},
        ),
      );

      expect(find.byType(ReceivedCardPile), findsOneWidget);
      expect(find.byKey(const Key("received_check")), findsOneWidget);
      expect(
        find.text("These 2 cards have been added to Yivi."),
        findsOneWidget,
      );
    });

    testWidgets("a pile of more than four cards is as high as one of four", (
      tester,
    ) async {
      Future<double> heightOf(int n) async {
        await _pump(
          tester,
          IssuanceSuccessScreen(
            key: ValueKey(n),
            credentials: [
              for (var i = 0; i < n; i++) missingDataCredential("c$i"),
            ],
            onDismiss: () {},
          ),
        );
        return tester.getSize(find.byKey(const Key("card_pile"))).height;
      }

      final four = await heightOf(4);
      expect(await heightOf(3), four - ReceivedCardPile.step);
      expect(await heightOf(10), moreOrLessEquals(four, epsilon: 0.01));
      expect(
        ReceivedCardPile.stepFor(10),
        moreOrLessEquals(78 / 9, epsilon: 0.001),
      );
      // The check stays on the front card's corner.
      final check = tester.getRect(find.byKey(const Key("received_check")));
      final front = tester.getRect(
        find
            .descendant(
              of: find.byType(ReceivedCardPile),
              matching: find.byType(CredentialCardArt),
            )
            .last,
      );
      expect(check.center.dy, moreOrLessEquals(front.top + 10, epsilon: 8));
    });

    testWidgets("sideways beside a side panel: the pile and its check stay "
        "in the panel", (tester) async {
      // An iPhone Duo unfolded, held sideways: the control bar at the right.
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = unfoldedSideways
        ..padding = unfoldedSidewaysInsets;
      addTearDown(tester.view.reset);
      await _pump(
        tester,
        IssuanceSuccessScreen(
          credentials: [missingDataCredential("a"), missingDataCredential("b")],
          onDismiss: () {},
        ),
      );

      final panel = tester.getRect(find.byKey(const Key("result_panel")));
      final check = tester.getRect(find.byKey(const Key("received_check")));
      expect(check.right, lessThanOrEqualTo(panel.right));
      // On the corner of the front card, as on a single card.
      final front = tester.getRect(
        find
            .descendant(
              of: find.byType(ReceivedCardPile),
              matching: find.byType(CredentialCardArt),
            )
            .last,
      );
      expect(check.center.dx, moreOrLessEquals(front.right - 14, epsilon: 8));
      expect(check.center.dy, moreOrLessEquals(front.top + 10, epsilon: 8));
    });

    testWidgets("inside a request: next comes the request", (tester) async {
      var dismissed = 0;
      await _pump(
        tester,
        IssuanceSuccessScreen(
          credentials: [missingDataCredential("email")],
          backTo: "Webshop",
          onDismiss: () => dismissed++,
        ),
      );

      expect(
        find.text(
          "The card is now in your app. Go back to Webshop to continue.",
        ),
        findsOneWidget,
      );
      await tester.tap(find.text("Go back to Webshop"));
      expect(dismissed, 1);
    });

    testWidgets("a nested session shows it, with its request's requestor", (
      tester,
    ) async {
      const nestedId = 2;
      await _pump(
        tester,
        const SessionScreen(sessionId: nestedId, hasUnderlyingSession: true),
        overrides: [
          ...(await tester.runAsync(_app))!,
          sessionStateProvider(nestedId).overrideWith(
            (ref) => Stream.value(
              SessionState(
                id: nestedId,
                protocol: "irma",
                type: SessionType.issuance,
                status: SessionStatus.success,
                requestor: testParty("Issuer"),
                offeredCredentials: [missingDataCredential("email")],
              ),
            ),
          ),
          underlyingDisclosureProvider(
            nestedId,
          ).overrideWith((ref) => Stream.value(testSession(missing: const []))),
        ],
      );

      expect(find.byType(IssuanceSuccessScreen), findsOneWidget);
      expect(find.text("Go back to Test Verifier"), findsOneWidget);
    });
  });

  group("shared", () {
    Future<void> pump(
      WidgetTester tester, {
      List<SelectableCredentialInstance> shared = const [],
      bool signature = false,
      String? message,
      bool onOtherDevice = false,
      String? returnHost,
      VoidCallback? onReturn,
      bool goBackYourself = false,
      VoidCallback? onBackToWebsite,
      VoidCallback? onDone,
      VoidCallback? onContinue,
      List<Credential> received = const [],
      bool settle = true,
    }) => _pump(
      tester,
      settle: settle,
      DisclosureFeedbackScreen(
        requestor: testParty("Webshop"),
        isSignatureSession: signature,
        message: message,
        next: returnHost != null
            ? ReturnTo(returnHost, ReturnURL.parse("https://$returnHost")!)
            : onBackToWebsite != null
            ? const BackToWebsite()
            : goBackYourself
            ? const GoBackYourself()
            : onOtherDevice
            ? const OtherDevice()
            : null,
        onNext: onReturn ?? onBackToWebsite,
        shared: shared,
        onDismiss: () => onDone?.call(),
        onContinue: onContinue,
        received: received,
      ),
    );

    final email = _shared(
      "email",
      "Email address",
      attributes: [_value("email", "Email address", "anna@example.com")],
    );

    testWidgets("before a follow-up request: Verder, no way back", (
      tester,
    ) async {
      var more = 0;
      await pump(
        tester,
        shared: [email],
        returnHost: "shop.example",
        onContinue: () => more++,
      );
      expect(
        find.textContaining("Webshop has another request."),
        findsOneWidget,
      );
      expect(find.byKey(const Key("ok_button")), findsNothing);
      await tester.tap(find.byKey(const Key("share_done_continue")));
      expect(more, 1);
    });

    testWidgets("share and receive: the card that came in", (tester) async {
      await pump(
        tester,
        shared: [email],
        received: [missingDataCredential("diploma")],
      );
      expect(
        find.textContaining(
          "is now in your app. You'll find this in Activity.",
        ),
        findsOneWidget,
      );
    });

    testWidgets("with whom, the card handed to their logo, and Done", (
      tester,
    ) async {
      var done = 0;
      await pump(tester, shared: [email], onDone: () => done++);

      // Handed over: no card left in the pile, the check on the logo, the
      // card small on its corner.
      final handover = find.byKey(const Key("share_done_handover"));
      expect(handover, findsOneWidget);
      expect(find.descendant(of: handover, matching: _bigCards), findsNothing);
      expect(_smallCards(), findsOneWidget);
      expect(
        find.descendant(
          of: handover,
          matching: find.byKey(const Key("share_done_check")),
        ),
        findsOneWidget,
      );
      expect(find.text("Shared with Webshop"), findsOneWidget);
      expect(
        find.text(
          "Email address has been shared. You'll find this in Activity.",
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key("share_done_next")), findsNothing);
      await tester.tap(find.byKey(const Key("ok_button")));
      expect(done, 1);
    });

    final five = [
      for (final n in ["one", "two", "three", "four", "five"]) _shared(n, n),
    ];

    testWidgets("five cards: all five in the stack, then all five handed "
        "over, the front one first, and all five back small", (tester) async {
      await pump(tester, shared: five, settle: false);
      final handover = find.byKey(const Key("share_done_handover"));
      List<String> left() => [
        for (final e
            in find.descendant(of: handover, matching: _bigCards).evaluate())
          (e.widget as CredentialCardArt).credential.name,
      ];
      expect(left(), hasLength(5));
      expect(find.byKey(const Key("share_done_check")), findsNothing);
      // One at a time, the front one first; the check once all are in.
      final counts = <int>[5];
      while (left().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 50));
        final n = left().length;
        if (n != counts.last) {
          counts.add(n);
          if (n == 4) expect(left(), isNot(contains("one")));
        }
      }
      expect(counts, [5, 4, 3, 2, 1, 0]);
      expect(_smallCards(), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("share_done_check")), findsOneWidget);
      // All five come back small on the logo's corner, the front one on
      // top, each a little further up and to the right than the one before.
      final small = [
        for (final e in _smallCards().evaluate())
          (e.widget as CredentialCardArt).credential.name,
      ];
      expect(small, ["five", "four", "three", "two", "one"]);
      final lefts = [
        for (final e in _smallCards().evaluate())
          tester.getRect(find.byWidget(e.widget)).center.dx,
      ];
      for (var i = 1; i < lefts.length; i++) {
        expect(lefts[i], lessThan(lefts[i - 1]));
      }
      expect(find.textContaining("5 cards"), findsOneWidget);
    });

    test("the small cards: three as drawn; more each further up and to "
        "the right, within 30 of the front card", () {
      const three = [(0.0, 0.0, -8.0), (6.0, -6.0, -1.0), (11.0, -11.0, 6.0)];
      for (var i = 0; i < 3; i++) {
        final p = miniPlace(three, i, 3);
        expect((p.dx, p.dy, p.turn), three[i]);
      }
      for (final count in [5, 8, 12]) {
        final places = [
          for (var i = 0; i < count; i++) miniPlace(three, i, count),
        ];
        expect(places.first.dx, 0);
        for (var i = 1; i < count; i++) {
          expect(places[i].dx, greaterThan(places[i - 1].dx));
          expect(places[i].dy, lessThan(places[i - 1].dy));
        }
        expect(places.last.dx, lessThanOrEqualTo(30));
      }
    });

    testWidgets("five cards on a signed message: all five in the stack on "
        "the paper", (tester) async {
      await pump(tester, signature: true, message: "I agree", shared: five);
      expect(
        find.descendant(
          of: find.byKey(const Key("share_done_paper")),
          matching: find.byType(CredentialCardArt),
        ),
        findsNWidgets(5),
      );
      expect(find.textContaining("You signed this message."), findsOneWidget);
    });

    testWidgets("with less motion nothing flies in from the share screen, "
        "and the logo and the cards are there at once", (tester) async {
      addTearDown(DoneFlight.reset);
      addTearDown(Flight.reset);
      final was = GlobalKey();
      await _pump(
        tester,
        Builder(
          builder: (context) => Stack(
            children: [
              Positioned(
                left: 30,
                top: 300,
                child: SizedBox(key: was, width: 52, height: 52),
              ),
              Positioned(
                left: 0,
                top: 0,
                child: TextButton(
                  key: const Key("share"),
                  onPressed: () {
                    DoneFlight.capture(context, logoKey: was);
                    Navigator.of(context).push(
                      PageRouteBuilder<void>(
                        transitionDuration: Duration.zero,
                        pageBuilder: (context, _, _) => MediaQuery(
                          data: MediaQuery.of(
                            context,
                          ).copyWith(disableAnimations: true),
                          child: DisclosureFeedbackScreen(
                            requestor: testParty("Webshop"),
                            shared: [email],
                            onDismiss: () {},
                          ),
                        ),
                      ),
                    );
                  },
                  child: const Text("Share"),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.byKey(const Key("share")));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key("done_logo_flight")), findsNothing);
      expect(Flight.hidden.value, isEmpty);
    });

    testWidgets("from the share screen the logo flies in from where it was, "
        "and lands on its place above the cards", (tester) async {
      addTearDown(DoneFlight.reset);
      final was = GlobalKey();
      await _pump(
        tester,
        Builder(
          builder: (context) => Stack(
            children: [
              Positioned(
                left: 30,
                top: 300,
                child: SizedBox(key: was, width: 52, height: 52),
              ),
              Positioned(
                left: 0,
                top: 0,
                child: TextButton(
                  key: const Key("share"),
                  onPressed: () {
                    DoneFlight.capture(context, logoKey: was);
                    Navigator.of(context).push(
                      PageRouteBuilder<void>(
                        transitionDuration: Duration.zero,
                        pageBuilder: (_, _, _) => DisclosureFeedbackScreen(
                          requestor: testParty("Webshop"),
                          shared: [email],
                          onDismiss: () {},
                        ),
                      ),
                    );
                  },
                  child: const Text("Share"),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.byKey(const Key("share")));
      await tester.pump();
      await tester.pump();
      final copy = find.byKey(const Key("done_logo_flight"));
      expect(copy, findsOneWidget);
      expect(tester.getRect(copy).topLeft, const Offset(30, 300));
      expect(tester.getRect(copy).width, 52);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      // Landed: the copy is gone, the logo 112 wide above the cards.
      expect(copy, findsNothing);
      final handover = tester.getRect(
        find.byKey(const Key("share_done_handover")),
      );
      expect(
        find.descendant(
          of: find.byKey(const Key("share_done_handover")),
          matching: _bigCards,
        ),
        findsOneWidget,
      );
      expect(handover.width, 300);
      await tester.pumpAndSettle();
    });

    testWidgets("the small cards sit on the logo's bottom left corner, the "
        "check on its bottom right", (tester) async {
      await pump(tester, shared: [email, _shared("age", "Age limits")]);
      final minis = tester.getRect(find.byKey(const Key("share_done_minis")));
      final check = tester.getRect(find.byKey(const Key("share_done_check")));
      expect(_smallCards(), findsNWidgets(2));
      expect(minis.right, lessThan(check.left));
      expect(minis.bottom, closeTo(check.bottom, 12));
    });

    testWidgets("the check on the logo pops on as every check", (tester) async {
      const key = Key("share_done_check");
      await pump(tester, shared: [email], settle: false);
      while (find.byKey(key).evaluate().isEmpty) {
        await tester.pump(const Duration(milliseconds: 1));
      }
      await tester.pump(const Duration(milliseconds: 176));
      expect(_checkScale(tester, key), moreOrLessEquals(1.053, epsilon: 0.002));
      await tester.pump(const Duration(milliseconds: 144));
      expect(_checkScale(tester, key), 1);
      await tester.pumpAndSettle();
    });

    testWidgets("on a signed message the check pops on once the signature is "
        "drawn", (tester) async {
      addTearDown(DoneFlight.reset);
      addTearDown(Flight.reset);
      await _pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            key: const Key("share"),
            onPressed: () {
              DoneFlight.capture(context);
              Navigator.of(context).push(
                PageRouteBuilder<void>(
                  transitionDuration: Duration.zero,
                  pageBuilder: (_, _, _) => DisclosureFeedbackScreen(
                    requestor: testParty("Webshop"),
                    isSignatureSession: true,
                    message: "I agree",
                    shared: [email],
                    onDismiss: () {},
                  ),
                ),
              );
            },
            child: const Text("Share"),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key("share")));
      await tester.pump();
      await tester.pump();
      expect(
        tester.widget<ReceivedCheckPop>(find.byType(ReceivedCheckPop)).after,
        const Duration(milliseconds: 2700),
      );
      await tester.pumpAndSettle();
    });

    testWidgets("more cards: how many", (tester) async {
      await pump(tester, shared: [email, _shared("age", "Age limits")]);
      expect(find.textContaining("2 cards have been shared."), findsOneWidget);
    });

    testWidgets("on another device: continue there", (tester) async {
      await pump(tester, shared: [email], onOtherDevice: true);

      expect(
        find.textContaining("Continue on your other device."),
        findsOneWidget,
      );
    });

    testWidgets("with a link back: Back to {host} is the button", (
      tester,
    ) async {
      var returned = 0;
      await pump(
        tester,
        shared: [email],
        returnHost: "webshop.example",
        onReturn: () => returned++,
      );

      expect(
        find.descendant(
          of: find.byKey(const Key("ok_button")),
          matching: find.text("Go back to webshop.example"),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key("ok_button")));
      expect(returned, 1);
    });

    testWidgets("Android without a link back: Back to the website", (
      tester,
    ) async {
      var back = 0;
      await pump(tester, shared: [email], onBackToWebsite: () => back++);

      expect(find.text("Go back to the website"), findsOneWidget);
      await tester.tap(find.byKey(const Key("ok_button")));
      expect(back, 1);
    });

    testWidgets("iOS without a link back: tap ◀ at the top left, no button", (
      tester,
    ) async {
      await pump(tester, shared: [email], goBackYourself: true);

      expect(find.text("Go back to the website"), findsOneWidget);
      expect(find.textContaining("Tap ◀"), findsOneWidget);
      // No browser named: they may have come from any app.
      expect(find.textContaining("Safari"), findsNothing);
      expect(find.byKey(const Key("ok_button")), findsNothing);
    });

    testWidgets("a signature: the message on paper, signed with the card", (
      tester,
    ) async {
      await pump(tester, shared: [email], signature: true, message: "I agree");

      expect(find.text("Signed for Webshop"), findsOneWidget);
      expect(find.byKey(const Key("share_done_paper")), findsOneWidget);
      expect(find.text("I agree"), findsOneWidget);
      expect(find.textContaining("You signed this message."), findsOneWidget);
      expect(find.byKey(const Key("share_done_signature")), findsOneWidget);
    });

    testWidgets("a short message: the whole sheet, the signature on it", (
      tester,
    ) async {
      for (final message in ["OK", "I agree with the terms of the lease."]) {
        await pump(tester, shared: [email], signature: true, message: message);
        final paper = tester.getRect(find.byKey(const Key("signed_message")));
        final signature = tester.getRect(
          find.byKey(const Key("share_done_signature")),
        );
        expect(paper.width, greaterThan(300));
        expect(paper.inflate(1).contains(signature.topLeft), isTrue);
        expect(paper.inflate(1).contains(signature.bottomRight), isTrue);
      }
    });

    testWidgets("a disclosure with an empty message: no paper", (tester) async {
      await pump(tester, shared: [email], message: "");

      expect(find.byKey(const Key("share_done_paper")), findsNothing);
      expect(find.byKey(const Key("signed_message")), findsNothing);
      expect(find.byKey(const Key("share_done_handover")), findsOneWidget);
    });

    testWidgets("nothing shared", (tester) async {
      await pump(tester);

      // The title, and the Close button.
      expect(find.text("Done"), findsOneWidget);
      expect(find.text("Close"), findsOneWidget);
      expect(
        find.text(
          "Webshop received no data from you. You can find this in Activity.",
        ),
        findsOneWidget,
      );
      // Their logo with the check, without cards, also not small.
      expect(find.byKey(const Key("share_done_check")), findsOneWidget);
      expect(find.byType(CredentialCardArt), findsNothing);
      expect(find.byKey(const Key("share_done_minis")), findsNothing);
    });

    testWidgets("a card's last use: no note, no chip", (tester) async {
      await pump(tester, shared: [_shared("age", "Age limits", left: 1)]);

      expect(find.byKey(const Key("share_done_last_use")), findsNothing);
      expect(find.byKey(const Key("shared_card_chip")), findsNothing);
    });
  });

  testWidgets("call: shared, now call, with the number", (tester) async {
    var called = 0;
    await _pump(
      tester,
      CallInfoScreen(
        otherParty: "Gemeente",
        address: "+31612345678",
        onContinue: () => called++,
      ),
    );

    expect(find.text("Shared. Now call Gemeente"), findsOneWidget);
    expect(find.text("+31612345678"), findsOneWidget);
    await tester.tap(find.text("Call Gemeente"));
    expect(called, 1);
    // It says nothing about what the other side sees.
    expect(
      find.text("Call to continue. You'll find this in Activity."),
      findsOneWidget,
    );
  });

  testWidgets("mail: shared, now mail, with the address", (tester) async {
    var mailed = 0;
    await _pump(
      tester,
      CallInfoScreen(
        otherParty: "Gemeente",
        address: "loket@gemeente.example",
        mail: true,
        onContinue: () => mailed++,
      ),
    );

    expect(find.byKey(const Key("mail_title")), findsOneWidget);
    expect(find.text("Shared. Now mail Gemeente"), findsOneWidget);
    expect(find.text("loket@gemeente.example"), findsOneWidget);
    expect(
      find.text("Send an e-mail to continue. You'll find this in Activity."),
      findsOneWidget,
    );
    await tester.tap(find.text("Mail Gemeente"));
    expect(mailed, 1);
  });

  testWidgets("pairing: who asks, and what the code is for", (tester) async {
    await _pump(
      tester,
      PairingRequired(
        pairingCode: "4827",
        requestor: testParty("Webshop"),
        onDismiss: () {},
      ),
      // The spinner waits for the website and never settles.
      settle: false,
    );

    expect(find.text("Enter this code on the website of"), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key("pairing_heading"))).data,
      "Webshop",
    );
    expect(
      find.textContaining("Webshop shows a field for it."),
      findsOneWidget,
    );
    expect(find.byKey(const Key("pairing_code_box_3")), findsOneWidget);
  });

  testWidgets("pairing: a requestor without a name is unknown", (tester) async {
    await _pump(
      tester,
      PairingRequired(
        pairingCode: "4827",
        requestor: testParty("", verified: false),
        onDismiss: () {},
      ),
      settle: false,
    );

    // The shield and the general instruction, not an empty card.
    expect(find.byType(PartyHero), findsNothing);
    expect(find.byIcon(Icons.verified_user_rounded), findsOneWidget);
    expect(find.textContaining("shows a field for it"), findsNothing);
    expect(find.byKey(const Key("pairing_code_box_3")), findsOneWidget);
  });

  testWidgets("pairing: a named requestor is the hero", (tester) async {
    await _pump(
      tester,
      PairingRequired(
        pairingCode: "4827",
        requestor: testParty("Webshop"),
        onDismiss: () {},
      ),
      settle: false,
    );
    expect(find.byType(PartyHero), findsOneWidget);
    expect(find.byType(RequestorCard), findsNothing);
    expect(find.byIcon(Icons.verified_user_rounded), findsNothing);
  });
}

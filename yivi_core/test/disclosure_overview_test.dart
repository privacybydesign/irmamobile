import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/session_state.dart";
import "package:yivi_core/src/models/session_user_interaction.dart";
import "package:yivi_core/src/providers/last_shared_provider.dart";
import "package:yivi_core/src/providers/session_state_provider.dart";
import "package:yivi_core/src/providers/session_user_choices_provider.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_keys.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_overview_page.dart";
import "package:yivi_core/src/screens/session/disclosure/flow_bar.dart";
import "package:yivi_core/src/screens/session/models/disclosure_plan_view.dart";
import "package:yivi_core/src/screens/session/requestor/requestor_card.dart";
import "package:yivi_core/src/widgets/credential_card/attribute_photo.dart";

import "disclosure_fixtures.dart";
import "support/test_app.dart";

const _id = 3;

SessionState _session(
  DisclosurePlan plan, {
  SessionType type = SessionType.disclosure,
  bool verified = true,
  String? message,
  List<Credential>? offered,
}) => SessionState(
  id: _id,
  protocol: "irma",
  type: type,
  status: SessionStatus.requestPermission,
  requestor: TrustedParty(
    id: "Webshop",
    name: "Webshop",
    url: null,
    parent: null,
    verified: verified,
  ),
  disclosurePlan: plan,
  messageToSign: message,
  offeredCredentials: offered,
);

class _Spy {
  final shares =
      <(List<ChoiceSelection>, List<SelectableCredentialInstance>)>[];
  final changes = <int?>[];
}

/// The overview of [state] in Dutch, on a phone.
Future<_Spy> _pump(
  WidgetTester tester,
  SessionState state, {
  DisclosureSelection? selection,
  Size size = const Size(390, 844),
  bool inFlow = false,
  bool reduceMotion = false,
}) async {
  final spy = _Spy();
  Widget page = DisclosureOverviewPage(
    session: state,
    onDismiss: () {},
    onClose: () {},
    onShare: (c, s) => spy.shares.add((c, s)),
    onChange: spy.changes.add,
  );
  // In the flow's bar, as the request shows it.
  if (inFlow) {
    final overview = page;
    page = FlowBarHost(
      builder: (context, observer) => Navigator(
        observers: [observer],
        pages: [MaterialPage<void>(child: overview)],
        onDidRemovePage: (_) {},
      ),
    );
  }
  if (reduceMotion) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  await pumpTestApp(
    tester,
    page,
    size: size,
    locale: const Locale("nl", "NL"),
    overrides: [
      sessionStateProvider(_id).overrideWith((ref) => Stream.value(state)),
      walletCardsProvider.overrideWithValue(const []),
      sharesOfProvider(_id).overrideWith(
        (ref) =>
            (_) => LastShared.never,
      ),
    ],
  );
  if (selection != null) {
    final n = ProviderScope.containerOf(
      tester.element(find.byType(DisclosureOverviewPage)),
    ).read(disclosureSelectionProvider(_id).notifier);
    for (final MapEntry(:key, :value) in selection.option.entries) {
      n.chooseOption(key, value);
    }
    for (final MapEntry(:key, :value) in selection.cards.entries) {
      n.chooseCards(key, value);
    }
    for (final i in selection.optionalOn) {
      n.share(i, on: true);
    }
  }
  await tester.pumpAndSettle();
  return spy;
}

Finder _inValues(String text) => find.descendant(
  of: find.byKey(DisclosureKeys.values),
  matching: find.text(text),
);

void main() {
  testWidgets("one list of names and values, no card names", (tester) async {
    await _pump(tester, _session(drie()));

    expect(
      find.text("Wil je deze gegevens delen met Webshop?"),
      findsOneWidget,
    );
    // The heading asks about it: no label above what is shared.
    expect(find.text("DIT DEEL JE"), findsNothing);
    expect(_inValues("Documentnummer"), findsOneWidget);
    expect(_inValues("NX4R7K2P9"), findsOneWidget);
    expect(_inValues("E-mailadres"), findsOneWidget);
    expect(_inValues("Paspoort"), findsNothing);
    expect(find.text("Uit twee kaartjes in je app"), findsOneWidget);
    expect(find.text("Wijzig"), findsOneWidget);
  });

  testWidgets("the pile opens the change page", (tester) async {
    final spy = await _pump(tester, _session(drie()));
    await tester.tap(find.byKey(DisclosureKeys.pile));
    expect(spy.changes, [null]);
  });

  testWidgets("nothing to change: Bekijk", (tester) async {
    await _pump(tester, _session(ontvangen()));
    expect(find.text("Uit 1 kaartje in je app"), findsOneWidget);
    expect(find.text("Bekijk"), findsOneWidget);
  });

  testWidgets("a multiple slot is a block per card", (tester) async {
    await _pump(tester, _session(meerdere()));
    expect(find.text("HBO Verpleegkunde"), findsOneWidget);
    expect(find.text("Master Zorgmanagement"), findsOneWidget);
    expect(find.text("MBO Verzorgende IG"), findsOneWidget);
    expect(find.text("Uit vier kaartjes in je app"), findsOneWidget);
  });

  testWidgets("one query in two sets: its values once", (tester) async {
    await _pump(tester, _session(tweesets()));
    expect(find.text("sanne@example.nl"), findsOneWidget);
    expect(find.text("Uit twee kaartjes in je app"), findsOneWidget);
  });

  testWidgets("a card without values: one row", (tester) async {
    await _pump(tester, _session(alleenkaartje()));
    expect(_inValues("Studiegegevens"), findsOneWidget);
    expect(find.text("Alleen dat je dit kaartje hebt"), findsOneWidget);
  });

  group("optional data", () {
    testWidgets("not shared: the hint, which opens the change page", (
      tester,
    ) async {
      final spy = await _pump(tester, _session(hotel()));
      expect(find.text("06 12345678"), findsNothing);
      expect(
        find.text("Je kunt nog één ding delen als je wil"),
        findsOneWidget,
      );
      await tester.tap(find.byKey(DisclosureKeys.optionalHint));
      expect(spy.changes, [2]);
    });

    testWidgets("shared: its own card with the chip, counted in the pile", (
      tester,
    ) async {
      await _pump(
        tester,
        _session(rijbewijs()),
        selection: const DisclosureSelection(optionalOn: {1}),
      );
      expect(find.byKey(DisclosureKeys.optionalCard(1)), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(DisclosureKeys.optionalCard(1)),
          matching: find.text("Niet verplicht"),
        ),
        findsOneWidget,
      );
      expect(find.text("Uit twee kaartjes in je app"), findsOneWidget);
      expect(find.byKey(DisclosureKeys.optionalHint), findsNothing);
    });

    testWidgets("two not shared: nog twee dingen", (tester) async {
      await _pump(tester, _session(nietsnodig()));
      expect(
        find.text("Je kunt nog twee dingen delen als je wil"),
        findsOneWidget,
      );
    });
  });

  group("nothing required", () {
    testWidgets("its title and lead, no list, no pile", (tester) async {
      final spy = await _pump(tester, _session(nietsnodig()));
      expect(find.text("Wil je gegevens delen met Webshop?"), findsOneWidget);
      expect(find.text("Niets is verplicht."), findsOneWidget);
      expect(find.byKey(DisclosureKeys.values), findsNothing);
      expect(find.byKey(DisclosureKeys.pile), findsNothing);
      expect(find.text("Deel niets"), findsOneWidget);
      await tester.tap(find.text("Deel niets"));
      expect(spy.shares.single.$1.map((c) => c.option), [-1, -1]);
    });

    testWidgets("once something is chosen: Delen", (tester) async {
      await _pump(
        tester,
        _session(nietsnodig()),
        selection: const DisclosureSelection(optionalOn: {0}),
      );
      expect(find.text("sanne@example.nl"), findsOneWidget);
      expect(find.byKey(DisclosureKeys.pile), findsOneWidget);
      expect(find.text("Deel"), findsOneWidget);
    });
  });

  testWidgets("Delen sends the answer and the cards", (tester) async {
    final spy = await _pump(tester, _session(eenvoudig()));
    await tester.tap(find.text("Deel"));
    final (choices, cards) = spy.shares.single;
    expect(
      choices.single.slots.single.credentials.single.credentialHash,
      "e-1",
    );
    expect(cards.map((c) => c.hash), ["e-1"]);
  });

  testWidgets("signing: the message and Ondertekenen", (tester) async {
    await _pump(
      tester,
      _session(eenvoudig(), type: SessionType.signature, message: "Akkoord"),
    );
    expect(
      find.text("Wil je dit bericht ondertekenen voor Webshop?"),
      findsOneWidget,
    );
    expect(find.text("HET BERICHT"), findsOneWidget);
    expect(find.text("DIT ZET JE ERONDER"), findsOneWidget);
    expect(find.text("Onderteken"), findsWidgets);
  });

  testWidgets("share and receive", (tester) async {
    await _pump(
      tester,
      _session(
        ontvangen(),
        offered: [
          walletCard(study, [("Opleiding", "Bachelor")]),
        ],
      ),
    );
    await tester.scrollUntilVisible(
      find.text("DIT KRIJG JE TERUG"),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text("DIT KRIJG JE TERUG"), findsOneWidget);
    expect(find.text("Deel en ontvang"), findsOneWidget);
  });

  group("kept values", () {
    testWidgets("a marker on each, and the card naming them", (tester) async {
      await _pump(tester, _session(bewaren()));
      expect(find.byKey(const Key("value_kept")), findsNWidgets(2));
      expect(find.byKey(DisclosureKeys.keepCard), findsOneWidget);
      expect(find.text("Webshop bewaart"), findsOneWidget);
      expect(find.text("Achternaam en Documentnummer"), findsOneWidget);
    });

    testWidgets("optional values only while shared", (tester) async {
      await _pump(
        tester,
        _session(bewaren()),
        selection: const DisclosureSelection(optionalOn: {1}),
      );
      expect(
        find.text("Achternaam, Documentnummer en Mobiel telefoonnummer"),
        findsOneWidget,
      );
    });

    testWidgets("none kept: no card", (tester) async {
      await _pump(tester, _session(eenvoudig()));
      expect(find.byKey(DisclosureKeys.keepCard), findsNothing);
    });
  });

  group("the requestor's page", () {
    final page = find.byKey(const Key("requestor_trust_page"));

    testWidgets("the requestor's card opens it as a page; back returns", (
      tester,
    ) async {
      await _pump(tester, _session(drie()));
      await tester.tap(find.byKey(const Key("session_requestor_info")));
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      // A page with a back arrow, no sheet to close.
      expect(find.byKey(const Key("trust_page_back")), findsOneWidget);
      expect(find.byKey(const Key("glass_sheet")), findsNothing);
      await tester.tap(find.byKey(const Key("trust_page_back")));
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(
        find.text("Wil je deze gegevens delen met Webshop?"),
        findsOneWidget,
      );
    });

    testWidgets("nobody vouches: Niet delen on the page ends the request", (
      tester,
    ) async {
      var closed = 0;
      await pumpTestApp(
        tester,
        DisclosureOverviewPage(
          session: _session(eenvoudig(), verified: false),
          onDismiss: () {},
          onClose: () => closed++,
          onShare: (_, _) {},
        ),
        size: const Size(390, 844),
        locale: const Locale("nl", "NL"),
        overrides: [
          sessionStateProvider(_id).overrideWith(
            (ref) => Stream.value(_session(eenvoudig(), verified: false)),
          ),
          walletCardsProvider.overrideWithValue(const []),
          sharesOfProvider(_id).overrideWith(
            (ref) =>
                (_) => LastShared.never,
          ),
        ],
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("session_requestor_info")));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("trust_sheet_dont_share")));
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(closed, 1);
    });
  });

  group("the bar title", () {
    double opacity(WidgetTester tester) => tester
        .widget<AnimatedOpacity>(find.byKey(const Key("irma_app_bar_title")))
        .opacity;

    Future<void> scroll(WidgetTester tester) async {
      await tester.drag(
        find.byKey(DisclosureKeys.scrollView),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
    }

    for (final (name, state, title) in [
      ("sharing", _session(drie()), "Gegevens delen"),
      (
        "signing",
        _session(eenvoudig(), type: SessionType.signature, message: "Akkoord"),
        "Ondertekenen",
      ),
      (
        "sharing and receiving",
        _session(
          ontvangen(),
          offered: [
            walletCard(study, [("Opleiding", "Bachelor")]),
          ],
        ),
        "Delen en ontvangen",
      ),
    ]) {
      testWidgets("$name: once the heading is under it, $title, centred", (
        tester,
      ) async {
        // A low screen, so the page scrolls.
        await _pump(tester, state, size: const Size(390, 560));
        expect(opacity(tester), 0);
        await scroll(tester);
        expect(opacity(tester), 1);
        final bar = find.descendant(
          of: find.byKey(const Key("irma_app_bar_title")),
          matching: find.text(title),
        );
        expect(bar, findsOneWidget);
        expect(tester.getCenter(bar).dx, closeTo(390 / 2, 1));
        // No party in the bar, and nothing to tap.
        expect(find.byKey(const Key("requestor_compact_bar")), findsNothing);
        expect(find.byKey(const Key("requestor_compact_info")), findsNothing);
        await tester.tap(bar, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key("requestor_trust_page")), findsNothing);
      });
    }

    testWidgets("held sideways: no bar title", (tester) async {
      await _pump(tester, _session(drie()), size: const Size(844, 390));
      expect(find.byKey(const Key("irma_app_bar_title")), findsNothing);
      expect(find.text("Gegevens delen"), findsNothing);
    });
  });

  group("the tile above the button", () {
    String sentence(WidgetTester tester) => tester
        .widget<RichText>(
          find.descendant(
            of: find.byKey(const Key("session_requestor_sentence")),
            matching: find.byType(RichText),
          ),
        )
        .text
        .toPlainText();

    testWidgets("no party card at the top; the tile says who may ask", (
      tester,
    ) async {
      await _pump(tester, _session(drie()));
      expect(find.byType(RequestorCard), findsOneWidget);
      expect(find.byKey(DisclosureKeys.tile), findsOneWidget);
      expect(sentence(tester), "Webshop mag deze gegevens vragen.");
      expect(find.text("Geregistreerd bij Yivi"), findsNothing);
      // Above the button, at the bottom.
      expect(
        tester.getRect(find.byKey(DisclosureKeys.tile)).bottom,
        lessThan(tester.getRect(find.byKey(DisclosureKeys.button)).top),
      );
      expect(
        tester.getRect(find.byKey(DisclosureKeys.tile)).top,
        greaterThan(tester.getRect(find.byKey(DisclosureKeys.values)).top),
      );
      // Only the name is bold.
      final spans = <TextSpan>[];
      tester
          .widget<RichText>(
            find.descendant(
              of: find.byKey(const Key("session_requestor_sentence")),
              matching: find.byType(RichText),
            ),
          )
          .text
          .visitChildren((s) {
            if (s is TextSpan && s.text != null) spans.add(s);
            return true;
          });
      expect(
        [
          for (final s in spans)
            if (s.style?.fontWeight == FontWeight.w700) s.text,
        ],
        ["Webshop"],
      );
    });

    testWidgets("signing: the same sentence", (tester) async {
      await _pump(
        tester,
        _session(eenvoudig(), type: SessionType.signature, message: "Akkoord"),
      );
      expect(sentence(tester), "Webshop mag deze gegevens vragen.");
    });

    testWidgets("unknown: not known, no name", (tester) async {
      await _pump(tester, _session(eenvoudig(), verified: false));
      expect(sentence(tester), "Deze partij is niet bekend bij Yivi.");
    });

    testWidgets("the screen reader reads the sentence, then the hint", (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _session(eenvoudig()));
      expect(
        tester.getSemantics(find.byKey(const Key("session_requestor_info"))),
        matchesSemantics(
          label: "Webshop mag deze gegevens vragen.",
          hint: "Wat betekent dit?",
          isButton: true,
        ),
      );
      handle.dispose();
    });

    testWidgets("a long name: the heading wraps, never cut", (tester) async {
      const name = "Stichting Centraal Informatie Systeem";
      final state = _session(eenvoudig());
      await _pump(
        tester,
        SessionState(
          id: _id,
          protocol: "irma",
          type: SessionType.disclosure,
          status: SessionStatus.requestPermission,
          requestor: TrustedParty(
            id: name,
            name: name,
            url: null,
            parent: null,
            verified: true,
          ),
          disclosurePlan: state.disclosurePlan,
        ),
      );
      final title = tester.widget<Text>(find.byKey(DisclosureKeys.title));
      expect(title.data, "Wil je deze gegevens delen met $name?");
      expect(title.maxLines, isNull);
      expect(title.overflow, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets("held sideways: heading and tile in the panel", (tester) async {
      await _pump(tester, _session(drie()), size: const Size(844, 390));
      final panel = find.byKey(DisclosureKeys.panel);
      expect(
        find.descendant(of: panel, matching: find.byKey(DisclosureKeys.title)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: panel, matching: find.byKey(DisclosureKeys.tile)),
        findsOneWidget,
      );
      expect(find.byType(RequestorCard), findsOneWidget);
    });
  });

  group("the tile folds away", () {
    // Twenty values: a long list.
    DisclosurePlan long() => plan([
      one(
        slot(personal, [
          card(personal, [
            for (var i = 0; i < 20; i++) ("Gegeven $i", "Waarde $i"),
          ], hash: "p-1"),
        ]),
      ),
    ]);

    ScrollPosition position(WidgetTester tester) => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byKey(DisclosureKeys.scrollView),
            matching: find.byType(Scrollable),
          ),
        )
        .position;

    Future<void> scrollTo(WidgetTester tester, double pixels) async {
      position(tester).jumpTo(pixels);
      await tester.pumpAndSettle();
    }

    bool shown(WidgetTester tester) =>
        find.byKey(DisclosureKeys.tile).hitTestable().evaluate().isNotEmpty;

    double barTop(WidgetTester tester) =>
        tester.getTopLeft(find.byKey(const Key("flow_bar"))).dy;

    // A low screen, so the list is long.
    const low = Size(390, 560);

    testWidgets("shown at the top, folded in the middle, back at the end", (
      tester,
    ) async {
      await _pump(tester, _session(long()), size: low, inFlow: true);
      final p = position(tester);
      expect(p.maxScrollExtent, greaterThan(600));
      final top = barTop(tester);
      final button = tester.getRect(find.byKey(DisclosureKeys.button));
      expect(shown(tester), isTrue);

      await scrollTo(tester, 20);
      expect(shown(tester), isTrue);

      await scrollTo(tester, 300);
      expect(shown(tester), isFalse);
      // Only the bar's top edge moves: by the tile and its gap.
      final tile = tester.getSize(find.byKey(DisclosureKeys.tile)).height;
      expect(barTop(tester) - top, closeTo(tile + 12, 0.5));
      expect(tester.getRect(find.byKey(DisclosureKeys.button)), button);

      await scrollTo(tester, p.maxScrollExtent - 100);
      expect(shown(tester), isTrue);
      expect(barTop(tester), top);

      // At the end the last row is above the tile.
      await scrollTo(tester, p.maxScrollExtent);
      final last = tester.getRect(
        find.byKey(const Key("share_pile")).evaluate().isEmpty
            ? find.byKey(DisclosureKeys.values)
            : find.byKey(const Key("share_pile")),
      );
      expect(
        last.bottom,
        lessThanOrEqualTo(
          tester.getTopLeft(find.byKey(DisclosureKeys.tile)).dy,
        ),
      );

      // Back up: folded again in the middle, whichever way.
      await scrollTo(tester, 300);
      expect(shown(tester), isFalse);
    });

    testWidgets("the list keeps its length while the tile folds", (
      tester,
    ) async {
      await _pump(tester, _session(long()), size: low, inFlow: true);
      final extent = position(tester).maxScrollExtent;
      await scrollTo(tester, 300);
      expect(shown(tester), isFalse);
      expect(position(tester).maxScrollExtent, extent);
      await scrollTo(tester, 0);
      expect(shown(tester), isTrue);
      expect(position(tester).maxScrollExtent, extent);
    });

    testWidgets("an unknown party: the reason and button stay put", (
      tester,
    ) async {
      await _pump(
        tester,
        _session(long(), verified: false),
        size: low,
        inFlow: true,
      );
      final reason = tester.getRect(find.byKey(DisclosureKeys.reason));
      final button = tester.getRect(find.byKey(DisclosureKeys.button));
      await scrollTo(tester, 300);
      expect(shown(tester), isFalse);
      expect(tester.getRect(find.byKey(DisclosureKeys.reason)), reason);
      expect(tester.getRect(find.byKey(DisclosureKeys.button)), button);
    });

    testWidgets("folded, the screen reader skips it", (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, _session(long()), size: low, inFlow: true);
      expect(
        find.semantics.byLabel("Webshop mag deze gegevens vragen."),
        findsOneWidget,
      );
      await scrollTo(tester, 300);
      expect(
        find.semantics.byLabel("Webshop mag deze gegevens vragen."),
        findsNothing,
      );
      semantics.dispose();
    });

    testWidgets("less motion: folded at once", (tester) async {
      await _pump(
        tester,
        _session(long()),
        size: low,
        inFlow: true,
        reduceMotion: true,
      );
      final top = barTop(tester);
      final tile = tester.getSize(find.byKey(DisclosureKeys.tile)).height;
      position(tester).jumpTo(300);
      // The next frame it is gone, whole.
      await tester.pump();
      expect(shown(tester), isFalse);
      expect(barTop(tester) - top, closeTo(tile + 12, 0.5));
    });

    testWidgets("a short list: always shown", (tester) async {
      await _pump(tester, _session(eenvoudig()), inFlow: true);
      final p = position(tester);
      expect(p.maxScrollExtent, lessThan(174));
      await scrollTo(tester, p.maxScrollExtent);
      expect(shown(tester), isTrue);
      await tester.drag(
        find.byKey(DisclosureKeys.scrollView),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      expect(shown(tester), isTrue);
    });

    testWidgets("folded, then turned sideways: shown", (tester) async {
      await _pump(tester, _session(long()), size: low, inFlow: true);
      await scrollTo(tester, 300);
      expect(shown(tester), isFalse);
      tester.view.physicalSize = const Size(844, 390);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(shown(tester), isTrue);
    });

    testWidgets("held sideways: always shown", (tester) async {
      await _pump(
        tester,
        _session(long()),
        size: const Size(844, 390),
        inFlow: true,
      );
      final p = position(tester);
      expect(p.maxScrollExtent, greaterThan(400));
      await scrollTo(tester, 300);
      expect(shown(tester), isTrue);
    });
  });

  group("an unknown requestor", () {
    testWidgets("sharing nothing: no warning", (tester) async {
      await _pump(tester, _session(nietsnodig(), verified: false));
      expect(find.byKey(DisclosureKeys.trustWash), findsOneWidget);
      expect(find.byKey(DisclosureKeys.reason), findsNothing);
      expect(find.text("Deel niets"), findsOneWidget);
    });

    testWidgets("the reason, Toch delen, and the dialog first", (tester) async {
      final spy = await _pump(tester, _session(eenvoudig(), verified: false));
      expect(find.byKey(DisclosureKeys.trustWash), findsOneWidget);
      expect(find.text("Deel alleen als je Webshop vertrouwt"), findsOneWidget);
      await tester.tap(find.text("Deel toch"));
      await tester.pumpAndSettle();
      expect(spy.shares, isEmpty);
      expect(
        find.text("Delen met een partij die Yivi niet kent?"),
        findsOneWidget,
      );
      await tester.tap(find.byKey(DisclosureKeys.anywayCancel));
      await tester.pumpAndSettle();
      expect(spy.shares, isEmpty);

      await tester.tap(find.text("Deel toch"));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(DisclosureKeys.anywayConfirm));
      await tester.pumpAndSettle();
      expect(spy.shares, hasLength(1));
    });
  });

  group("the value list", () {
    testWidgets("nested values fold on the overview", (tester) async {
      await _pump(tester, _session(genest()));
      expect(find.text("Lindelaan 12"), findsOneWidget);
      await tester.tap(find.text("Adres"));
      await tester.pumpAndSettle();
      expect(find.text("Lindelaan 12"), findsNothing);
      expect(find.text("Lindelaan 12, NL"), findsOneWidget);
    });

    testWidgets("a list of two items: their places", (tester) async {
      await _pump(tester, _session(diepgenest()));
      // Two distinct cards of one slot: the first is shared; its one
      // faculty has no header.
      expect(find.text("1 van 1"), findsNothing);
      expect(find.text("Techniek"), findsOneWidget);
    });

    testWidgets("an image: the small picture", (tester) async {
      const png =
          "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC";
      await _pump(
        tester,
        _session(
          plan([
            one(
              slot(passport, [
                card(
                  passport,
                  const [],
                  hash: "pp-1",
                  raw: [
                    Attribute(
                      claimPath: const ["photo"],
                      displayName: "Pasfoto",
                      value: AttributeValue(
                        type: AttributeType.base64Image,
                        base64Image: png,
                      ),
                    ),
                  ],
                ),
              ]),
            ),
          ]),
        ),
      );
      expect(find.text("Pasfoto"), findsOneWidget);
      expect(find.byType(AttributePhoto), findsOneWidget);
    });

    testWidgets("driving licence categories: the table", (tester) async {
      await _pump(
        tester,
        _session(
          plan([
            one(
              slot(driving, [
                card(
                  driving,
                  const [],
                  hash: "dr-1",
                  credentialId: "pbdf-staging.pbdf.drivinglicence",
                  raw: [
                    Attribute(
                      claimPath: const ["categoryB"],
                      displayName: "Categorie B",
                      value: AttributeValue(
                        type: AttributeType.boolean,
                        boolValue: true,
                      ),
                    ),
                  ],
                ),
              ]),
            ),
          ]),
        ),
      );
      expect(find.text("B"), findsOneWidget);
      expect(
        find.byKey(const Key("driving_licence_categories_divider")),
        findsNothing,
      );
    });
  });
}

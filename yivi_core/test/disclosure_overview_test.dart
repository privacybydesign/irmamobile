import "dart:math" as math;

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/session_state.dart";
import "package:yivi_core/src/models/session_user_interaction.dart";
import "package:yivi_core/src/providers/disclosure_selection_provider.dart";
import "package:yivi_core/src/providers/last_shared_provider.dart";
import "package:yivi_core/src/providers/session_state_provider.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_keys.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_overview_page.dart";
import "package:yivi_core/src/screens/session/disclosure/flow_bar.dart";
import "package:yivi_core/src/screens/session/layout/session_layout.dart";
import "package:yivi_core/src/screens/session/models/disclosure_plan_view.dart";
import "package:yivi_core/src/screens/session/requestor/party_hero.dart";
import "package:yivi_core/src/screens/session/requestor/requestor_card.dart";
import "package:yivi_core/src/theme/yivi_palette.dart";
import "package:yivi_core/src/theme/yivi_tone.dart";
import "package:yivi_core/src/widgets/bars/action_bar.dart";
import "package:yivi_core/src/widgets/bars/app_bar.dart";
import "package:yivi_core/src/widgets/bars/bottom_bar_base.dart";
import "package:yivi_core/src/widgets/credential_card/attribute_photo.dart";
import "package:yivi_core/src/widgets/credential_card/card_attribute_list.dart";
import "package:yivi_core/src/widgets/surfaces/status_chip.dart";

import "disclosure_fixtures.dart";
import "support/devices.dart";
import "support/session_card.dart";
import "support/test_app.dart";

const _id = 3;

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
  Size size = iphone14,
  bool inFlow = false,
  bool reduceMotion = false,
  bool changeable = true,
}) async {
  final spy = _Spy();
  Widget page = DisclosureOverviewPage(
    session: state,
    onDismiss: () {},
    onClose: () {},
    onShare: (c, s) => spy.shares.add((c, s)),
    onChange: changeable ? spy.changes.add : null,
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

/// [state] asked by a party called [name].
SessionState _named(SessionState state, String name) => SessionState(
  id: state.id,
  protocol: state.protocol,
  type: state.type,
  status: state.status,
  requestor: TrustedParty(
    id: name,
    name: name,
    url: null,
    parent: null,
    verified: true,
  ),
  disclosurePlan: state.disclosurePlan,
);

/// Twenty values: a long list.
DisclosurePlan _long() => plan([
  one(
    slot(personal, [
      card(personal, [
        for (var i = 0; i < 20; i++) ("Gegeven $i", "Waarde $i"),
      ], hash: "p-1"),
    ]),
  ),
]);

ScrollPosition _position(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byKey(DisclosureKeys.scrollView),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

Finder _inValues(String text) => find.descendant(
  of: find.byKey(DisclosureKeys.values),
  matching: find.text(text),
);

/// The hero says [sentence] above [name], its heading.
void _expectHero(WidgetTester tester, String sentence, String name) {
  expect(
    find.descendant(of: find.byType(PartyHero), matching: find.text(sentence)),
    findsOneWidget,
  );
  expect(tester.widget<Text>(find.byKey(DisclosureKeys.title)).data, name);
}

void main() {
  testWidgets("one list of names and values, no card names", (tester) async {
    await _pump(tester, disclosureSession(drie(), id: _id));

    _expectHero(tester, "Gegevens delen met", "Webshop");
    // "Dit deel je" above what is shared.
    expect(find.text("Dit deel je"), findsOneWidget);
    expect(_inValues("Documentnummer"), findsOneWidget);
    expect(_inValues("NX4R7K2P9"), findsOneWidget);
    expect(_inValues("E-mailadres"), findsOneWidget);
    expect(_inValues("Paspoort"), findsNothing);
    expect(find.text("Uit twee kaartjes in je app"), findsOneWidget);
    expect(find.text("Wijzig"), findsOneWidget);
  });

  testWidgets("the pile opens the change page", (tester) async {
    final spy = await _pump(tester, disclosureSession(drie(), id: _id));
    await tester.tap(find.byKey(DisclosureKeys.pile));
    expect(spy.changes, [null]);
  });

  testWidgets("nothing to change: Bekijk", (tester) async {
    await _pump(tester, disclosureSession(ontvangen(), id: _id));
    expect(find.text("Uit 1 kaartje in je app"), findsOneWidget);
    expect(find.text("Bekijk"), findsOneWidget);
  });

  testWidgets("a multiple slot is a block per card", (tester) async {
    await _pump(tester, disclosureSession(meerdere(), id: _id));
    expect(find.text("HBO Verpleegkunde"), findsOneWidget);
    expect(find.text("Master Zorgmanagement"), findsOneWidget);
    expect(find.text("MBO Verzorgende IG"), findsOneWidget);
    expect(find.text("Uit vier kaartjes in je app"), findsOneWidget);
  });

  testWidgets("one query in two sets: its values once", (tester) async {
    await _pump(tester, disclosureSession(tweesets(), id: _id));
    expect(find.text("sanne@example.nl"), findsOneWidget);
    expect(find.text("Uit twee kaartjes in je app"), findsOneWidget);
  });

  testWidgets("a card without values: one row", (tester) async {
    await _pump(tester, disclosureSession(alleenkaartje(), id: _id));
    expect(_inValues("Studiegegevens"), findsOneWidget);
    expect(find.text("Alleen dat je dit kaartje hebt"), findsOneWidget);
  });

  group("optional data", () {
    testWidgets("not shared: the hint, which opens the change page", (
      tester,
    ) async {
      final spy = await _pump(tester, disclosureSession(hotel(), id: _id));
      expect(find.text("06 12345678"), findsNothing);
      expect(
        find.text("Je kunt nog één ding delen als je wil"),
        findsOneWidget,
      );
      await tester.tap(find.byKey(DisclosureKeys.optionalHint));
      expect(spy.changes, [2]);
    });

    testWidgets("the hint: the chevron right behind the text, the whole row "
        "tappable", (tester) async {
      // The test font is wide: small enough to stay on one line.
      tester.platformDispatcher.textScaleFactorTestValue = 0.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final spy = await _pump(tester, disclosureSession(hotel(), id: _id));
      final hint = find.byKey(DisclosureKeys.optionalHint);
      final text = tester.getRect(
        find.descendant(of: hint, matching: find.byType(Text)),
      );
      final chevron = tester.getRect(
        find.descendant(
          of: hint,
          matching: find.byIcon(Icons.chevron_right_rounded),
        ),
      );
      final row = tester.getRect(hint);
      expect(text.left - row.left, 10);
      expect(chevron.left - text.right, closeTo(8, 0.1));
      expect(row.height, 44);
      expect(row.right, greaterThan(chevron.right + 20));
      await tester.tapAt(row.centerRight - const Offset(4, 0));
      expect(spy.changes, [2]);
    });

    testWidgets("nothing to change (back from the PIN): no hint, and the "
        "pile without Wijzig", (tester) async {
      await _pump(
        tester,
        disclosureSession(hotel(), id: _id),
        changeable: false,
      );
      expect(find.byKey(DisclosureKeys.optionalHint), findsNothing);
      expect(find.byKey(DisclosureKeys.pile), findsOneWidget);
      expect(find.byKey(DisclosureKeys.change), findsNothing);
    });

    testWidgets("shared: its own card with the chip, counted in the pile", (
      tester,
    ) async {
      await _pump(
        tester,
        disclosureSession(rijbewijs(), id: _id),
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
      // The app's chip, 12 from the top of the card and 16 from its side.
      final chip = find.widgetWithText(StatusChip, "Niet verplicht");
      expect(tester.widget<StatusChip>(chip).tone, YiviTone.info);
      expect(
        tester.getTopLeft(chip) -
            tester.getTopLeft(find.byKey(DisclosureKeys.optionalCard(1))),
        const Offset(16, 12),
      );
      expect(find.text("Uit twee kaartjes in je app"), findsOneWidget);
      expect(find.byKey(DisclosureKeys.optionalHint), findsNothing);
    });

    testWidgets("two not shared: nog twee dingen", (tester) async {
      await _pump(tester, disclosureSession(nietsnodig(), id: _id));
      expect(
        find.text("Je kunt nog twee dingen delen als je wil"),
        findsOneWidget,
      );
    });
  });

  group("nothing required", () {
    testWidgets("the heading, 'Niets is verplicht.' as the header's sentence, "
        "no list, no pile", (tester) async {
      final spy = await _pump(tester, disclosureSession(nietsnodig(), id: _id));
      _expectHero(tester, "Gegevens delen met", "Webshop");
      expect(
        find.descendant(
          of: find.byType(PartyHero),
          matching: find.text("Niets is verplicht."),
        ),
        findsOneWidget,
      );
      expect(find.byKey(DisclosureKeys.lead), findsOneWidget);
      expect(find.byKey(DisclosureKeys.values), findsNothing);
      expect(find.byKey(DisclosureKeys.pile), findsNothing);
      expect(find.text("Deel niets"), findsOneWidget);
      await tester.tap(find.text("Deel niets"));
      expect(spy.shares.single.$1.map((c) => c.option), [-1, -1]);
    });

    testWidgets("once something is chosen: Delen", (tester) async {
      await _pump(
        tester,
        disclosureSession(nietsnodig(), id: _id),
        selection: const DisclosureSelection(optionalOn: {0}),
      );
      expect(find.text("sanne@example.nl"), findsOneWidget);
      expect(find.byKey(DisclosureKeys.pile), findsOneWidget);
      expect(find.text("Deel gegevens"), findsOneWidget);
    });
  });

  testWidgets("Delen sends the answer and the cards", (tester) async {
    final spy = await _pump(tester, disclosureSession(eenvoudig(), id: _id));
    await tester.tap(find.text("Deel gegevens"));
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
      disclosureSession(
        eenvoudig(),
        type: SessionType.signature,
        message: "Akkoord",
        id: _id,
      ),
    );
    _expectHero(tester, "Ondertekenen voor", "Webshop");
    expect(find.text("Het bericht"), findsOneWidget);
    expect(find.text("Dit zet je eronder"), findsOneWidget);
    expect(find.text("Onderteken"), findsWidgets);
  });

  testWidgets("share and receive", (tester) async {
    await _pump(
      tester,
      disclosureSession(
        ontvangen(),
        offered: [
          walletCard(study, [("Opleiding", "Bachelor")]),
        ],
        id: _id,
      ),
    );
    await tester.scrollUntilVisible(
      find.text("Dit krijg je terug"),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text("Dit krijg je terug"), findsOneWidget);
    expect(find.text("Deel en ontvang"), findsOneWidget);
  });

  group("kept values", () {
    testWidgets("a marker on each, and the card naming them", (tester) async {
      await _pump(tester, disclosureSession(bewaren(), id: _id));
      expect(find.byKey(const Key("value_kept")), findsNWidgets(2));
      expect(find.byKey(DisclosureKeys.keepCard), findsOneWidget);
      expect(find.text("Webshop bewaart"), findsOneWidget);
      expect(find.text("Achternaam en Documentnummer"), findsOneWidget);
    });

    testWidgets("optional values only while shared", (tester) async {
      await _pump(
        tester,
        disclosureSession(bewaren(), id: _id),
        selection: const DisclosureSelection(optionalOn: {1}),
      );
      expect(
        find.text("Achternaam, Documentnummer en Mobiel telefoonnummer"),
        findsOneWidget,
      );
    });

    testWidgets("none kept: no card", (tester) async {
      await _pump(tester, disclosureSession(eenvoudig(), id: _id));
      expect(find.byKey(DisclosureKeys.keepCard), findsNothing);
    });
  });

  group("the requestor's page", () {
    final page = find.byKey(const Key("requestor_trust_page"));

    testWidgets("the header's line opens it as a page; back returns", (
      tester,
    ) async {
      await _pump(tester, disclosureSession(drie(), id: _id));
      await tester.tap(find.byKey(DisclosureKeys.partyLine));
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      // A page with a back arrow, no sheet to close.
      expect(find.byKey(const Key("trust_page_back")), findsOneWidget);
      expect(find.byKey(const Key("sheet_surface")), findsNothing);
      await tester.tap(find.byKey(const Key("trust_page_back")));
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      _expectHero(tester, "Gegevens delen met", "Webshop");
    });

    testWidgets("nobody vouches: Niet delen on the page ends the request", (
      tester,
    ) async {
      var closed = 0;
      await pumpTestApp(
        tester,
        DisclosureOverviewPage(
          session: disclosureSession(eenvoudig(), verified: false, id: _id),
          onDismiss: () {},
          onClose: () => closed++,
          onShare: (_, _) {},
        ),
        size: iphone14,
        locale: const Locale("nl", "NL"),
        overrides: [
          sessionStateProvider(_id).overrideWith(
            (ref) => Stream.value(
              disclosureSession(eenvoudig(), verified: false, id: _id),
            ),
          ),
          walletCardsProvider.overrideWithValue(const []),
          sharesOfProvider(_id).overrideWith(
            (ref) =>
                (_) => LastShared.never,
          ),
        ],
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(DisclosureKeys.partyLine));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("trust_sheet_dont_share")));
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(closed, 1);
    });
  });

  group("the bar title", () {
    double opacity(WidgetTester tester) => tester
        .widget<AnimatedOpacity>(find.byKey(const Key("app_bar_title")))
        .opacity;

    Future<void> scroll(WidgetTester tester) async {
      await tester.drag(
        find.byKey(DisclosureKeys.scrollView),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
    }

    for (final (name, state) in [
      ("sharing", disclosureSession(drie(), id: _id)),
      (
        "signing",
        disclosureSession(
          eenvoudig(),
          type: SessionType.signature,
          message: "Akkoord",
          id: _id,
        ),
      ),
      (
        "sharing and receiving",
        disclosureSession(
          ontvangen(),
          offered: [
            walletCard(study, [("Opleiding", "Bachelor")]),
          ],
          id: _id,
        ),
      ),
    ]) {
      testWidgets("$name: once the header is under it, the party, centred", (
        tester,
      ) async {
        // A low screen, so the page scrolls.
        await _pump(tester, state, size: const Size(390, 440));
        expect(opacity(tester), 0);
        await scroll(tester);
        expect(opacity(tester), 1);
        final party = find.descendant(
          of: find.byKey(const Key("app_bar_title")),
          matching: find.byType(PartyBarTitle),
        );
        expect(party, findsOneWidget);
        expect(
          find.descendant(of: party, matching: find.text("Webshop")),
          findsOneWidget,
        );
        expect(
          find.descendant(of: party, matching: find.byType(RequestorLogo)),
          findsOneWidget,
        );
        expect(tester.getCenter(party).dx, closeTo(390 / 2, 1));
        // Nothing to tap.
        await tester.tap(party, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key("requestor_trust_page")), findsNothing);
      });
    }

    testWidgets("comes as the party's name goes under the bar, while the "
        "line under it is still in sight", (tester) async {
      await _pump(
        tester,
        disclosureSession(drie(), id: _id),
        size: const Size(390, 440),
      );
      // Where the bar's buttons end (no status bar here).
      const under = 16 + 44;
      bool shown() =>
          find.byKey(const Key("app_bar_title")).evaluate().isNotEmpty &&
          opacity(tester) == 1;
      final position = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byKey(DisclosureKeys.scrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      for (var i = 1; i <= 60 && !shown(); i++) {
        position.jumpTo(i * 4.0);
        await tester.pumpAndSettle();
      }
      expect(shown(), isTrue);
      expect(
        tester.getRect(find.byKey(DisclosureKeys.title)).bottom,
        lessThan(under + 6),
      );
      expect(
        tester.getRect(find.byKey(DisclosureKeys.partyLine)).bottom,
        greaterThan(under),
      );
    });

    testWidgets("only the name, at the logo's middle: no line under it", (
      tester,
    ) async {
      await _pump(
        tester,
        disclosureSession(drie(), id: _id),
        size: const Size(390, 440),
      );
      await scroll(tester);
      expect(find.byKey(const Key("party_bar_trust")), findsNothing);
      expect(find.text("Bekend bij Yivi"), findsNothing);
      final name = find.descendant(
        of: find.byType(PartyBarTitle),
        matching: find.text("Webshop"),
      );
      final logo = find.descendant(
        of: find.byType(PartyBarTitle),
        matching: find.byType(RequestorLogo),
      );
      expect(
        tester.getCenter(name).dy,
        moreOrLessEquals(tester.getCenter(logo).dy, epsilon: 1),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets("a long name ends in '…' on one line", (tester) async {
      await _pump(
        tester,
        _named(
          disclosureSession(lang(), id: _id),
          "Stichting Centraal Informatie Systeem",
        ),
        size: const Size(390, 560),
      );
      await scroll(tester);
      final name = tester.widget<Text>(
        find.descendant(
          of: find.byType(PartyBarTitle),
          matching: find.text("Stichting Centraal Informatie Systeem"),
        ),
      );
      expect(name.maxLines, 1);
      expect(name.overflow, TextOverflow.ellipsis);
      expect(tester.takeException(), isNull);
    });

    testWidgets("held sideways: no bar title", (tester) async {
      await _pump(
        tester,
        disclosureSession(drie(), id: _id),
        size: iphone14Sideways,
      );
      expect(find.byKey(const Key("app_bar_title")), findsNothing);
      expect(find.byType(PartyBarTitle), findsNothing);
    });
  });

  group("the party header", () {
    testWidgets("at the top: logo, the sentence, the name, the line; no tile", (
      tester,
    ) async {
      await _pump(tester, disclosureSession(drie(), id: _id));
      final header = find.byType(PartyHero);
      expect(header, findsOneWidget);
      expect(find.byType(RequestorCard), findsNothing);
      expect(
        find.descendant(of: header, matching: find.byType(RequestorLogo)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(DisclosureKeys.partyLine),
          matching: find.textContaining("Bekende partij"),
        ),
        findsOneWidget,
      );
      // Above the list's label, and 18 above it.
      expect(
        tester.getRect(find.text("Dit deel je")).top -
            tester.getRect(header).bottom,
        closeTo(18, 0.5),
      );
      // The logo, 96, with the arrow up on its corner: you give.
      expect(
        tester.getSize(
          find.descendant(of: header, matching: find.byType(RequestorLogo)),
        ),
        const Size.square(96),
      );
      expect(
        find.descendant(
          of: header,
          matching: find.byIcon(Icons.arrow_upward_rounded),
        ),
        findsOneWidget,
      );
      // Nothing about who asks in the bar at the bottom.
      final bar = find.byType(ActionBar);
      expect(
        find.descendant(of: bar, matching: find.byType(RequestorLogo)),
        findsNothing,
      );
      expect(find.text("Geregistreerd bij Yivi"), findsNothing);
      // No sentence when something is required.
      expect(find.byKey(DisclosureKeys.lead), findsNothing);
    });

    testWidgets("signing and share and receive: their headings", (
      tester,
    ) async {
      await _pump(
        tester,
        disclosureSession(
          ontvangen(),
          offered: [
            walletCard(study, [("Opleiding", "Bachelor")]),
          ],
          id: _id,
        ),
      );
      _expectHero(tester, "Gegevens delen met", "Webshop");
    });

    testWidgets("unknown: the line says so in red, with a cross on its "
        "shield; the logo keeps the arrow", (tester) async {
      await _pump(
        tester,
        disclosureSession(eenvoudig(), verified: false, id: _id),
      );
      final line = find.descendant(
        of: find.byKey(DisclosureKeys.partyLine),
        matching: find.textContaining("Niet bekend bij Yivi"),
      );
      expect(line, findsOneWidget);
      expect(
        tester.widget<Text>(line).style?.color,
        YiviPalette.of(tester.element(line)).errorText,
      );
      expect(
        find.descendant(
          of: find.byType(PartyHero),
          matching: find.byIcon(Icons.close_rounded),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(PartyHero),
          matching: find.byIcon(Icons.arrow_upward_rounded),
        ),
        findsOneWidget,
      );
    });

    testWidgets("a long name: the heading wraps, never cut", (tester) async {
      const name = "Stichting Centraal Informatie Systeem";
      await _pump(
        tester,
        _named(disclosureSession(eenvoudig(), id: _id), name),
      );
      final title = tester.widget<Text>(find.byKey(DisclosureKeys.title));
      expect(title.data, name);
      expect(title.maxLines, isNull);
      expect(title.overflow, isNull);
      expect(title.textAlign, TextAlign.center);
      expect(tester.takeException(), isNull);
    });

    testWidgets("16 under the close button's row", (tester) async {
      await _pump(tester, disclosureSession(drie(), id: _id), inFlow: true);
      final close = tester.getRect(find.byKey(const Key("session_close")));
      final logo = tester.getRect(
        find.descendant(
          of: find.byType(PartyHero),
          matching: find.byType(RequestorLogo),
        ),
      );
      expect(logo.top - close.bottom, closeTo(16, 0.5));
    });

    testWidgets("held sideways: the header in the panel", (tester) async {
      await _pump(
        tester,
        disclosureSession(drie(), id: _id),
        size: iphone14Sideways,
      );
      final panel = find.byKey(DisclosureKeys.panel);
      expect(
        find.descendant(of: panel, matching: find.byType(PartyHero)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: panel,
          matching: find.byKey(DisclosureKeys.partyLine),
        ),
        findsOneWidget,
      );
      // Centred in the panel.
      final p = tester.getRect(panel);
      final logo = tester.getRect(
        find.descendant(of: panel, matching: find.byType(RequestorLogo)),
      );
      expect(logo.center.dx, closeTo(p.center.dx, 1));
    });

    testWidgets("the largest text: the page scrolls, the button stays", (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 3.1;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      // Nothing required: the header with its sentence, and no pile (whose
      // row does not fit this size, before and after this change).
      await _pump(
        tester,
        _named(
          disclosureSession(nietsnodig(), id: _id),
          "Stichting Centraal Informatie Systeem",
        ),
        inFlow: true,
      );
      expect(tester.takeException(), isNull);
      final button = tester.getRect(find.byKey(DisclosureKeys.button));
      expect(button.bottom, lessThanOrEqualTo(844));
      expect(button.top, greaterThan(400));
      expect(_position(tester).maxScrollExtent, greaterThan(0));
    });
  });

  group("the largest text", () {
    testWidgets("the pile row: 'Wijzig' under its words, nothing cut off", (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 3.1;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(tester, disclosureSession(drie(), id: _id), inFlow: true);
      expect(tester.takeException(), isNull);
      final words = tester.getRect(find.text("Uit twee kaartjes in je app"));
      final change = tester.getRect(find.byKey(DisclosureKeys.change));
      expect(change.top, greaterThanOrEqualTo(words.bottom));
    });

    testWidgets("the heading: at most twice as large, in whole words", (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 3.1;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      const name = "Stichting Centraal Informatie Systeem";
      await _pump(
        tester,
        _named(disclosureSession(eenvoudig(), id: _id), name),
        inFlow: true,
      );
      expect(tester.takeException(), isNull);
      final heading = tester.widget<Text>(find.byKey(DisclosureKeys.title));
      final scaler = heading.textScaler!;
      expect(scaler.scale(26), lessThanOrEqualTo(52));
      // Its longest word fits on a line.
      final width = tester.getSize(find.byKey(DisclosureKeys.title)).width;
      final painter = TextPainter(
        text: TextSpan(text: "Informatie", style: heading.style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      expect(painter.width, lessThanOrEqualTo(width));
      painter.dispose();
    });
  });

  group("a long list", () {
    // A low screen, so the list is long.
    const low = Size(390, 560);

    Future<void> scrollTo(WidgetTester tester, double pixels) async {
      _position(tester).jumpTo(pixels);
      await tester.pumpAndSettle();
    }

    String? pill(WidgetTester tester) {
      final found = find.descendant(
        of: find.byKey(DisclosureKeys.more),
        matching: find.byType(Text),
      );
      return found.evaluate().isEmpty ? null : tester.widget<Text>(found).data;
    }

    /// The rows whose top is lower than 26 above the bar's band: the count
    /// the pill should say.
    int below(WidgetTester tester) {
      final bar = tester.getRect(find.byType(BottomBarBase));
      final limit = bar.top - 26;
      return find
          .byType(AttributeRowMark)
          .evaluate()
          .where((e) => tester.getTopLeft(find.byWidget(e.widget)).dy > limit)
          .length;
    }

    testWidgets("everything fits: no pill", (tester) async {
      await _pump(
        tester,
        disclosureSession(eenvoudig(), id: _id),
        inFlow: true,
      );
      expect(find.byKey(DisclosureKeys.more), findsNothing);
    });

    testWidgets("at the top: how many values start below; nothing fades", (
      tester,
    ) async {
      await _pump(
        tester,
        disclosureSession(_long(), id: _id),
        size: low,
        inFlow: true,
      );
      expect(below(tester), greaterThan(0));
      expect(pill(tester), "Nog ${below(tester)} gegevens");
      // 12 above the bar's band, clear of the button.
      final more = tester.getRect(find.byKey(DisclosureKeys.more));
      final bar = tester.getRect(find.byType(BottomBarBase));
      final button = tester.getRect(find.byKey(DisclosureKeys.button));
      expect(more.bottom, closeTo(bar.top - 12, 0.5));
      expect(more.bottom, lessThan(button.top));
      expect(more.height, greaterThanOrEqualTo(44));
      expect(more.center.dx, closeTo(390 / 2, 1));
      // The band is solid from its top edge: no gradient anywhere on it or
      // above it.
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).gradient != null,
        ),
        findsNothing,
      );
    });

    testWidgets("the largest text: the pill's text at most 1.5 times", (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 3.1;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(
        tester,
        disclosureSession(_long(), id: _id),
        size: low,
        inFlow: true,
      );
      expect(tester.takeException(), isNull);
      final more = find.byKey(DisclosureKeys.more);
      expect(more, findsOneWidget);
      final text = find.descendant(of: more, matching: find.byType(Text));
      final scaler = MediaQuery.textScalerOf(tester.element(text));
      expect(scaler.scale(14.5), closeTo(14.5 * 1.5, 0.01));
      // A small pill, one line high, above the button.
      final rect = tester.getRect(more);
      final button = tester.getRect(find.byKey(DisclosureKeys.button));
      expect(rect.height, lessThanOrEqualTo(44));
      expect(rect.bottom, lessThan(button.top));
    });

    testWidgets("a tap scrolls a screen on, less 320; the count follows", (
      tester,
    ) async {
      await _pump(
        tester,
        disclosureSession(_long(), id: _id),
        size: low,
        inFlow: true,
      );
      final p = _position(tester);
      await tester.tap(find.byKey(DisclosureKeys.more));
      await tester.pumpAndSettle();
      final step = math.max(p.viewportDimension - 320, p.viewportDimension / 2);
      expect(p.pixels, closeTo(step, 0.5));
      expect(pill(tester), "Nog ${below(tester)} gegevens");
      expect(below(tester), lessThan(16));
    });

    testWidgets("with less motion it jumps", (tester) async {
      await _pump(
        tester,
        disclosureSession(_long(), id: _id),
        size: low,
        inFlow: true,
        reduceMotion: true,
      );
      final p = _position(tester);
      await tester.tap(find.byKey(DisclosureKeys.more));
      // There in the next frame.
      await tester.pump();
      expect(
        p.pixels,
        closeTo(
          math.max(p.viewportDimension - 320, p.viewportDimension / 2),
          0.5,
        ),
      );
    });

    testWidgets("at the end: no fade, no pill; the button still shares", (
      tester,
    ) async {
      final spy = await _pump(
        tester,
        disclosureSession(_long(), id: _id),
        size: low,
        inFlow: true,
      );
      await scrollTo(tester, _position(tester).maxScrollExtent);
      expect(find.byKey(DisclosureKeys.more), findsNothing);
      // Back up: there again.
      await scrollTo(tester, 0);
      expect(find.byKey(DisclosureKeys.more), findsOneWidget);
      // Never disabled for scrolling.
      await tester.tap(find.text("Deel gegevens"));
      expect(spy.shares, hasLength(1));
    });

    testWidgets("one value left: 'Nog 1 gegeven'", (tester) async {
      await _pump(
        tester,
        disclosureSession(_long(), id: _id),
        size: low,
        inFlow: true,
      );
      final p = _position(tester);
      // Down until one row is left below.
      for (var y = 0.0; y < p.maxScrollExtent; y += 4) {
        p.jumpTo(y);
        await tester.pump();
        if (below(tester) == 1) break;
      }
      await tester.pumpAndSettle();
      if (pill(tester) != null) expect(pill(tester), "Nog 1 gegeven");
    });

    testWidgets("the screen reader: a button 'Nog … gegevens, scrol verder', "
        "not announced", (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        disclosureSession(_long(), id: _id),
        size: low,
        inFlow: true,
      );
      expect(
        tester.getSemantics(find.byKey(DisclosureKeys.more)),
        isSemantics(
          isButton: true,
          label: "Nog ${below(tester)} gegevens, scrol verder",
          isLiveRegion: false,
        ),
      );
      semantics.dispose();
    });

    testWidgets("held sideways: in the content column", (tester) async {
      await _pump(
        tester,
        disclosureSession(_long(), id: _id),
        size: iphone14Sideways,
        inFlow: true,
      );
      final more = find.byKey(DisclosureKeys.more);
      expect(more, findsOneWidget);
      expect(
        tester.getCenter(more).dx,
        greaterThan(tester.getRect(find.byKey(DisclosureKeys.panel)).right),
      );
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(_position(tester).pixels, greaterThan(0));
    });
  });

  group("an unknown requestor", () {
    testWidgets("sharing nothing: no warning", (tester) async {
      await _pump(
        tester,
        disclosureSession(nietsnodig(), verified: false, id: _id),
      );
      expect(find.byKey(DisclosureKeys.trustWash), findsOneWidget);
      expect(find.byKey(DisclosureKeys.reason), findsNothing);
      expect(find.text("Deel niets"), findsOneWidget);
    });

    testWidgets("the reason, Toch delen, and the dialog first", (tester) async {
      final spy = await _pump(
        tester,
        disclosureSession(eenvoudig(), verified: false, id: _id),
      );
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
      await _pump(tester, disclosureSession(genest(), id: _id));
      expect(find.text("Lindelaan 12"), findsOneWidget);
      await tester.tap(find.text("Adres"));
      await tester.pumpAndSettle();
      expect(find.text("Lindelaan 12"), findsNothing);
      expect(find.text("Lindelaan 12, NL"), findsOneWidget);
    });

    testWidgets("a list of two items: their places", (tester) async {
      await _pump(tester, disclosureSession(diepgenest(), id: _id));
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
        disclosureSession(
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
          id: _id,
        ),
      );
      expect(find.text("Pasfoto"), findsOneWidget);
      expect(find.byType(AttributePhoto), findsOneWidget);
    });

    testWidgets("driving licence categories: the table", (tester) async {
      await _pump(
        tester,
        disclosureSession(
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
          id: _id,
        ),
      );
      expect(find.text("B"), findsOneWidget);
      expect(
        find.byKey(const Key("driving_licence_categories_divider")),
        findsNothing,
      );
    });
  });

  group("in the flow, wide", () {
    testWidgets("held sideways: who asks and the button held at the left, the "
        "list at the right", (tester) async {
      await _pump(
        tester,
        disclosureSession(drie(), id: _id),
        size: iphone16ProSideways,
        inFlow: true,
      );
      final panel = find.byKey(DisclosureKeys.panel);
      final p = tester.getRect(panel);
      final hero = find.descendant(of: panel, matching: find.byType(PartyHero));
      expect(hero, findsOneWidget);
      // Only there.
      expect(find.byType(PartyHero), findsOneWidget);
      final b = tester.getRect(find.byKey(DisclosureKeys.button));
      expect(b.left, greaterThanOrEqualTo(p.left - 1));
      expect(b.right, lessThanOrEqualTo(p.right + 1));
      expect(b.bottom, closeTo(p.bottom - 16, 1));
      expect(
        tester.getRect(find.byKey(DisclosureKeys.values)).left,
        greaterThan(p.right),
      );
      // The close button above the right column.
      final close = tester.getRect(find.byKey(const Key("session_close")));
      expect(close.left, greaterThan(p.right));
      expect(
        close.right,
        closeTo(tester.getRect(find.byKey(DisclosureKeys.values)).right, 1),
      );
    });

    for (final (name, size) in [
      ("on a tablet upright", ipadAir),
      ("on a tablet sideways", ipadAirSideways),
      ("on a large tablet", ipadPro12),
    ]) {
      testWidgets("$name: one card in the middle, close in the corner, the "
          "button inside the card", (tester) async {
        await _pump(
          tester,
          disclosureSession(eenvoudig(), id: _id),
          size: size,
          inFlow: true,
        );
        // Not split: no held column, who asks once, at the top of the card.
        expect(find.byKey(DisclosureKeys.panel), findsNothing);
        expect(find.byType(PartyHero), findsOneWidget);

        // One card 560 wide in the middle of the window, the button at its
        // foot; no flow bar at the bottom of the window.
        final card = expectSessionCard(
          tester,
          size,
          button: find.byKey(DisclosureKeys.button),
        );
        final content = sessionCardContent(card);
        final hero = tester.getRect(find.byType(PartyHero));
        final values = tester.getRect(find.byKey(DisclosureKeys.values));
        expect(hero.top, greaterThan(card.top));
        expect(values.left, closeTo(content.left, 0.5));
        expect(values.width, closeTo(content.width, 0.5));
        expect(
          values.bottom,
          lessThan(tester.getRect(find.byKey(DisclosureKeys.button)).top),
        );

        // The close button in the window's top right corner, outside the
        // card.
        final close = tester.getRect(find.byKey(const Key("session_close")));
        expect(close.right, closeTo(size.width - 16, 1));
        expect(close.top, lessThan(16));
        expect(close.left, greaterThan(card.right));

        // Short: the party's name is not the bar's title; nothing scrolls.
        expect(find.byType(PartyBarTitle), findsNothing);
        expect(_position(tester).maxScrollExtent, 0);
      });
    }

    testWidgets("on a tablet, short: the card its one size all the same, in "
        "the middle of the room between the insets", (tester) async {
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 20);
      await _pump(
        tester,
        disclosureSession(eenvoudig(), id: _id),
        size: ipadAir,
        inFlow: true,
      );
      final card = expectSessionCard(
        tester,
        ipadAir,
        button: find.byKey(DisclosureKeys.button),
      );
      // One size whatever is in it: a long list has the same card.
      expect(card.height, SessionCard.height);
      // The card stands 8 under the bar (which is under the top inset) and
      // at least 24 above the bottom; in the middle of that room.
      final bar = tester.getRect(
        find.ancestor(
          of: find.byKey(const Key("session_close")),
          matching: find.byType(YiviAppBar),
        ),
      );
      expect(bar.top, 0);
      expect(bar.bottom, greaterThan(24));
      final top = bar.bottom + 8;
      final bottom = ipadAir.height - 24;
      expect(card.top - top, closeTo(bottom - card.bottom, 1));
    });

    testWidgets("on a tablet sideways, higher than the room: the card fills "
        "the height and its list scrolls above the button", (tester) async {
      await _pump(
        tester,
        disclosureSession(drie(), id: _id),
        size: ipadAirSideways,
        inFlow: true,
      );
      final card = expectSessionCard(
        tester,
        ipadAirSideways,
        button: find.byKey(DisclosureKeys.button),
      );
      // As high as the page lets it be: not past the window's foot.
      expect(card.height, greaterThan(ipadAirSideways.height / 2));
      expect(card.bottom, lessThanOrEqualTo(ipadAirSideways.height - 24 + 0.5));
      expect(_position(tester).maxScrollExtent, greaterThan(0));
      // The end scrolls clear of the button, which stays at the card's foot.
      final button = tester.getRect(find.byKey(DisclosureKeys.button));
      await tester.drag(
        find.byKey(DisclosureKeys.scrollView),
        const Offset(0, -2000),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(DisclosureKeys.pile)).bottom,
        lessThanOrEqualTo(button.top),
      );
      expect(tester.getRect(find.byKey(DisclosureKeys.button)), button);
    });

    for (final (name, size) in [
      ("on a tablet upright", ipadAir),
      ("on a tablet sideways", ipadAirSideways),
    ]) {
      testWidgets("$name, a party nobody vouches for: the wash over the "
          "whole width at the top", (tester) async {
        await _pump(
          tester,
          disclosureSession(eenvoudig(), verified: false, id: _id),
          size: size,
          inFlow: true,
        );
        final wash = tester.getRect(find.byKey(DisclosureKeys.trustWash));
        expect(wash.top, 0);
        expect(wash.left, 0);
        expect(wash.right, size.width);
        // The card still 560 wide in the middle.
        expectSessionCard(tester, size);
      });
    }

    testWidgets("upright phone: no held column", (tester) async {
      await _pump(
        tester,
        disclosureSession(drie(), id: _id),
        size: iphone16Pro,
        inFlow: true,
      );
      expect(find.byKey(DisclosureKeys.panel), findsNothing);
      expect(find.byType(PartyHero), findsOneWidget);
    });
  });

  group("more air on a tablet", () {
    for (final (name, size, room, side) in [
      ("upright phone", iphone16Pro, 8.0, 16.0),
      ("tablet upright", ipadAir, 13.0, 20.0),
      ("tablet sideways", ipadAirSideways, 13.0, 20.0),
    ]) {
      testWidgets("$name: $room above a value, $side from the side", (
        tester,
      ) async {
        await _pump(
          tester,
          disclosureSession(drie(), id: _id),
          size: size,
          inFlow: true,
        );
        final card = tester.getRect(find.byKey(DisclosureKeys.values));
        final row = find
            .descendant(
              of: find.byKey(DisclosureKeys.values),
              matching: find.byType(AttributeRowMark),
            )
            .first;
        final label = tester.getRect(
          find.descendant(of: row, matching: find.byType(Text)).first,
        );
        expect(label.left - card.left, closeTo(side, 0.5));
        expect(label.top - tester.getRect(row).top, closeTo(room, 0.5));
      });
    }
  });
}

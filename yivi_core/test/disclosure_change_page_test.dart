import "package:flutter/rendering.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/session_state.dart";
import "package:yivi_core/src/providers/last_shared_provider.dart";
import "package:yivi_core/src/providers/session_state_provider.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_flow.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_keys.dart";
import "package:yivi_core/src/screens/session/models/disclosure_plan_view.dart";
import "package:yivi_core/src/screens/session/requestor/party_hero.dart";
import "package:yivi_core/src/screens/session/requestor/requestor_card.dart";
import "package:yivi_core/src/widgets/bars/app_bar.dart";
import "package:yivi_core/src/widgets/buttons/pill_buttons.dart";
import "package:yivi_core/src/widgets/credential_card/attribute_photo.dart";

import "disclosure_fixtures.dart";
import "support/devices.dart";
import "support/test_app.dart";

const _id = 8;

/// The flow of [state] in Dutch, opened on "Kies wat je deelt" through
/// [via] (the pile, or the hint).
Future<void> _pump(
  WidgetTester tester,
  SessionState state, {
  Key via = DisclosureKeys.pile,
  Size size = iphone14,
  bool open = true,
}) async {
  await pumpTestApp(
    tester,
    DisclosureFlow(
      session: state,
      onDismiss: () {},
      onClose: () {},
      onShare: (_, _) {},
    ),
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
  await tester.pumpAndSettle();
  if (!open) return;
  await tester.ensureVisible(find.byKey(via));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(via));
  await tester.pumpAndSettle();
}

/// The content of the page's column under [page]: from its first child's
/// top to its last child's bottom (the column itself fills the room).
Rect _contentOf(WidgetTester tester, Finder page) {
  final view = find
      .descendant(
        of: page,
        matching: find.byType(SingleChildScrollView),
        matchRoot: true,
      )
      .first;
  final box = find
      .descendant(of: view, matching: find.byType(ConstrainedBox))
      .first;
  final column = find.descendant(of: box, matching: find.byType(Column)).first;
  Rect? all;
  tester.renderObject<RenderFlex>(column).visitChildren((child) {
    final c = child as RenderBox;
    final r = c.localToGlobal(Offset.zero) & c.size;
    all = all == null ? r : all!.expandToInclude(r);
  });
  return all!;
}

Finder _page = find.byKey(const Key("change_page"));
Finder _link(String key) => find.byKey(Key(key));
String _text(WidgetTester tester, String key) => tester
    .widget<Semantics>(
      find.descendant(of: _link(key), matching: find.byType(Semantics)).first,
    )
    .properties
    .label!;

void main() {
  testWidgets("its title, lead and a card per choice with its head", (
    tester,
  ) async {
    await _pump(tester, disclosureSession(drie(), id: _id));
    expect(_page, findsOneWidget);
    expect(find.text("Kies wat je deelt"), findsWidgets);
    expect(find.text("Uit deze kaartjes komen je gegevens."), findsOneWidget);
    // No "Dit deel je" heading: the title says it.
    expect(find.text("Dit deel je"), findsNothing);
    expect(find.byKey(const Key("change_card_0")), findsOneWidget);
    expect(find.byKey(const Key("change_card_1")), findsOneWidget);
    expect(find.text("Paspoort"), findsWidgets);
    expect(find.text("NX4R7K2P9"), findsOneWidget);
  });

  testWidgets("the links of small choices", (tester) async {
    await _pump(tester, disclosureSession(drie(), id: _id));
    expect(_text(tester, "change_pick_0"), "Kies ander kaartje");
    expect(_text(tester, "change_pick_1"), "Kies ander e-mailadres");
  });

  testWidgets("de/het: Andere toetsinschrijving", (tester) async {
    await _pump(tester, disclosureSession(toets(), id: _id));
    expect(
      _text(tester, "change_pick_slot_0_exam"),
      "Kies andere toetsinschrijving",
    );
    expect(_link("change_pick_slot_0_personal"), findsNothing);
    expect(_link("change_combination_0"), findsNothing);
  });

  testWidgets("a slot of several cards: Kies welke je deelt", (tester) async {
    await _pump(tester, disclosureSession(meerdere(), id: _id));
    expect(_text(tester, "change_pick_0"), "Kies welke je deelt");
  });

  testWidgets("a big choice of several options: another combination", (
    tester,
  ) async {
    await _pump(tester, disclosureSession(opties(), id: _id));
    expect(_text(tester, "change_combination_0"), "Kies andere combinatie");
    expect(find.byKey(const Key("change_slot_0_passport")), findsOneWidget);
    expect(find.byKey(const Key("change_slot_0_adr")), findsOneWidget);
  });

  testWidgets("one card nothing can replace: no link", (tester) async {
    await _pump(tester, disclosureSession(ontvangen(), id: _id));
    expect(_link("change_pick_0"), findsNothing);
  });

  testWidgets("a card without values", (tester) async {
    await _pump(tester, disclosureSession(alleenkaartje(), id: _id));
    expect(
      find.descendant(
        of: _page,
        matching: find.text("Alleen dat je dit kaartje hebt"),
      ),
      findsOneWidget,
    );
  });

  group("optional data", () {
    testWidgets("Ook delen shares it at once; Niet delen stops it", (
      tester,
    ) async {
      await _pump(tester, disclosureSession(rijbewijs(), id: _id));
      expect(find.text("Optioneel"), findsOneWidget);
      expect(_text(tester, "change_optional_link_1"), "Deel ook");
      await tester.tap(_link("change_optional_link_1"));
      await tester.pumpAndSettle();
      expect(find.text("06 12345678"), findsOneWidget);
      expect(_link("change_optional_off_1"), findsOneWidget);
      await tester.tap(_link("change_optional_off_1"));
      await tester.pumpAndSettle();
      expect(find.text("06 12345678"), findsNothing);
      expect(_link("change_optional_link_1"), findsOneWidget);
    });

    testWidgets("not in the app: add it", (tester) async {
      await _pump(
        tester,
        disclosureSession(nietsnodig(), id: _id),
        via: DisclosureKeys.optionalHint,
      );
      expect(
        _text(tester, "change_optional_link_1"),
        "Voeg Mobiel telefoonnummer toe",
      );
      expect(find.text("Nog niet in je app"), findsOneWidget);
    });

    testWidgets("several combinations", (tester) async {
      await _pump(tester, disclosureSession(stressopt(), id: _id));
      expect(find.text("Twee mogelijkheden"), findsOneWidget);
      expect(_text(tester, "change_optional_link_1"), "Kies een combinatie");
    });
  });

  testWidgets("the card flies from the pile to its head, and back", (
    tester,
  ) async {
    final state = disclosureSession(eenvoudig(), id: _id);
    await pumpTestApp(
      tester,
      DisclosureFlow(
        session: state,
        onDismiss: () {},
        onClose: () {},
        onShare: (_, _) {},
      ),
      size: iphone14,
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
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(DisclosureKeys.pile));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key("spot_flight_e-1")), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key("spot_flight_e-1")), findsNothing);
    await tester.tap(find.byKey(const Key("change_done")));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key("spot_flight_e-1")), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(DisclosureKeys.overview), findsOneWidget);
  });

  testWidgets("a page of its own: a swipe anywhere takes it back", (
    tester,
  ) async {
    final state = disclosureSession(eenvoudig(), id: _id);
    await pumpTestApp(
      tester,
      DisclosureFlow(
        session: state,
        onDismiss: () {},
        onClose: () {},
        onShare: (_, _) {},
      ),
      size: iphone14,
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
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(DisclosureKeys.pile));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // It slides in from the side, over the share screen.
    final coming = tester.getTopLeft(find.byKey(const Key("change_page")));
    expect(coming.dx, greaterThan(0));
    await tester.pumpAndSettle();
    expect(_page, findsOneWidget);
    expect(
      find.byKey(DisclosureKeys.overview, skipOffstage: false),
      findsOneWidget,
    );
    // A swipe from the middle of the page, not only from the edge.
    await tester.dragFrom(const Offset(195, 500), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(_page, findsNothing);
    expect(find.byKey(DisclosureKeys.overview), findsOneWidget);
  });

  testWidgets("the button stays where it is while the page slides in and "
      "out; the bar changes in one cut, no fade", (tester) async {
    final state = disclosureSession(drie(), id: _id);
    await pumpTestApp(
      tester,
      DisclosureFlow(
        session: state,
        onDismiss: () {},
        onClose: () {},
        onShare: (_, _) {},
      ),
      size: iphone14,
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
    await tester.pumpAndSettle();
    final bar = find.byKey(const Key("flow_bar"));
    Finder pill() =>
        find.descendant(of: bar, matching: find.byType(PrimaryPillButton));
    final rest = tester.getRect(pill().last);
    // Every moment: one whole pill in its place, nothing fading over it.
    void cut(String label) {
      expect(pill(), findsOne);
      expect(tester.getRect(pill()), rest);
      // Not faded on its way in or out.
      var opacity = 1.0;
      pill().evaluate().single.visitAncestorElements((a) {
        final w = a.widget;
        if (w is Opacity) opacity *= w.opacity;
        if (w is FadeTransition) opacity *= w.opacity.value;
        return w.key != const Key("flow_bar");
      });
      expect(opacity, 1);
      expect(find.descendant(of: bar, matching: find.text(label)), findsOne);
      // Who asks is at the top of the overview, never in the bar.
      expect(
        find.descendant(of: bar, matching: find.byType(RequestorLogo)),
        findsNothing,
      );
    }

    expect(
      find.descendant(of: bar, matching: find.text("Deel gegevens")),
      findsOne,
    );

    await tester.tap(find.byKey(DisclosureKeys.pile));
    // The page is pushed this frame; the bar has changed by the next.
    await tester.pump();
    await tester.pump();
    for (var i = 0; i < 8; i++) {
      cut("Ga verder");
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(_page, findsOneWidget);
    expect(
      find.descendant(of: bar, matching: find.text("Ga verder")),
      findsOne,
    );
    expect(tester.getRect(pill().last), rest);

    await tester.tap(find.byKey(const Key("change_done")));
    await tester.pump();
    await tester.pump();
    for (var i = 0; i < 8; i++) {
      cut("Deel gegevens");
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: bar, matching: find.text("Deel gegevens")),
      findsOne,
    );
  });

  testWidgets("a photo opens full screen over the flow and its bar", (
    tester,
  ) async {
    const png =
        "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC";
    final state = disclosureSession(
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
    );
    await pumpTestApp(
      tester,
      DisclosureFlow(
        session: state,
        onDismiss: () {},
        onClose: () {},
        onShare: (_, _) {},
      ),
      size: iphone14,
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
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AttributePhoto));
    await tester.pumpAndSettle();
    final close = find.byKey(const Key("photo_viewer_close"));
    expect(close, findsOneWidget);
    // On the app's navigator, not the flow's: over the flow's bar.
    final root = tester.state<NavigatorState>(find.byType(Navigator).first);
    expect(ModalRoute.of(tester.element(close))!.navigator, root);
  });

  testWidgets("Klaar returns to the overview", (tester) async {
    await _pump(tester, disclosureSession(drie(), id: _id));
    await tester.tap(find.byKey(const Key("change_done")));
    await tester.pumpAndSettle();
    expect(_page, findsNothing);
    expect(find.byKey(DisclosureKeys.overview), findsOneWidget);
  });

  testWidgets("back returns to the overview", (tester) async {
    await _pump(tester, disclosureSession(drie(), id: _id));
    await tester.tap(find.byKey(const Key("change_back")));
    await tester.pumpAndSettle();
    expect(_page, findsNothing);
    expect(find.byKey(DisclosureKeys.overview), findsOneWidget);
  });

  testWidgets("signing", (tester) async {
    await _pump(
      tester,
      disclosureSession(drie(), type: SessionType.signature, id: _id),
    );
    expect(find.text("Kies waarmee je ondertekent"), findsWidgets);
    expect(
      find.text("Met deze kaartjes onderteken je het bericht."),
      findsOneWidget,
    );
  });

  group("held sideways", () {
    const size = iphone16ProSideways;
    {
      Finder panel() => find.byKey(DisclosureKeys.panel);

      /// The held column's own state: one scroll view, kept while the
      /// right column changes.
      ScrollableState held(WidgetTester tester) => tester.state(
        find.descendant(of: panel(), matching: find.byType(Scrollable)).first,
      );

      testWidgets("the left column held while Kies wat je deelt opens at "
          "the right", (tester) async {
        await _pump(
          tester,
          disclosureSession(drie(), id: _id),
          size: size,
          open: false,
        );
        expect(panel(), findsOneWidget);
        final before = held(tester);
        final rect = tester.getRect(panel());
        final hero = tester.element(
          find.descendant(of: panel(), matching: find.byType(PartyHero)),
        );
        await tester.ensureVisible(find.byKey(DisclosureKeys.pile));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(DisclosureKeys.pile));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        // Mid-slide too: the same column, where it was.
        expect(held(tester), same(before));
        expect(tester.getRect(panel()), rect);
        await tester.pumpAndSettle();
        expect(_page, findsOneWidget);
        expect(held(tester), same(before));
        expect(
          tester.element(
            find.descendant(of: panel(), matching: find.byType(PartyHero)),
          ),
          same(hero),
        );
        expect(tester.getRect(panel()), rect);

        // Its button is the page's, where the held column has it.
        final b = tester.getRect(find.byKey(const Key("change_done")));
        expect(b.left, greaterThanOrEqualTo(rect.left - 1));
        expect(b.right, lessThanOrEqualTo(rect.right + 1));
        // At the foot of the column, above its bottom inset (16 here).
        expect(b.bottom, closeTo(rect.bottom - 16, 1));

        // The back arrow above the right column, the title under it (not
        // under the arrow), the cards beside the held column.
        final back = tester.getRect(find.byKey(const Key("change_back")));
        expect(back.left, greaterThan(rect.right));
        final title = tester.getRect(
          find.descendant(of: _page, matching: find.text("Kies wat je deelt")),
        );
        expect(title.top, greaterThanOrEqualTo(back.bottom));
        expect(title.left, closeTo(back.left, 8));
        expect(
          tester.getTopLeft(find.byKey(const Key("change_card_0"))).dx,
          greaterThan(rect.right),
        );

        // Back: the right column goes back, the left stays.
        await tester.tap(find.byKey(const Key("change_back")));
        await tester.pumpAndSettle();
        expect(_page, findsNothing);
        expect(find.byKey(DisclosureKeys.overview), findsOneWidget);
        expect(held(tester), same(before));
      });

      testWidgets("the system back pops the right column", (tester) async {
        await _pump(tester, disclosureSession(drie(), id: _id), size: size);
        final before = held(tester);
        expect(_page, findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(_page, findsNothing);
        expect(find.byKey(DisclosureKeys.overview), findsOneWidget);
        expect(held(tester), same(before));
      });

      testWidgets("the party's page in the right column, the button kept", (
        tester,
      ) async {
        await _pump(
          tester,
          disclosureSession(drie(), id: _id),
          size: size,
          open: false,
        );
        final before = held(tester);
        final rect = tester.getRect(panel());
        await tester.tap(find.byKey(DisclosureKeys.partyLine));
        await tester.pumpAndSettle();
        final title = find.byKey(const Key("trust_page_title"));
        expect(title, findsOneWidget);
        expect(tester.getRect(title).left, greaterThan(rect.right));
        // Who it is stays at the left only.
        expect(find.byKey(const Key("trust_sheet_head")), findsNothing);
        expect(held(tester), same(before));
        // The share button stays, in the held column.
        final b = tester.getRect(find.byKey(DisclosureKeys.button));
        expect(b.right, lessThanOrEqualTo(rect.right + 1));
        await tester.tap(find.byKey(const Key("trust_page_back")));
        await tester.pumpAndSettle();
        expect(title, findsNothing);
        expect(held(tester), same(before));
      });
    }
  });

  for (final (name, size) in [
    ("on a tablet upright", ipadAir),
    ("on a tablet sideways", ipadAirSideways),
    ("on a large tablet", ipadPro12),
  ]) {
    group(name, () {
      Finder bar() => find.byKey(const Key("flow_bar"));
      Finder pill() =>
          find.descendant(of: bar(), matching: find.byType(PrimaryPillButton));
      Finder label(String text) =>
          find.descendant(of: bar(), matching: find.text(text));

      testWidgets("Kies wat je deelt: a page of its own in the middle, back "
          "at the top left, the button kept at the bottom", (tester) async {
        await _pump(
          tester,
          disclosureSession(drie(), id: _id),
          size: size,
          open: false,
        );
        expect(find.byKey(DisclosureKeys.panel), findsNothing);
        expect(label("Deel gegevens"), findsOne);
        final rest = tester.getRect(pill());
        // At most 360 wide, in the middle, at the bottom of the window.
        expect(rest.width, lessThanOrEqualTo(360.5));
        expect(rest.width, greaterThan(300));
        expect(rest.center.dx, closeTo(size.width / 2, 0.5));
        expect(rest.bottom, closeTo(size.height - 16, 1));

        await tester.ensureVisible(find.byKey(DisclosureKeys.pile));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(DisclosureKeys.pile));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        // Mid-slide: the one button where it was, already the page's.
        expect(pill(), findsOne);
        expect(tester.getRect(pill()), rest);
        expect(label("Ga verder"), findsOne);
        await tester.pumpAndSettle();
        expect(_page, findsOneWidget);
        expect(tester.getRect(pill()), rest);
        expect(label("Ga verder"), findsOne);
        expect(find.byKey(DisclosureKeys.panel), findsNothing);

        // A full page: the back arrow in the window's top left corner, no
        // close button.
        final back = tester.getRect(find.byKey(const Key("change_back")));
        expect(back.left, closeTo(16, 1));
        expect(back.top, lessThan(16));
        expect(find.byKey(const Key("session_close")), findsNothing);

        // The content 520 wide in the middle, the title and lead centred.
        final content = _contentOf(tester, _page);
        expect(content.width, closeTo(520, 0.5));
        expect(content.center.dx, closeTo(size.width / 2, 0.5));
        final card = tester.getRect(find.byKey(const Key("change_card_0")));
        expect(card.left, closeTo(content.left, 0.5));
        expect(card.width, closeTo(520, 0.5));
        for (final text in [
          "Kies wat je deelt",
          "Uit deze kaartjes komen je gegevens.",
        ]) {
          final t = find.descendant(of: _page, matching: find.text(text));
          expect(tester.widget<Text>(t).textAlign, TextAlign.center);
          expect(tester.getRect(t).center.dx, closeTo(size.width / 2, 0.5));
        }

        final top = tester.getRect(
          find.ancestor(
            of: find.byKey(const Key("change_back")),
            matching: find.byType(YiviAppBar),
          ),
        );
        final b = tester.getRect(bar());
        // In the middle of the height, between the bars.
        expect(content.top - top.bottom, closeTo(b.top - content.bottom, 2));

        // Back: the overview, its button in the same place.
        await tester.tap(find.byKey(const Key("change_back")));
        await tester.pumpAndSettle();
        expect(_page, findsNothing);
        expect(find.byKey(DisclosureKeys.overview), findsOneWidget);
        expect(label("Deel gegevens"), findsOne);
        expect(tester.getRect(pill()), rest);
      });

      testWidgets("the system back pops the page", (tester) async {
        await _pump(tester, disclosureSession(drie(), id: _id), size: size);
        expect(_page, findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(_page, findsNothing);
        expect(find.byKey(DisclosureKeys.overview), findsOneWidget);
        expect(label("Deel gegevens"), findsOne);
      });

      testWidgets("the party's page: a page of its own in the middle, back "
          "at the top left", (tester) async {
        await _pump(
          tester,
          disclosureSession(drie(), id: _id),
          size: size,
          open: false,
        );
        final rest = tester.getRect(pill());
        await tester.tap(find.byKey(DisclosureKeys.partyLine));
        await tester.pumpAndSettle();
        // The upright page, not two columns: who it is at its top.
        final page = find.byKey(const Key("requestor_trust_page"));
        expect(page, findsOneWidget);
        expect(find.byKey(const Key("trust_sheet_head")), findsOneWidget);
        expect(find.byKey(const Key("trust_page_title")), findsNothing);
        expect(find.byKey(DisclosureKeys.panel), findsNothing);
        final back = tester.getRect(find.byKey(const Key("trust_page_back")));
        expect(back.left, closeTo(16, 1));
        expect(back.top, lessThan(16));

        // 520 wide in the middle.
        final content = _contentOf(tester, page);
        expect(content.width, closeTo(520, 0.5));
        expect(content.center.dx, closeTo(size.width / 2, 0.5));
        final top = tester.getRect(
          find.ancestor(
            of: find.byKey(const Key("trust_page_back")),
            matching: find.byType(YiviAppBar),
          ),
        );
        if (content.height < size.height - top.bottom - 28) {
          // In the middle of the room under the bar (4 under it, 24 above
          // the bottom: the page's own margins).
          expect(
            content.top - (top.bottom + 4),
            closeTo(size.height - 24 - content.bottom, 2),
          );
        } else {
          // Higher than the room: 4 under the bar, and it scrolls.
          expect(content.top, closeTo(top.bottom + 4, 1));
          final scroll = tester.state<ScrollableState>(
            find.descendant(of: page, matching: find.byType(Scrollable)),
          );
          expect(scroll.position.maxScrollExtent, greaterThan(0));
        }

        await tester.tap(find.byKey(const Key("trust_page_back")));
        await tester.pumpAndSettle();
        expect(page, findsNothing);
        // The overview's button where it was.
        expect(tester.getRect(pill()), rest);
        expect(label("Deel gegevens"), findsOne);
      });
    });
  }

  testWidgets("upright phone: the party's page over the whole screen", (
    tester,
  ) async {
    await _pump(
      tester,
      disclosureSession(drie(), id: _id),
      size: iphone16Pro,
      open: false,
    );
    expect(find.byKey(DisclosureKeys.panel), findsNothing);
    await tester.tap(find.byKey(DisclosureKeys.partyLine));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key("trust_sheet_head")), findsOneWidget);
    expect(find.byKey(const Key("trust_page_title")), findsNothing);
  });
}

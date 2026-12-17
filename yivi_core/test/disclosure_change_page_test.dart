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
import "package:yivi_core/src/screens/session/requestor/requestor_card.dart";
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
  await tester.ensureVisible(find.byKey(via));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(via));
  await tester.pumpAndSettle();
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

  for (final (name, size) in [
    ("held sideways", iphone16ProSideways),
    ("on a tablet", ipadPro12),
  ]) {
    testWidgets("$name: the title and Klaar in the panel, the cards beside", (
      tester,
    ) async {
      await _pump(tester, disclosureSession(drie(), id: _id), size: size);
      final panel = find.byKey(DisclosureKeys.panel);
      expect(panel, findsOneWidget);
      // At the bottom of the panel, where its button is: the flow's bar,
      // which stays there while pages change.
      final p = tester.getRect(panel);
      final b = tester.getRect(find.byKey(const Key("change_done")));
      expect(b.left, greaterThanOrEqualTo(p.left - 1));
      expect(b.right, lessThanOrEqualTo(p.right + 1));
      // As the panel's own button: above its bottom inset (16 here).
      expect(b.bottom, closeTo(p.bottom - 16, 1));
      expect(
        tester.getTopLeft(find.byKey(const Key("change_card_0"))).dx,
        greaterThan(tester.getTopRight(panel).dx),
      );
    });
  }
}

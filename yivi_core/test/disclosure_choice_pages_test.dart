import "dart:async";

import "package:flutter/rendering.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/session_state.dart";
import "package:yivi_core/src/providers/last_shared_provider.dart";
import "package:yivi_core/src/providers/session_state_provider.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/session/disclosure/add_picker_page.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_flow.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_keys.dart";
import "package:yivi_core/src/screens/session/disclosure/which_card_page.dart";
import "package:yivi_core/src/screens/session/issue_flow/issue_sheet.dart";
import "package:yivi_core/src/screens/session/models/disclosure_plan_view.dart";
import "package:yivi_core/src/screens/session/requestor/party_hero.dart";
import "package:yivi_core/src/widgets/bars/app_bar.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";
import "package:yivi_core/src/widgets/credential_card/card_tile.dart";
import "package:yivi_core/src/widgets/flight/flight.dart";

import "disclosure_fixtures.dart";
import "support/devices.dart";
import "support/test_app.dart";

const _id = 9;

/// The change page of [plan], and the choice page behind [link] opened.
/// Returns where the request's later states go (a card added).
Future<StreamController<SessionState>> _open(
  WidgetTester tester,
  DisclosurePlan plan,
  String link, {
  Size size = iphone14,
  bool settle = true,
}) async {
  final state = disclosureSession(plan, id: _id);
  final states = StreamController<SessionState>.broadcast();
  addTearDown(states.close);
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
      sessionStateProvider(_id).overrideWith((ref) async* {
        yield state;
        yield* states.stream;
      }),
      walletCardsProvider.overrideWithValue(const []),
      sharesOfProvider(_id).overrideWith(
        (ref) =>
            (_) => LastShared.never,
      ),
    ],
  );
  await tester.pumpAndSettle();
  // Nothing shared yet (only optional data): the hint opens the page.
  final via = find.byKey(DisclosureKeys.pile).evaluate().isEmpty
      ? find.byKey(DisclosureKeys.optionalHint)
      : find.byKey(DisclosureKeys.pile);
  await tester.ensureVisible(via);
  await tester.pumpAndSettle();
  await tester.tap(via);
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(Key(link)));
  await tester.tap(find.byKey(Key(link)));
  if (settle) await tester.pumpAndSettle();
  return states;
}

/// The content of the choice page's column: from its first child's top to
/// its last child's bottom (the column itself fills the room).
Rect _contentOf(WidgetTester tester) {
  final view = find
      .descendant(
        of: find.byKey(const Key("choice_page")),
        matching: find.byType(SingleChildScrollView),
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

Finder _row(String hash) => find.byKey(Key("which_card_row_$hash"));
Finder get _sheet => find.byKey(const Key("which_card_sheet"));
Finder get _choose => find.byKey(const Key("which_card_choose"));

Finder get _back => find.byKey(const Key("choice_back"));
Finder get _done => find.byKey(const Key("choice_done"));
Finder get _change => find.byKey(const Key("change_page"));

/// Whether the bar of the choice page shows [title] (it fades in once the
/// page's own heading has scrolled under it).
bool _barTitleShown(WidgetTester tester, String title) {
  final fades = find.ancestor(
    of: find.text(title),
    matching: find.byType(AnimatedOpacity),
  );
  return fades.evaluate().any((e) => (e.widget as AnimatedOpacity).opacity > 0);
}

/// The sheet over the choice page: a card was added in it, and it closes,
/// as "Verder met delen" does.
Future<void> _cardAdded(WidgetTester tester) async {
  final sheet = find.byType(AddSheet);
  tester.widget<AddSheet>(sheet).onAdded!();
  Navigator.of(tester.element(sheet)).pop();
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  group("Welk kaartje deel je?", () {
    testWidgets("several kinds: whole cards; a tap selects, Kies applies", (
      tester,
    ) async {
      await _open(tester, drie(), "change_pick_0");
      expect(_sheet, findsOneWidget);
      expect(find.text("Welk kaartje deel je?"), findsWidgets);
      expect(find.text("Webshop heeft er maar één nodig."), findsOneWidget);
      expect(_row("pp-1"), findsOneWidget);
      expect(_row("pp-2"), findsOneWidget);
      expect(_row("dr-1"), findsOneWidget);
      await _tap(tester, _row("dr-1"));
      // Still open: a tap only selects.
      expect(_sheet, findsOneWidget);
      await _tap(tester, _choose);
      expect(_sheet, findsNothing);
      expect(find.text("5012345678"), findsOneWidget);
      expect(find.text("NX4R7K2P9"), findsNothing);
    });

    testWidgets("a page of its own: a back arrow, no close button, no sheet", (
      tester,
    ) async {
      await _open(tester, drie(), "change_pick_0");
      expect(_back, findsOneWidget);
      expect(find.byKey(const Key("session_close")), findsNothing);
      expect(find.byKey(const Key("glass_sheet")), findsNothing);
      expect(ModalRoute.of(tester.element(_sheet)), isA<PageRoute<void>>());
      // "Kies wat je deelt" is under it.
      expect(
        find.byKey(const Key("change_page"), skipOffstage: false),
        findsOneWidget,
      );
    });

    testWidgets("back discards what was picked", (tester) async {
      await _open(tester, drie(), "change_pick_0");
      await _tap(tester, _row("dr-1"));
      await _tap(tester, _back);
      expect(_sheet, findsNothing);
      expect(_change, findsOneWidget);
      expect(find.text("NX4R7K2P9"), findsOneWidget);
      expect(find.text("5012345678"), findsNothing);
    });

    testWidgets("the system back discards what was picked", (tester) async {
      await _open(tester, drie(), "change_pick_0");
      await _tap(tester, _row("dr-1"));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
      expect(_change, findsOneWidget);
      expect(find.text("NX4R7K2P9"), findsOneWidget);
    });

    testWidgets("identical cards are one row", (tester) async {
      await _open(tester, keuze(), "change_pick_0");
      expect(_row("pp-2"), findsNothing);
      expect(find.text("twee kaartjes met dezelfde gegevens"), findsOneWidget);
    });

    testWidgets("a revoked card is last, without a radio", (tester) async {
      await _open(tester, eeningetrokken(), "change_pick_0");
      expect(
        find.text("Ingetrokken. Dit kaartje kun je niet meer delen."),
        findsOneWidget,
      );
      final ys = [
        for (final h in ["e-1", "e-2", "e-3"]) tester.getTopLeft(_row(h)).dy,
      ];
      expect(ys, orderedEquals([...ys]..sort()));
      expect(
        find.descendant(
          of: _row("e-3"),
          matching: find.byType(GestureDetector),
        ),
        findsNothing,
      );
    });

    testWidgets("the title once: the bar's only after scrolling", (
      tester,
    ) async {
      await _open(tester, drie(), "change_pick_0");
      expect(find.text("Welk kaartje deel je?"), findsWidgets);
      expect(_barTitleShown(tester, "Welk kaartje deel je?"), isFalse);
      await tester.drag(
        find.byKey(const Key("choice_page")),
        const Offset(0, -200),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(_barTitleShown(tester, "Welk kaartje deel je?"), isTrue);
    });

    testWidgets("rows not picked are not greyed", (tester) async {
      await _open(tester, drie(), "change_pick_0");
      for (final hash in ["pp-1", "pp-2", "dr-1"]) {
        expect(
          find.descendant(
            of: _row(hash),
            matching: find.byWidgetPredicate(
              (w) => w is Opacity && w.opacity < 1,
            ),
          ),
          findsNothing,
          reason: hash,
        );
      }
    });

    testWidgets("adding another card offers kinds already in the app too, "
        "in a sheet over the page; closing it leaves the page as it was", (
      tester,
    ) async {
      await _open(tester, drie(), "change_pick_0");
      await _tap(tester, _row("dr-1"));
      await _tap(tester, find.text("Voeg ander kaartje toe"));
      Finder addRow(String kind) => find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith("sheet_add_$kind#"),
      );
      expect(find.text("Kies wat je toevoegt"), findsWidgets);
      expect(addRow("passport"), findsOneWidget);
      expect(addRow("idcard"), findsOneWidget);
      expect(addRow("driving"), findsOneWidget);
      // A sheet of its own over the page, which stays under it.
      expect(find.byType(AddSheet), findsOneWidget);
      expect(find.byKey(const Key("glass_sheet")), findsOneWidget);
      expect(
        find.byKey(const Key("which_card_sheet"), skipOffstage: false),
        findsOneWidget,
      );
      // Its first page: closed, not back.
      expect(
        find.descendant(
          of: find.byType(AddSheet),
          matching: find.byKey(const Key("irma_app_bar_leading")),
        ),
        findsNothing,
      );
      await tester.tap(find.bySemanticsLabel("Sluit").last);
      await tester.pumpAndSettle();
      expect(find.byType(AddSheet), findsNothing);
      expect(_sheet, findsOneWidget);
      // What was picked on the page is still picked.
      await _tap(tester, _choose);
      expect(find.text("5012345678"), findsOneWidget);
    });

    testWidgets("one kind to add: the sheet opens on its details, over the "
        "page", (tester) async {
      await _open(tester, eenvoudig(), "change_pick_0");
      await _tap(tester, find.byKey(const Key("which_card_add")));
      expect(find.byType(AddSheet), findsOneWidget);
      expect(find.text("Kies wat je toevoegt"), findsNothing);
      expect(
        find.byKey(const Key("which_card_sheet"), skipOffstage: false),
        findsOneWidget,
      );
      await tester.tap(find.bySemanticsLabel("Sluit").last);
      await tester.pumpAndSettle();
      expect(find.byType(AddSheet), findsNothing);
      expect(
        find.byKey(const Key("which_card_add")).hitTestable(),
        findsOneWidget,
      );
    });

    testWidgets("a card added closes the sheet and the page; it is the "
        "chosen card on Kies wat je deelt", (tester) async {
      final states = await _open(tester, eenvoudig(), "change_pick_0");
      await _tap(tester, find.byKey(const Key("which_card_add")));
      // The request now holds the new card.
      states.add(
        disclosureSession(
          plan([
            one(
              slot(email, [
                card(email, mail1, hash: "e-1"),
                card(email, mail2, hash: "e-9"),
              ]),
            ),
          ]),
          id: _id,
        ),
      );
      await tester.pumpAndSettle();
      await _cardAdded(tester);
      expect(find.byType(AddSheet), findsNothing);
      expect(_sheet, findsNothing);
      expect(_change, findsOneWidget);
      expect(find.text("s.devries@werk.example"), findsOneWidget);
      expect(find.text("sanne@example.nl"), findsNothing);
    });

    testWidgets("one card: no radio; Klaar only goes back", (tester) async {
      await _open(tester, eenvoudig(), "change_pick_0");
      expect(_choose, findsNothing);
      expect(
        find.bySemanticsLabel("Voeg ander e-mailadres toe"),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _done, matching: find.text("Ga verder")),
        findsOneWidget,
      );
      await _tap(tester, _done);
      expect(_sheet, findsNothing);
      expect(_change, findsOneWidget);
      expect(find.text("sanne@example.nl"), findsOneWidget);
    });

    testWidgets("optional: Niet delen first, selected while off", (
      tester,
    ) async {
      await _open(
        tester,
        plan([
          one(
            slot(email, [
              card(email, mail1, hash: "e-1"),
              card(email, mail2, hash: "e-2"),
            ]),
            opt: true,
          ),
        ]),
        "change_optional_link_0",
      );
      expect(find.byKey(const Key("which_card_nothing")), findsOneWidget);
      expect(
        find.text("Webshop vraagt hierom, maar het hoeft niet."),
        findsOneWidget,
      );
      await _tap(tester, _row("e-2"));
      await _tap(tester, _choose);
      expect(find.text("s.devries@werk.example"), findsOneWidget);
      expect(find.byKey(const Key("change_optional_off_0")), findsOneWidget);
    });

    testWidgets("several: ticks, Klaar, one stays", (tester) async {
      await _open(tester, meerdere(), "change_pick_0");
      expect(find.text("Welke kaartjes deel je?"), findsWidgets);
      await _tap(tester, _row("d-2"));
      await _tap(tester, find.byKey(const Key("which_card_done")));
      expect(find.text("Master Zorgmanagement"), findsNothing);
      expect(find.text("HBO Verpleegkunde"), findsOneWidget);
    });

    testWidgets("a card in two sets says so", (tester) async {
      await _open(tester, tweesets(), "change_pick_0");
      expect(find.byKey(const Key("which_card_linked")), findsOneWidget);
    });
  });

  group("Welke combinatie deel je?", () {
    testWidgets("complete first, the incomplete one to add", (tester) async {
      await _open(tester, opties(), "change_combination_0");
      expect(find.text("Welke combinatie deel je?"), findsWidgets);
      // The title once: the bar's only after scrolling.
      expect(_barTitleShown(tester, "Welke combinatie deel je?"), isFalse);
      final ys = [
        for (final o in [0, 1, 2])
          tester.getTopLeft(find.byKey(Key("combination_option_$o"))).dy,
      ];
      expect(ys, orderedEquals([...ys]..sort()));
      expect(find.text("Nog toevoegen: Rijbewijs"), findsOneWidget);
      expect(find.byKey(const Key("combination_add_2")), findsOneWidget);
      await _tap(tester, find.byKey(const Key("combination_option_1")));
      await _tap(tester, find.byKey(const Key("combination_choose")));
      expect(find.byKey(const Key("which_combination_sheet")), findsNothing);
      expect(find.byKey(const Key("change_slot_0_personal")), findsOneWidget);
    });

    testWidgets("one complete option: no radio, Klaar", (tester) async {
      await _open(
        tester,
        plan([
          choice([
            option([
              slot(personal, [card(personal, id3, hash: "pg-1")]),
            ]),
            option([
              slot(driving, [], asks: doc),
              slot(address, [card(address, adr, hash: "a-1")], id: "adr"),
            ]),
          ]),
        ]),
        "change_combination_0",
      );
      expect(find.byKey(const Key("combination_choose")), findsNothing);
      expect(find.byKey(const Key("combination_add_1")), findsOneWidget);
      await _tap(tester, _done);
      expect(find.byKey(const Key("which_combination_sheet")), findsNothing);
      expect(_change, findsOneWidget);
    });

    testWidgets("back discards the combination picked", (tester) async {
      await _open(tester, opties(), "change_combination_0");
      await _tap(tester, find.byKey(const Key("combination_option_1")));
      await _tap(tester, _back);
      expect(find.byKey(const Key("which_combination_sheet")), findsNothing);
      expect(find.byKey(const Key("change_slot_0_personal")), findsNothing);
    });

    testWidgets("adding the incomplete one: a sheet over the page", (
      tester,
    ) async {
      await _open(tester, opties(), "change_combination_0");
      await _tap(tester, find.byKey(const Key("combination_add_2")));
      expect(find.byType(AddSheet), findsOneWidget);
      await tester.tap(find.bySemanticsLabel("Sluit").last);
      await tester.pumpAndSettle();
      expect(find.byType(AddSheet), findsNothing);
      expect(find.byKey(const Key("which_combination_sheet")), findsOneWidget);
    });

    testWidgets("optional: Niet delen", (tester) async {
      await _open(tester, stressopt(), "change_optional_link_1");
      expect(find.byKey(const Key("combination_nothing")), findsOneWidget);
      await _tap(tester, find.byKey(const Key("combination_option_0")));
      await _tap(tester, find.byKey(const Key("combination_choose")));
      expect(find.byKey(const Key("change_optional_off_1")), findsOneWidget);
    });
  });

  group("cards in flight", () {
    Set<String> flying() => {
      for (final e
          in find
              .byWidgetPredicate(
                (w) =>
                    w.key is ValueKey<String> &&
                    (w.key! as ValueKey<String>).value.startsWith(
                      "spot_flight_",
                    ),
              )
              .evaluate())
        (e.widget.key! as ValueKey<String>).value.substring(
          "spot_flight_".length,
        ),
    };

    testWidgets("only the cards of the choice fly to the page and back", (
      tester,
    ) async {
      // Two choices: a passport (pp-1) and an e-mail address (e-1).
      await _open(tester, drie(), "change_pick_0", settle: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(flying(), {"pp-1"});
      await tester.pumpAndSettle();
      expect(Flight.isFlying, isFalse);

      await _tap(tester, _row("dr-1"));
      await tester.tap(_choose);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // The card picked flies back to its place, and nothing else.
      expect(flying(), {"dr-1"});
      await tester.pumpAndSettle();
      expect(_change, findsOneWidget);
    });

    testWidgets("a slot's page: only that slot's card flies, not the other "
        "card of its combination", (tester) async {
      await _open(
        tester,
        combinatie(),
        "change_pick_slot_0_email",
        settle: false,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(flying(), {"e-1"});
      await tester.pumpAndSettle();
    });

    testWidgets("back: the card in use flies back", (tester) async {
      await _open(tester, drie(), "change_pick_0");
      await tester.tap(_back);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(flying(), {"pp-1"});
      await tester.pumpAndSettle();
    });
  });

  testWidgets("held sideways: the page in the right column, its button the "
      "held column's", (tester) async {
    await _open(tester, drie(), "change_pick_0", size: iphone16ProSideways);
    final panel = find.byKey(DisclosureKeys.panel);
    expect(panel, findsOneWidget);
    // The held column keeps who asks; the button there is the page's.
    final p = tester.getRect(panel);
    final b = tester.getRect(_choose);
    expect(b.left, greaterThanOrEqualTo(p.left - 1));
    expect(b.right, lessThanOrEqualTo(p.right + 1));
    final hero = find.descendant(of: panel, matching: find.byType(PartyHero));
    expect(hero, findsOneWidget);
    expect(b.bottom, closeTo(p.bottom - 16, 1));
    // The back arrow above the right column, the title under it.
    final back = tester.getRect(_back);
    expect(back.left, greaterThan(p.right));
    final title = tester.getRect(
      find
          .descendant(
            of: find.byKey(const Key("choice_page")),
            matching: find.byType(Text),
          )
          .first,
    );
    expect(title.top, greaterThanOrEqualTo(back.bottom));
    expect(title.left, closeTo(back.left, 8));
    expect(tester.getTopLeft(_row("pp-1")).dx, greaterThan(p.right));
    await _tap(tester, _row("dr-1"));
    await _tap(tester, _choose);
    expect(_sheet, findsNothing);
    expect(find.text("5012345678"), findsOneWidget);
  });

  for (final (name, size) in [
    ("on a tablet upright", ipadAir),
    ("on a tablet sideways", ipadAirSideways),
  ]) {
    Finder bar() => find.byKey(const Key("flow_bar"));
    Rect barOf(WidgetTester tester) => tester.getRect(
      find.ancestor(of: _back, matching: find.byType(YiviAppBar)),
    );

    /// The page as on an upright phone: no held column, the back arrow in
    /// the window's corner, the content 520 wide in the middle with its
    /// title centred, and the flow's button at the bottom, at most 360
    /// wide in the middle.
    void expectOneColumn(WidgetTester tester, String title) {
      expect(find.byKey(DisclosureKeys.panel), findsNothing);
      expect(find.byType(PartyHero), findsNothing);
      final back = tester.getRect(_back);
      expect(back.left, closeTo(16, 1));
      expect(back.top, lessThan(16));
      expect(find.byKey(const Key("session_close")), findsNothing);

      final content = _contentOf(tester);
      expect(content.width, closeTo(520, 0.5));
      expect(content.center.dx, closeTo(size.width / 2, 0.5));
      final t = find.descendant(
        of: find.byKey(const Key("choice_page")),
        matching: find.text(title),
      );
      expect(tester.widget<Text>(t).textAlign, TextAlign.center);
      expect(tester.getRect(t).center.dx, closeTo(size.width / 2, 0.5));

      final b = tester.getRect(_choose);
      expect(find.descendant(of: bar(), matching: _choose), findsOneWidget);
      expect(b.width, lessThanOrEqualTo(360.5));
      expect(b.width, greaterThan(300));
      expect(b.center.dx, closeTo(size.width / 2, 0.5));
      expect(b.bottom, closeTo(size.height - 16, 1));
    }

    testWidgets("$name: a page of its own in the middle, the title centred, "
        "its button the flow's at the bottom", (tester) async {
      await _open(tester, keuze(), "change_pick_1", size: size);
      expectOneColumn(tester, "Welk kaartje deel je?");
      // Short: in the middle of the height, between the bars.
      final content = _contentOf(tester);
      expect(
        content.top - barOf(tester).bottom,
        closeTo(tester.getRect(bar()).top - content.bottom, 2),
      );
      final row = tester.getRect(_row("e-2"));
      expect(row.left, closeTo(content.left, 0.5));
      expect(row.width, closeTo(520, 0.5));
    });

    testWidgets("$name: higher than the room, it starts at the top and "
        "scrolls; Kies applies", (tester) async {
      await _open(tester, drie(), "change_pick_0", size: size);
      expectOneColumn(tester, "Welk kaartje deel je?");
      final content = _contentOf(tester);
      final top = barOf(tester);
      expect(
        content.height,
        greaterThan(tester.getRect(bar()).top - top.bottom),
      );
      expect(content.top, closeTo(top.bottom + 16, 1));
      expect(
        tester
            .state<ScrollableState>(
              find.descendant(
                of: find.byKey(const Key("choice_page")),
                matching: find.byType(Scrollable),
              ),
            )
            .position
            .maxScrollExtent,
        greaterThan(0),
      );
      expect(_row("pp-1"), findsOneWidget);
      await _tap(tester, _row("dr-1"));
      await _tap(tester, _choose);
      expect(_sheet, findsNothing);
      expect(find.text("5012345678"), findsOneWidget);
      // Back on Kies wat je deelt: the button in the same place, its label
      // the page's.
      expect(_change, findsOneWidget);
      expect(
        find.descendant(of: bar(), matching: find.text("Ga verder")),
        findsOneWidget,
      );
    });
  }

  group("the first page of an add sheet has no back", () {
    /// Whether the sheet on top shows a back arrow.
    bool sheetBack(WidgetTester tester) => find
        .descendant(
          of: find.byKey(const Key("glass_sheet")),
          matching: find.byKey(const Key("irma_app_bar_leading")),
        )
        .hitTestable()
        .evaluate()
        .isNotEmpty;

    Future<void> pumpAddStep(WidgetTester tester, DisclosurePlan plan) async {
      final state = disclosureSession(plan, id: _id);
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
    }

    final ways = <(String, Future<void> Function(WidgetTester))>[
      (
        "the add step, one way",
        (tester) async {
          await pumpAddStep(tester, ontbreekt());
          await _tap(tester, find.bySemanticsLabel("Voeg E-mailadres toe"));
        },
      ),
      (
        "the add step, several ways",
        (tester) async {
          await pumpAddStep(tester, afmaken());
          await _tap(tester, find.text("Kies wat je toevoegt"));
        },
      ),
      (
        "a choice page, one way",
        (tester) async {
          await _open(tester, eenvoudig(), "change_pick_0");
          await _tap(tester, find.byKey(const Key("which_card_add")));
        },
      ),
      (
        "a choice page, several ways",
        (tester) async {
          await _open(tester, drie(), "change_pick_0");
          await _tap(tester, find.text("Voeg ander kaartje toe"));
        },
      ),
      (
        "an incomplete combination",
        (tester) async {
          await _open(tester, opties(), "change_combination_0");
          await _tap(tester, find.byKey(const Key("combination_add_2")));
        },
      ),
    ];
    testWidgets("picking a way: its details slide in, no card flies there", (
      tester,
    ) async {
      await pumpAddStep(tester, afmaken());
      await _tap(tester, find.text("Kies wat je toevoegt"));
      await tester.tap(find.byKey(DisclosureKeys.addPickerRow(0)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(Flight.isFlying, isFalse);
      await tester.pumpAndSettle();
      expect(find.byKey(DisclosureKeys.addPicker), findsNothing);
    });

    testWidgets("the page after it has back, to the first", (tester) async {
      await pumpAddStep(tester, afmaken());
      await _tap(tester, find.text("Kies wat je toevoegt"));
      await _tap(tester, find.byKey(DisclosureKeys.addPickerRow(0)));
      expect(find.byKey(DisclosureKeys.addPicker), findsNothing);
      expect(sheetBack(tester), isTrue);
    });

    for (final (name, open) in ways) {
      testWidgets(name, (tester) async {
        await open(tester);
        expect(find.byType(AddSheet), findsOneWidget);
        expect(sheetBack(tester), isFalse);
        // Its close button is the way out.
        expect(find.bySemanticsLabel("Sluit"), findsWidgets);
      });
    }
  });

  group("the add sheet's frame", () {
    Future<void> pumpAddStep(WidgetTester tester, DisclosurePlan plan) async {
      final state = disclosureSession(plan, id: _id);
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
    }

    testWidgets("no Voor {partij} pill; a way of two cards says which card "
        "on its first step", (tester) async {
      await pumpAddStep(tester, optiesleeg());
      await _tap(tester, find.text("Kies wat je toevoegt"));
      await _tap(tester, find.byKey(DisclosureKeys.addPickerRow(1)));
      expect(find.text("Kaartje 1 van 2"), findsOneWidget);
      expect(find.textContaining("Voor Webshop"), findsNothing);
    });

    testWidgets("a card on its own: no such line", (tester) async {
      await pumpAddStep(tester, ontbreekt());
      await _tap(tester, find.bySemanticsLabel("Voeg E-mailadres toe"));
      expect(find.byKey(const Key("add_details_card_of_set")), findsNothing);
      expect(find.textContaining("Voor Webshop"), findsNothing);
    });

    testWidgets("Gelukt inside a request: Terug naar {partij}", (tester) async {
      await pumpAddStep(tester, ontbreekt());
      await _tap(tester, find.bySemanticsLabel("Voeg E-mailadres toe"));
      final host = tester.widget<IssueSheet>(find.byType(IssueSheet)).host;
      final action = host.successAction(const []);
      expect(action.key, const Key("sheet_back_to_request"));
      expect(action.label, "Ga terug naar Webshop");
    });
  });

  testWidgets("card pictures as big as in the app's other card views", (
    tester,
  ) async {
    await _open(tester, drie(), "change_pick_0");
    final art = tester.widget<CredentialCardArt>(
      find
          .descendant(
            of: _row("pp-1"),
            matching: find.byType(CredentialCardArt),
          )
          .first,
    );
    expect(art.width, CardTile.miniWidth);
    await _tap(tester, _back);
    final head = tester.widget<CredentialCardArt>(
      find
          .descendant(
            of: find.byKey(const Key("change_card_0")),
            matching: find.byType(CredentialCardArt),
          )
          .first,
    );
    expect(head.width, CardTile.miniWidth);
  });

  testWidgets("a choice of single values: the radio in the middle of the "
      "row", (tester) async {
    await _open(tester, keuze(), "change_pick_1");
    final row = _row("e-2");
    expect(tester.widget<PickRow>(row).centred, isTrue);
    final rowRect = tester.getRect(row);
    final radio = tester.getRect(
      find.descendant(of: row, matching: find.byType(Container)).last,
    );
    expect(radio.center.dy, closeTo(rowRect.center.dy, 1));
  });

  testWidgets("cards with several values: the radio stays at the top", (
    tester,
  ) async {
    await _open(tester, drie(), "change_pick_0");
    expect(tester.widget<PickRow>(_row("dr-1")).centred, isFalse);
  });
}

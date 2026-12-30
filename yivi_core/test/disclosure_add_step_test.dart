import "dart:async";

import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/session_state.dart";
import "package:yivi_core/src/providers/last_shared_provider.dart";
import "package:yivi_core/src/providers/session_state_provider.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/session/disclosure/add_sheet.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_flow.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_keys.dart";
import "package:yivi_core/src/screens/session/issuance/issue_website_step.dart";
import "package:yivi_core/src/screens/session/models/disclosure_plan_view.dart";
import "package:yivi_core/src/screens/session/requestor/party_hero.dart";
import "package:yivi_core/src/widgets/bars/app_bar.dart";
import "package:yivi_core/src/widgets/buttons/pill_buttons.dart";
import "package:yivi_core/src/widgets/credential_card/attribute_list/value_tag.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";
import "package:yivi_core/src/widgets/credential_card/credential_type_thumbnail.dart";
import "package:yivi_core/src/widgets/flight/flight.dart";
import "package:yivi_core/src/widgets/surfaces/corner_badge.dart";
import "package:yivi_core/src/widgets/surfaces/list_row.dart";

import "disclosure_fixtures.dart";
import "support/devices.dart";
import "support/session_card.dart";
import "support/test_app.dart";

const _id = 5;

class _Run {
  final StreamController<SessionState> states;
  final closes = <void>[];
  _Run(this.states);

  void emit(SessionState s) => states.add(s);
}

/// The flow of [first] in Dutch, its later states sent with [_Run.emit].
Future<_Run> _pump(
  WidgetTester tester,
  SessionState first, {
  List<Credential> wallet = const [],
  Size size = iphone14,
}) async {
  final states = StreamController<SessionState>.broadcast();
  addTearDown(states.close);
  final run = _Run(states);
  var latest = first;
  await pumpTestApp(
    tester,
    StreamBuilder<SessionState>(
      stream: states.stream,
      initialData: first,
      builder: (context, snap) => DisclosureFlow(
        session: snap.data!,
        onDismiss: () {},
        onClose: () => run.closes.add(null),
        onShare: (_, _) {},
      ),
    ),
    size: size,
    locale: const Locale("nl", "NL"),
    overrides: [
      sessionStateProvider(_id).overrideWith((ref) async* {
        yield latest;
        await for (final s in states.stream) {
          latest = s;
          yield s;
        }
      }),
      walletCardsProvider.overrideWithValue(wallet),
      sharesOfProvider(_id).overrideWith(
        (ref) =>
            (_) => LastShared.never,
      ),
    ],
  );
  await tester.pumpAndSettle();
  return run;
}

Finder _row(int i) => find.byKey(Key("add_step_row_$i"));
Finder _inRow(int i, String text) =>
    find.descendant(of: _row(i), matching: find.text(text));

/// The hero's grey sentence, above the party's name.
const _heading = "Je mist nog gegevens voor";

/// Whether the button is the quiet one (closing a request that cannot be
/// finished) rather than the red one.
bool _neutralButton(WidgetTester tester) => tester
    .widgetList<PillButton>(
      find.descendant(
        of: find.byKey(DisclosureKeys.next),
        matching: find.byType(PillButton),
      ),
    )
    .any((b) => b.style == PillStyle.neutral);

void main() {
  group("which: the picture or the rows", () {
    AddStepRow? pick(DisclosurePlan p, {List<Credential> wallet = const []}) =>
        addStepPictureRow(p, [
          for (final (i, c) in p.choices.indexed)
            if (needsWork(c)) i,
        ], wallet: wallet);

    test("one card, no choice: its picture", () {
      expect(pick(ontbreekt())?.choice, 1);
    });

    test("one of several single cards: their picture", () {
      expect(pick(hotel())?.choice, 0);
      expect(pick(hotel())?.state, AddRowState.severalCards);
    });

    test("a card to add again is still one card", () {
      expect(pick(ingetrokken()), isNotNull);
    });

    test("two rows, a set, ways of several cards: the rows", () {
      expect(pick(gemeente()), isNull);
      expect(pick(set()), isNull);
      expect(pick(optiesleeg()), isNull);
    });

    test("another value in the app, or a card of another kind: the rows", () {
      expect(pick(parkeren(), wallet: parkerenWallet()), isNull);
      final p = ontbreekt();
      expect(
        pick(
          DisclosurePlan(
            choices: p.choices,
            wrongCredentialIssued: walletCard(phone, tel),
          ),
        ),
        isNull,
      );
    });

    test("nothing that stops the request, nothing done", () {
      expect(pick(kanniet()), isNull);
      // Once it is added the row is done: the rows again.
      expect(
        addStepPictureRow(
          plan([
            one(slot(personal, [card(personal, id3.sublist(0, 2))])),
            one(slot(email, [card(email, mail1, hash: "e-new")])),
          ]),
          [1],
        ),
        isNull,
      );
    });
  });

  group("the add step", () {
    testWidgets("one card missing: who asks, its picture, the button", (
      tester,
    ) async {
      await _pump(tester, disclosureSession(ontbreekt(), id: _id));
      expect(find.byKey(DisclosureKeys.addStep), findsOneWidget);
      // Who asks: the header, no bar with the party at the top.
      expect(find.byType(PartyHero), findsOneWidget);
      expect(find.text(_heading), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(DisclosureKeys.title)).data,
        "Webshop",
      );
      // A screen reader still hears who asks, and for what.
      expect(
        find.bySemanticsLabel("Webshop vraagt om gegevens die je nog mist"),
        findsOneWidget,
      );
      expect(find.textContaining("Bekende partij"), findsOneWidget);
      // No arrow on the logo: nothing moves yet.
      expect(
        find.descendant(
          of: find.byType(PartyHero),
          matching: find.byType(CornerBadge),
        ),
        findsNothing,
      );
      expect(find.text("Voeg eerst dit kaartje toe"), findsOneWidget);
      expect(find.byKey(DisclosureKeys.lead), findsNothing);
      expect(find.byKey(const Key("requestor_compact_bar")), findsNothing);
      // The card drawn, the name and the issuer under it; no row.
      final picture = find.byKey(DisclosureKeys.addPicture);
      expect(picture, findsOneWidget);
      expect(
        find.descendant(of: picture, matching: find.byType(CredentialTypeCard)),
        findsOneWidget,
      );
      expect(tester.getSize(picture).width, 190);
      expect(_inRow(1, "E-mailadres"), findsWidgets);
      // Under the card, and on the card itself.
      expect(_inRow(1, "Yivi"), findsNWidgets(2));
      expect(
        find.descendant(
          of: _row(1),
          matching: find.byIcon(Icons.chevron_right_rounded),
        ),
        findsNothing,
      );
      // What to do, 18 under the header, and the card under that.
      final section = tester.getRect(find.byKey(DisclosureKeys.addSection));
      expect(
        section.top - tester.getRect(find.byType(PartyHero)).bottom,
        closeTo(18, 0.5),
      );
      expect(tester.getRect(_row(1)).top, greaterThanOrEqualTo(section.bottom));
      expect(find.bySemanticsLabel("Voeg E-mailadres toe"), findsOneWidget);
      // The row of a choice that was fine is not there.
      expect(_row(0), findsNothing);
    });

    testWidgets("the picture is one button named by the card; a tap adds", (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, disclosureSession(ontbreekt(), id: _id));
      expect(
        tester.getSemantics(_row(1)),
        isSemantics(isButton: true, label: "E-mailadres"),
      );
      await tester.tap(_row(1));
      await tester.pumpAndSettle();
      expect(find.byType(AddSheet), findsOneWidget);
      semantics.dispose();
    });

    testWidgets("an added card lands on the picture's card", (tester) async {
      await _pump(tester, disclosureSession(ontbreekt(), id: _id));
      final spot = find.descendant(
        of: find.byKey(DisclosureKeys.addPicture),
        matching: find.byType(FlightSpot),
      );
      expect(spot, findsOneWidget);
      expect(
        find.descendant(of: spot, matching: find.byType(CredentialTypeCard)),
        findsOneWidget,
      );
    });

    testWidgets("one of several cards: three fanned, Kies een kaartje", (
      tester,
    ) async {
      await _pump(tester, disclosureSession(hotel(), id: _id));
      final picture = find.byKey(DisclosureKeys.addPicture);
      expect(
        find.descendant(of: picture, matching: find.byType(CredentialTypeCard)),
        findsNWidgets(3),
      );
      expect(
        _inRow(0, "Paspoort, Identiteitskaart of Rijbewijs"),
        findsOneWidget,
      );
      expect(_inRow(0, "Kies er één om toe te voegen."), findsOneWidget);
      expect(find.text("Kies een kaartje"), findsOneWidget);
      // The first in front, upright; the others turned.
      final cards = tester
          .widgetList<Transform>(
            find.descendant(of: picture, matching: find.byType(Transform)),
          )
          .length;
      expect(cards, greaterThanOrEqualTo(2));
    });

    testWidgets("two rows: the rows, each with its line", (tester) async {
      await _pump(tester, disclosureSession(gemeente(), id: _id));
      expect(find.text(_heading), findsOneWidget);
      expect(find.byKey(DisclosureKeys.addPicture), findsNothing);
      expect(_row(0), findsOneWidget);
      expect(_row(1), findsOneWidget);
      expect(
        find.bySemanticsLabel("Voeg Persoonsgegevens toe"),
        findsOneWidget,
      );
    });

    testWidgets("a set with part in the app: a row", (tester) async {
      await _pump(tester, disclosureSession(set(), id: _id));
      expect(find.text(_heading), findsOneWidget);
      expect(find.byKey(DisclosureKeys.addPicture), findsNothing);
      expect(_inRow(0, "Persoonsgegevens + Adres"), findsOneWidget);
      expect(_inRow(0, "Horen bij elkaar · 1 van 2 in je app"), findsOneWidget);
      expect(find.text("Voeg Adres toe"), findsOneWidget);
    });

    testWidgets("ways of several cards: the choice of three, a row", (
      tester,
    ) async {
      await _pump(tester, disclosureSession(optiesleeg(), id: _id));
      expect(_inRow(0, "Kies uit drie mogelijkheden"), findsOneWidget);
      expect(
        _inRow(0, "Persoonsgegevens · Paspoort + Adres · Rijbewijs + Adres"),
        findsOneWidget,
      );
      expect(find.text("Kies wat je toevoegt"), findsOneWidget);
    });

    testWidgets("an expired card: say so, add again", (tester) async {
      await _pump(
        tester,
        disclosureSession(
          plan([
            one(
              slot(passport, [
                card(passport, doc, reason: UnusableReason.expired),
              ]),
            ),
          ]),
          id: _id,
        ),
      );
      expect(_inRow(0, "Verlopen. Voeg het opnieuw toe."), findsOneWidget);
      expect(
        find.bySemanticsLabel("Voeg Paspoort opnieuw toe"),
        findsOneWidget,
      );
    });

    testWidgets("revoked, one of several ways", (tester) async {
      await _pump(tester, disclosureSession(verlopen(), id: _id));
      expect(
        _inRow(0, "Paspoort is verlopen. Kies er één om toe te voegen."),
        findsOneWidget,
      );
    });

    testWidgets("a revoked card one can add again", (tester) async {
      await _pump(tester, disclosureSession(ingetrokken(), id: _id));
      expect(_inRow(0, "Ingetrokken. Voeg het opnieuw toe."), findsOneWidget);
      expect(
        find.bySemanticsLabel("Voeg Persoonsgegevens opnieuw toe"),
        findsOneWidget,
      );
    });

    testWidgets("a value is asked: the blue tag", (tester) async {
      await _pump(tester, disclosureSession(speelhal(), id: _id));
      final tag = find.widgetWithText(ValueTag, "Gevraagd: Ouder dan 18 Ja");
      expect(tester.widget<ValueTag>(tag).tone, ValueTagTone.asked);
      // Centred under the drawn card.
      expect(
        tester.getCenter(tag).dx,
        closeTo(tester.getCenter(find.byKey(DisclosureKeys.addPicture)).dx, 1),
      );
    });

    testWidgets("several allowed values", (tester) async {
      await _pump(tester, disclosureSession(waarden(), id: _id));
      expect(find.text("Gevraagd: Land NL, BE of LU"), findsOneWidget);
    });

    testWidgets("more than three allowed values", (tester) async {
      await _pump(tester, disclosureSession(waardenveel(), id: _id));
      expect(
        find.text(
          "Gevraagd: Provincie Gelderland, Overijssel, Flevoland of nog vier "
          "andere",
        ),
        findsOneWidget,
      );
      // One line, cut where the room ends.
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(ValueTag)).height, 24);
    });

    testWidgets("another value in the app: its heading and sentence, a row", (
      tester,
    ) async {
      await _pump(
        tester,
        disclosureSession(parkeren(), id: _id),
        wallet: parkerenWallet(),
      );
      expect(find.text("In je app staat iets anders"), findsOneWidget);
      expect(
        find.text("Webshop vraagt een andere waarde dan in je kaartje staat."),
        findsOneWidget,
      );
      expect(find.byKey(DisclosureKeys.addPicture), findsNothing);
      expect(_inRow(0, "In je app: Woonplaats Utrecht"), findsOneWidget);
      expect(_inRow(0, "Gevraagd: Woonplaats Rijnstad"), findsOneWidget);
      final tag = find.widgetWithText(
        ValueTag,
        "Gevraagd: Woonplaats Rijnstad",
      );
      expect(tester.widget<ValueTag>(tag).tone, ValueTagTone.asked);
      // Under the line above it: the column's 2 and 4 more.
      expect(
        tester.getTopLeft(tag) -
            tester.getBottomLeft(find.text("In je app: Woonplaats Utrecht")),
        const Offset(0, 6),
      );
      expect(find.byKey(DisclosureKeys.addStepHelp), findsOneWidget);
      expect(find.bySemanticsLabel("Haal Adres opnieuw op"), findsOneWidget);
      expect(find.textContaining("telt niet mee"), findsNothing);
    });

    testWidgets("a card of another kind was added: one line", (tester) async {
      await _pump(
        tester,
        disclosureSession(ontbreekt(), wrong: walletCard(phone, tel), id: _id),
      );
      expect(find.byKey(DisclosureKeys.addPicture), findsNothing);
      expect(
        find.text(
          "Mobiel telefoonnummer staat nu in je app, maar is niet wat "
          "Webshop vraagt.",
        ),
        findsOneWidget,
      );
    });

    testWidgets("signing: the same heading", (tester) async {
      await _pump(
        tester,
        disclosureSession(ontbreekt(), type: SessionType.signature, id: _id),
      );
      expect(find.text(_heading), findsOneWidget);
    });

    testWidgets("an unknown party: the wash and the line; the red button", (
      tester,
    ) async {
      await _pump(
        tester,
        disclosureSession(ontbreekt(), verified: false, id: _id),
      );
      expect(find.byKey(DisclosureKeys.trustWash), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(DisclosureKeys.partyLine),
          matching: find.textContaining("Niet bekend bij Yivi"),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(DisclosureKeys.next),
          matching: find.byType(PrimaryPillButton),
        ),
        findsOneWidget,
      );
    });

    testWidgets("the line opens the party's page", (tester) async {
      await _pump(tester, disclosureSession(ontbreekt(), id: _id));
      await tester.tap(find.byKey(DisclosureKeys.partyLine));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("requestor_trust_page")), findsOneWidget);
    });

    testWidgets("scrolled: the party in the bar", (tester) async {
      await _pump(
        tester,
        disclosureSession(
          plan([
            one(slot(personal, [], asks: id3)),
            one(slot(email, [], asks: mail1)),
            one(slot(address, [], asks: adr)),
          ]),
          id: _id,
        ),
        size: const Size(390, 420),
      );
      final title = find.byKey(const Key("app_bar_title"));
      expect(tester.widget<AnimatedOpacity>(title).opacity, 0);
      await tester.drag(
        find.byKey(DisclosureKeys.scrollView),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedOpacity>(title).opacity, 1);
      expect(
        find.descendant(of: title, matching: find.byType(PartyBarTitle)),
        findsOneWidget,
      );
    });

    testWidgets("the largest text: the page scrolls, the button stays", (
      tester,
    ) async {
      await _pump(tester, disclosureSession(hotel(), id: _id));
      // Once the add step is there (the flow can lay out the overview for a
      // frame before it, whose pile row does not fit this size).
      tester.platformDispatcher.textScaleFactorTestValue = 3.1;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final button = tester.getRect(find.byKey(DisclosureKeys.next));
      expect(button.bottom, lessThanOrEqualTo(844));
      expect(button.top, greaterThan(400));
    });
  });

  group("a card Yivi cannot add", () {
    testWidgets("one: drawn greyed, why and what to do; Sluit closes", (
      tester,
    ) async {
      // An e-mail address could be added, but nobody adds cards for a
      // request that cannot be finished.
      final run = await _pump(
        tester,
        disclosureSession(
          plan([one(slot(email, [], asks: mail1)), kanniet().choices[1]]),
          id: _id,
        ),
      );
      expect(
        find.text("Dit kaartje kun je hier niet toevoegen"),
        findsOneWidget,
      );
      expect(find.byKey(DisclosureKeys.lead), findsNothing);
      expect(_row(0), findsNothing);
      expect(_row(1), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(DisclosureKeys.addPicture),
          matching: find.byType(CredentialTypeCard),
        ),
        findsOneWidget,
      );
      expect(_inRow(1, "Toetsinschrijving"), findsWidgets);
      expect(_inRow(1, "Hogeschool Rijnstad"), findsWidgets);
      expect(
        find.text(
          "Kan niet in Yivi worden toegevoegd. Haal het eerst bij "
          "Hogeschool Rijnstad. Open dit verzoek daarna opnieuw.",
        ),
        findsOneWidget,
      );
      // Nothing to tap but Sluit, which is not the red button.
      expect(
        find.descendant(of: _row(1), matching: find.byType(GestureDetector)),
        findsNothing,
      );
      expect(find.text("Je deelt niets"), findsOneWidget);
      expect(_neutralButton(tester), isTrue);
      await tester.tap(find.text("Sluit"));
      expect(run.closes, hasLength(1));
    });

    testWidgets("revoked and cannot be renewed", (tester) async {
      await _pump(tester, disclosureSession(nietvernieuwen(), id: _id));
      expect(
        find.text("Dit kaartje kun je hier niet vernieuwen"),
        findsOneWidget,
      );
      expect(
        find.text(
          "Ingetrokken. Yivi kan dit kaartje niet vernieuwen. Vraag "
          "Hogeschool Rijnstad om een nieuw kaartje. Open dit verzoek "
          "daarna opnieuw.",
        ),
        findsOneWidget,
      );
    });

    testWidgets("two: rows without chevrons, then open it again", (
      tester,
    ) async {
      await _pump(
        tester,
        disclosureSession(
          plan([
            kanniet().choices[1],
            one(slot(study, [], cant: true, asks: [("Opleiding", "Master")])),
          ]),
          id: _id,
        ),
      );
      expect(
        find.text("Deze kaartjes kun je hier niet toevoegen"),
        findsOneWidget,
      );
      expect(find.byKey(DisclosureKeys.addPicture), findsNothing);
      expect(_inRow(0, "Haal het eerst bij Hogeschool Rijnstad."), findsOne);
      expect(_inRow(1, "Haal het eerst bij Universiteit Rijnstad."), findsOne);
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(DisclosureKeys.addReopen)).data,
        "Open dit verzoek daarna opnieuw.",
      );
      expect(_neutralButton(tester), isTrue);
    });

    testWidgets("signing", (tester) async {
      await _pump(
        tester,
        disclosureSession(kanniet(), type: SessionType.signature, id: _id),
      );
      expect(
        find.text("Dit kaartje kun je hier niet toevoegen"),
        findsOneWidget,
      );
      expect(find.text("Je ondertekent niets"), findsOneWidget);
    });
  });

  group("after adding", () {
    testWidgets("the row stays, done; the step waits for the button", (
      tester,
    ) async {
      final run = await _pump(tester, disclosureSession(ontbreekt(), id: _id));
      run.emit(
        disclosureSession(
          plan([
            one(slot(personal, [card(personal, id3.sublist(0, 2))])),
            one(slot(email, [card(email, mail1, hash: "e-new")])),
          ]),
          id: _id,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("add_step_done_1")), findsOneWidget);
      expect(find.text("Staat nu in je app"), findsOneWidget);
      expect(find.text("Alles is toegevoegd"), findsOneWidget);
      expect(
        find.text("Bekijk nu wat je deelt met Webshop. Je deelt nog niets."),
        findsOneWidget,
      );
      expect(find.byKey(DisclosureKeys.addPicture), findsNothing);
      // No progress line any more, also not when all is added.
      expect(find.text("Alles staat in je app"), findsNothing);
      expect(find.byKey(DisclosureKeys.addStepLine), findsNothing);
      expect(find.byKey(DisclosureKeys.addStep), findsOneWidget);

      await tester.tap(find.text("Bekijk wat je deelt"));
      await tester.pumpAndSettle();
      expect(find.byKey(DisclosureKeys.addStep), findsNothing);
      expect(find.byKey(DisclosureKeys.overview), findsOneWidget);
      expect(find.text("sanne@example.nl"), findsOneWidget);
    });

    testWidgets("the card lands on the row's card itself, at its size", (
      tester,
    ) async {
      final run = await _pump(tester, disclosureSession(ontbreekt(), id: _id));
      run.emit(
        disclosureSession(
          plan([
            one(slot(personal, [card(personal, id3.sublist(0, 2))])),
            one(slot(email, [card(email, mail1, hash: "e-new")])),
          ]),
          id: _id,
        ),
      );
      await tester.pumpAndSettle();
      final spots = find.descendant(
        of: find.byKey(const Key("add_step_done_1")),
        matching: find.byType(FlightSpot),
      );
      expect(spots, findsWidgets);
      final art = tester.getSize(
        find.descendant(
          of: find.byKey(const Key("add_step_done_1")),
          matching: find.byType(CredentialCardArt),
        ),
      );
      for (final e in spots.evaluate()) {
        expect((e.renderObject! as RenderBox).size, art);
      }
    });

    testWidgets("the largest text, a long name: the heading in whole words", (
      tester,
    ) async {
      await _pump(
        tester,
        SessionState(
          id: _id,
          protocol: "irma",
          type: SessionType.disclosure,
          status: SessionStatus.requestPermission,
          requestor: TrustedParty(
            id: "cis",
            name: "Stichting Centraal Informatie Systeem",
            url: null,
            parent: null,
            verified: true,
          ),
          disclosurePlan: ontbreekt(),
        ),
      );
      tester.platformDispatcher.textScaleFactorTestValue = 3.1;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final heading = tester.widget<Text>(find.byKey(DisclosureKeys.title));
      expect(heading.textScaler!.scale(26), lessThanOrEqualTo(52));
      final width = tester.getSize(find.byKey(DisclosureKeys.title)).width;
      for (final word in heading.data!.split(" ")) {
        final painter = TextPainter(
          text: TextSpan(text: word, style: heading.style),
          textDirection: TextDirection.ltr,
          textScaler: heading.textScaler!,
        )..layout();
        expect(painter.width, lessThanOrEqualTo(width), reason: word);
        painter.dispose();
      }
    });

    testWidgets("the header: 16 under the close button's row", (tester) async {
      await _pump(tester, disclosureSession(ontbreekt(), id: _id));
      final close = tester.getRect(find.byKey(const Key("session_close")));
      final header = tester.getRect(find.byType(PartyHero));
      expect(header.top - close.bottom, closeTo(16, 0.5));
    });

    testWidgets("nothing missing: straight to the overview", (tester) async {
      await _pump(tester, disclosureSession(eenvoudig(), id: _id));
      expect(find.byKey(DisclosureKeys.addStep), findsNothing);
      expect(find.byKey(DisclosureKeys.overview), findsOneWidget);
    });
  });

  group("Kies wat je toevoegt", () {
    testWidgets("one row per way, nearest first", (tester) async {
      await _pump(tester, disclosureSession(afmaken(), id: _id));
      await tester.tap(find.text("Kies wat je toevoegt"));
      await tester.pumpAndSettle();
      expect(find.byKey(DisclosureKeys.addPicker), findsOneWidget);
      final rows = [
        for (final o in [0, 1])
          tester.getTopLeft(find.byKey(DisclosureKeys.addPickerRow(o))).dy,
      ];
      expect(rows[0], lessThan(rows[1]));
      expect(
        find.descendant(
          of: find.byKey(DisclosureKeys.addPickerRow(0)),
          matching: find.text("Samen met E-mailadres uit je app"),
        ),
        findsOneWidget,
      );
      // As the add data sheet's list: list rows, the cards in full colour.
      for (final o in [0, 1]) {
        final row = find.byKey(DisclosureKeys.addPickerRow(o));
        expect(
          find.descendant(of: row, matching: find.byType(ListRow)),
          findsOneWidget,
        );
        final thumbs = find.descendant(
          of: row,
          matching: find.byType(CredentialTypeThumbnail),
        );
        expect(thumbs, findsWidgets);
        for (final e in thumbs.evaluate()) {
          expect((e.widget as CredentialTypeThumbnail).greyedOut, isFalse);
          e.visitAncestorElements((a) {
            final w = a.widget;
            if (w is Opacity) expect(w.opacity, 1);
            return w.key != DisclosureKeys.addPicker;
          });
        }
      }
    });

    testWidgets("a way leads on to adding it, in the same sheet", (
      tester,
    ) async {
      await _pump(tester, disclosureSession(hotel(), id: _id));
      await tester.tap(_row(0));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(DisclosureKeys.addPickerRow(1)));
      await tester.pumpAndSettle();
      // The step that gets the card, without its details; back leads to
      // the ways again.
      expect(find.byKey(DisclosureKeys.addPicker), findsNothing);
      expect(find.byKey(const Key("sheet_go_button")), findsNothing);
      expect(find.byKey(const Key("add_data_details_hero")), findsNothing);
      expect(find.byType(IssueWebsiteStep), findsOneWidget);
      await tester.tap(
        find
            .descendant(
              of: find.byKey(const Key("sheet_surface")),
              matching: find.byKey(const Key("app_bar_leading")),
            )
            .hitTestable()
            .last,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(DisclosureKeys.addPicker), findsOneWidget);
    });

    testWidgets("held sideways the app and the browser fit their column", (
      tester,
    ) async {
      await _pump(
        tester,
        disclosureSession(hotel(), id: _id),
        size: iphone16ProSideways,
      );
      // The camera island at one side, and the same room kept at the other.
      tester.view.padding = const FakeViewPadding(left: 62, right: 62);
      await tester.pumpAndSettle();
      await tester.tap(_row(0));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(DisclosureKeys.addPickerRow(1)));
      await tester.pumpAndSettle();
      expect(find.byType(IssueWebsiteStep), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets("one way: the sheet opens on the card", (tester) async {
      await _pump(tester, disclosureSession(ontbreekt(), id: _id));
      await tester.tap(find.bySemanticsLabel("Voeg E-mailadres toe"));
      await tester.pumpAndSettle();
      expect(find.byKey(DisclosureKeys.addPicker), findsNothing);
      expect(find.byType(AddSheet), findsOneWidget);
    });
  });

  testWidgets("held sideways: who asks and the button in the panel, the rows "
      "beside", (tester) async {
    await _pump(
      tester,
      disclosureSession(gemeente(), id: _id),
      size: iphone16ProSideways,
    );
    final panel = find.byKey(DisclosureKeys.panel);
    expect(panel, findsOneWidget);
    // In the held left column: the flow's button, which stays there
    // while pages change.
    final p = tester.getRect(panel);
    final b = tester.getRect(find.byKey(DisclosureKeys.next));
    expect(b.left, greaterThanOrEqualTo(p.left - 1));
    expect(b.right, lessThanOrEqualTo(p.right + 1));
    final hero = find.descendant(of: panel, matching: find.byType(PartyHero));
    expect(hero, findsOneWidget);
    // At the foot of the column: above its bottom inset (16 here).
    expect(b.bottom, closeTo(p.bottom - 16, 1));
    expect(
      find.descendant(of: panel, matching: find.text(_heading)),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(_row(0)).dx,
      greaterThan(tester.getTopRight(panel).dx),
    );
  });

  for (final (name, size) in [
    ("on a tablet upright", ipadAir),
    ("on a tablet sideways", ipadAirSideways),
    ("on a large tablet", ipadPro12),
  ]) {
    testWidgets("$name: who asks, the rows and the button in one card in "
        "the middle", (tester) async {
      await _pump(tester, disclosureSession(gemeente(), id: _id), size: size);
      expect(find.byKey(DisclosureKeys.panel), findsNothing);
      expect(find.byType(PartyHero), findsOneWidget);
      expect(find.text(_heading), findsOneWidget);

      // One card 560 wide in the middle of the window, the flow's button at
      // its foot; no flow bar at the bottom of the window.
      final card = expectSessionCard(
        tester,
        size,
        button: find.byKey(DisclosureKeys.next),
      );
      final content = sessionCardContent(card);
      // Who asks at the top of the card, the rows under it.
      final hero = tester.getRect(find.byType(PartyHero));
      expect(hero.top, greaterThan(card.top));
      final row = tester.getRect(_row(0));
      expect(row.top, greaterThan(hero.bottom));
      expect(row.left, closeTo(content.left, 0.5));
      expect(row.width, closeTo(content.width, 0.5));
      expect(
        row.bottom,
        lessThan(tester.getRect(find.byKey(DisclosureKeys.next)).top),
      );

      // Close in the window's top right corner, outside the card.
      final close = tester.getRect(find.byKey(const Key("session_close")));
      expect(close.right, closeTo(size.width - 16, 1));
      expect(close.top, lessThan(16));
      expect(close.left, greaterThan(card.right));

      // Short: the card as high as its content, in the middle of the
      // height under the bar.
      final top = tester.getRect(
        find.ancestor(
          of: find.byKey(const Key("session_close")),
          matching: find.byType(YiviAppBar),
        ),
      );
      expect(card.height, lessThan(size.height - top.bottom - 32));
      expect(
        card.top - (top.bottom + 8),
        closeTo(size.height - 24 - card.bottom, 1),
      );
    });
  }
}

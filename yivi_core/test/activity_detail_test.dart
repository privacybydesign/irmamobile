import "package:flutter_test/flutter_test.dart";
import "package:intl/intl.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/log_entry.dart";
import "package:yivi_core/src/models/protocol.dart";
import "package:yivi_core/src/screens/activity/activity_detail_screen.dart";
import "package:yivi_core/src/screens/activity/activity_entry.dart";
import "package:yivi_core/src/screens/activity/widgets/activity_detail_parts.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_value_list.dart";
import "package:yivi_core/src/screens/session/disclosure/signed_message.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";

import "helpers/credential_factory.dart";
import "support/onboarding_v2_harness.dart";

TrustedParty _party(String name, {bool verified = true, String? url}) =>
    TrustedParty(
      id: name,
      name: name,
      url: url,
      parent: null,
      verified: verified,
    );

LogCredential _credential(String name, List<Attribute> attributes) =>
    LogCredential(
      credentialId: "pbdf.sidn-pbdf.$name",
      formats: const [CredentialFormat.idemix],
      name: name,
      issuer: _party("Yivi"),
      attributes: attributes,
      revoked: false,
      revocationSupported: false,
    );

LogInfo _log(
  LogType type, {
  String message = "",
  String verifier = "Webshop Noord",
  bool verified = true,
  String? url,
  bool sharedToReceive = false,
  List<LogCredential>? cards,
  DateTime? time,
}) {
  final credentials =
      cards ??
      [
        _credential("Email address", [
          stringAttr("email", "s.devries@werk.example"),
        ]),
      ];
  final party = _party(verifier, verified: verified, url: url);
  return LogInfo(
    type: type,
    time: time ?? DateTime.utc(2026, 10, 11, 14, 32),
    issuanceLog: type == LogType.issuance
        ? IssuanceLog(
            protocol: Protocol.irma,
            credentials: credentials,
            disclosedCredentials: sharedToReceive
                ? [
                    _credential("Mobile number", [
                      stringAttr("mobilenumber", "+31612345678"),
                    ]),
                  ]
                : const [],
            issuer: _party("Yivi", url: url),
          )
        : null,
    disclosureLog: type == LogType.disclosure
        ? DisclosureLog(
            protocol: Protocol.irma,
            credentials: credentials,
            verifier: party,
          )
        : null,
    signedMessageLog: type == LogType.signature
        ? SignedMessageLog(
            protocol: Protocol.irma,
            credentials: credentials,
            verifier: party,
            message: message,
          )
        : null,
    removalLog: type == LogType.removal
        ? RemovalLog(credentials: credentials)
        : null,
  );
}

String _plain(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).textSpan!.toPlainText();

/// The hero's line under the name: what happened, how many cards, when.
String heroLine(WidgetTester tester) => _plain(tester, "activity_hero_date");

/// The hero's line under that: who vouches for the party.
String trustLine(WidgetTester tester) => _plain(tester, "activity_hero_trust");

final _hero = find.byKey(const Key("activity_hero"));
final _partyPage = find.byKey(const Key("requestor_trust_page"));
final _cardsPage = find.byKey(const Key("activity_cards_page"));

void main() {
  late IrmaRepository repo;

  setUp(() async {
    repo = IrmaRepository(
      client: RecordingBridge(),
      preferences: await freshPreferences(),
    );
  });
  tearDown(() => repo.close());

  Future<void> pump(WidgetTester tester, LogInfo log) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1200);
    addTearDown(tester.view.reset);
    await pumpHome(
      tester,
      repo: repo,
      // The credential tiles look up the wallet for the card colours.
      home: ActivityDetailsScreen(
        args: ActivityDetailsScreenArgs(logEntry: log),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openParty(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key("activity_hero_party")));
    await tester.pumpAndSettle();
    expect(_partyPage, findsOneWidget);
  }

  group("the header", () {
    testWidgets("what happened, how many cards and when; who vouches; no "
        "web address", (tester) async {
      await pump(tester, _log(LogType.disclosure, url: "https://shop.example"));
      expect(_hero, findsOneWidget);
      final time = DateTime.utc(2026, 10, 11, 14, 32).toLocal();
      expect(
        heroLine(tester),
        "Shared · 1 card · ${DateFormat.yMMMd("en").format(time)}, "
        "${DateFormat.jm("en").format(time)}",
      );
      expect(trustLine(tester), "￼Known to Yivi");
      expect(find.textContaining("ago"), findsNothing);
      // The web address is on the party's page only.
      expect(find.textContaining("shop.example"), findsNothing);
    });

    testWidgets("a party Yivi does not know: the cross and 'Not known'", (
      tester,
    ) async {
      await pump(
        tester,
        _log(LogType.disclosure, verified: false, url: "https://shop.example"),
      );
      expect(trustLine(tester), "￼Not known by Yivi");
      expect(find.textContaining("shop.example"), findsNothing);
      Finder inHero(IconData icon) =>
          find.descendant(of: _hero, matching: find.byIcon(icon));
      expect(inHero(Icons.close_rounded), findsOneWidget);
      expect(inHero(Icons.check_rounded), findsNothing);
    });

    testWidgets("one button, named for the party and who vouches, with a "
        "chevron after the name; it opens the party's page", (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, _log(LogType.disclosure));
      expect(
        find.descendant(
          of: _hero,
          matching: find.byKey(const Key("activity_hero_chevron")),
        ),
        findsOneWidget,
      );
      expect(
        find.semantics.byPredicate(
          (n) =>
              n.label == "Webshop Noord, Known to Yivi" &&
              n.getSemanticsData().flagsCollection.isButton,
        ),
        findsOneWidget,
      );
      // Anywhere on it: here the date line.
      await tester.tap(find.byKey(const Key("activity_hero_date")));
      await tester.pumpAndSettle();
      expect(_partyPage, findsOneWidget);
      expect(
        find.descendant(
          of: _partyPage,
          matching: find.byKey(const Key("trust_sheet_head")),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets("a deletion has no party: no button, no chevron", (
      tester,
    ) async {
      await pump(tester, _log(LogType.removal));
      expect(find.byKey(const Key("activity_hero_party")), findsNothing);
      expect(find.byKey(const Key("activity_hero_chevron")), findsNothing);
    });

    testWidgets("the party's logo, large, with what happened on its corner; "
        "no card art in the header", (tester) async {
      await pump(
        tester,
        _log(
          LogType.disclosure,
          cards: [
            for (final n in ["One", "Two", "Three"])
              _credential(n, [stringAttr("v", n)]),
          ],
        ),
      );
      final logo = find.byKey(const Key("activity_hero_logo"));
      expect(tester.getSize(logo), const Size.square(88));
      expect(
        find.descendant(
          of: logo,
          matching: find.byIcon(ActivityKind.shared.icon),
        ),
        findsOneWidget,
      );
      expect(heroLine(tester), startsWith("Shared · 3 cards · "));
      expect(
        find.descendant(of: _hero, matching: find.byType(CredentialCardArt)),
        findsNothing,
      );
    });

    testWidgets("today and yesterday by name", (tester) async {
      final now = DateTime.now();
      await pump(tester, _log(LogType.disclosure, time: now.toUtc()));
      expect(
        heroLine(tester),
        "Shared · 1 card · Today ${DateFormat.jm("en").format(now)}",
      );
      final yesterday = now.subtract(const Duration(days: 1));
      await pump(tester, _log(LogType.disclosure, time: yesterday.toUtc()));
      expect(
        heroLine(tester),
        "Shared · 1 card · Yesterday ${DateFormat.jm("en").format(yesterday)}",
      );
    });

    testWidgets("the bar shows only the party's name once the name has "
        "scrolled under it", (tester) async {
      await pump(
        tester,
        _log(LogType.signature, message: List.filled(600, "word").join(" ")),
      );
      double title() => tester
          .widget<AnimatedOpacity>(find.byKey(const Key("irma_app_bar_title")))
          .opacity;
      expect(title(), 0);
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(title(), 1);
      final bar = find.byKey(const Key("party_bar_title"));
      expect(
        find.descendant(of: bar, matching: find.text("Webshop Noord")),
        findsOneWidget,
      );
      expect(
        find.descendant(of: bar, matching: find.text("Known to Yivi")),
        findsNothing,
      );
      expect(find.byKey(const Key("party_bar_trust")), findsNothing);
      await tester.drag(find.byType(ListView), const Offset(0, 500));
      await tester.pumpAndSettle();
      expect(title(), 0);
    });
  });

  group("shared and signed: the values, flat", () {
    testWidgets("one white card with every value, the cards they came from "
        "under it; no tiles, no note", (tester) async {
      await pump(
        tester,
        _log(
          LogType.disclosure,
          cards: [
            _credential("Email address", [
              stringAttr("email", "s.devries@werk.example"),
            ]),
            _credential("Mobile number", [
              stringAttr("mobilenumber", "+31612345678"),
            ]),
          ],
        ),
      );
      expect(find.text("What Webshop Noord got"), findsOneWidget);
      final values = find.byKey(const Key("activity_values"));
      for (final v in ["s.devries@werk.example", "+31612345678"]) {
        expect(
          find.descendant(of: values, matching: find.text(v)),
          findsOneWidget,
        );
      }
      expect(find.byType(ActivityCredentialTile), findsNothing);
      // The share screen's row: the fan, the words, "View".
      final pile = find.byKey(const Key("activity_pile"));
      expect(
        find.descendant(of: pile, matching: find.byType(CredentialCardArt)),
        findsNWidgets(2),
      );
      expect(
        find.descendant(
          of: pile,
          matching: find.text("From two cards in your app"),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: pile, matching: find.text("View")),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(pile).dy,
        greaterThan(tester.getRect(values).bottom - 1),
      );
      // The note that what is not listed stayed on the phone is gone.
      expect(find.textContaining("stayed on your phone"), findsNothing);
    });

    testWidgets("a line where another card's values start, none between "
        "the values of one card", (tester) async {
      await pump(
        tester,
        _log(
          LogType.disclosure,
          cards: [
            _credential("Email address", [
              stringAttr("email", "s.devries@werk.example"),
            ]),
            _credential("Personal data", [
              stringAttr("firstnames", "Sanne"),
              stringAttr("familyname", "de Vries"),
            ]),
          ],
        ),
      );
      final values = find.byKey(const Key("activity_values"));
      final line = find.descendant(
        of: values,
        matching: find.byKey(CardValuesLine.lineKey),
      );
      expect(line, findsOneWidget);
      final y = tester.getRect(line);
      expect(y.height, 1);
      // Edge to edge of the white card.
      expect(y.width, tester.getSize(values).width);
      // Between the two cards' values: under the email, above the names.
      expect(
        tester.getBottomLeft(find.text("s.devries@werk.example")).dy,
        lessThan(y.top),
      );
      expect(tester.getTopLeft(find.text("Sanne")).dy, greaterThan(y.bottom));
      // 8 above and below it, past the rows' own 8.
      final email = tester.getBottomLeft(find.text("s.devries@werk.example"));
      expect(y.top - email.dy, 16);
    });

    testWidgets("'View' opens the cards, each with its values; they open "
        "nothing", (tester) async {
      await pump(
        tester,
        _log(
          LogType.disclosure,
          cards: [
            for (final n in ["One", "Two", "Three"])
              _credential(n, [stringAttr("v", "value $n")]),
          ],
        ),
      );
      expect(find.text("From three cards in your app"), findsOneWidget);
      await tester.tap(find.byKey(const Key("activity_view_cards")));
      await tester.pumpAndSettle();
      expect(_cardsPage, findsOneWidget);
      expect(find.text("Cards"), findsOneWidget);
      expect(
        find.text("This is where the data Webshop Noord got came from."),
        findsOneWidget,
      );
      final tiles = find.descendant(
        of: _cardsPage,
        matching: find.byType(ActivityCredentialTile),
      );
      expect(tiles, findsNWidgets(3));
      expect(
        find.descendant(of: _cardsPage, matching: find.text("value Two")),
        findsOneWidget,
      );
      // No way into a card's details from here, and nothing says there is.
      for (final type in [InkWell, GestureDetector]) {
        expect(
          find.descendant(of: tiles, matching: find.byType(type)),
          findsNothing,
        );
      }
      expect(
        find.descendant(of: tiles, matching: find.byIcon(Icons.chevron_right)),
        findsNothing,
      );
      await tester.tap(find.text("value One"));
      await tester.pumpAndSettle();
      expect(_cardsPage, findsOneWidget);
    });

    testWidgets("'View' and back: the cards fly between the pile and their "
        "tiles, as on the share screen", (tester) async {
      await pump(
        tester,
        _log(
          LogType.disclosure,
          cards: [
            for (final n in ["One", "Two"])
              _credential(n, [stringAttr("v", "value $n")]),
          ],
        ),
      );
      final flying = find.byWidgetPredicate(
        (w) => switch (w.key) {
          final ValueKey<String> k => k.value.startsWith("spot_flight_"),
          _ => false,
        },
      );
      expect(flying, findsNothing);
      await tester.tap(find.byKey(const Key("activity_view_cards")));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(flying, findsNWidgets(2));
      await tester.pumpAndSettle();
      expect(flying, findsNothing);
      expect(_cardsPage, findsOneWidget);

      await tester.tap(find.byKey(const Key("irma_app_bar_leading")).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(flying, findsNWidgets(2));
      await tester.pumpAndSettle();
      expect(flying, findsNothing);
      expect(_cardsPage, findsNothing);
    });

    testWidgets("the badge is part of the logo's hero: it flies with it", (
      tester,
    ) async {
      await pump(tester, _log(LogType.disclosure));
      final hero = find.descendant(
        of: find.byKey(const Key("activity_hero_logo")),
        matching: find.byType(Hero),
      );
      expect(hero, findsOneWidget);
      expect(
        find.descendant(
          of: hero,
          matching: find.byIcon(ActivityKind.shared.icon),
        ),
        findsOneWidget,
      );
    });

    testWidgets("one card: 'Card' and 'From 1 card'", (tester) async {
      await pump(tester, _log(LogType.disclosure));
      expect(find.text("From 1 card in your app"), findsOneWidget);
      await tester.tap(find.byKey(const Key("activity_pile")));
      await tester.pumpAndSettle();
      expect(find.text("Card"), findsOneWidget);
    });

    testWidgets("signed: the message, then what you signed with", (
      tester,
    ) async {
      await pump(
        tester,
        _log(LogType.signature, message: "I apply for a parking permit."),
      );
      expect(heroLine(tester), startsWith("Signed · 1 card · "));
      expect(find.text("The message"), findsOneWidget);
      expect(find.byType(SignedMessage), findsOneWidget);
      expect(find.text("What you signed with"), findsOneWidget);
      final message = tester.getRect(find.byType(SignedMessage));
      final values = tester.getRect(find.byKey(const Key("activity_values")));
      expect(message.bottom, lessThan(values.top));
      await tester.tap(find.byKey(const Key("activity_view_cards")));
      await tester.pumpAndSettle();
      expect(
        find.text("This is where the data you signed with came from."),
        findsOneWidget,
      );
    });
  });

  group("received and deleted: the cards as tiles", () {
    testWidgets("received: the card as a tile, not a way into it", (
      tester,
    ) async {
      await pump(tester, _log(LogType.issuance));
      expect(heroLine(tester), startsWith("Received · 1 card · "));
      expect(find.byType(ActivityCredentialTile), findsOneWidget);
      expect(find.byKey(const Key("activity_values")), findsNothing);
      expect(find.byKey(const Key("activity_pile")), findsNothing);
      expect(find.text("New"), findsNothing);
      expect(
        find.descendant(
          of: find.byType(ActivityCredentialTile),
          matching: find.byType(InkWell),
        ),
        findsNothing,
      );
    });

    testWidgets("two kinds of card: a heading for each", (tester) async {
      await pump(tester, _log(LogType.issuance, sharedToReceive: true));
      expect(find.text("You received"), findsOneWidget);
      expect(find.text("You shared to receive it"), findsOneWidget);
      expect(find.byType(ActivityCredentialTile), findsNWidgets(2));
    });

    testWidgets("deleted: the tile and that it cannot be undone", (
      tester,
    ) async {
      await pump(tester, _log(LogType.removal));
      expect(heroLine(tester), startsWith("Deleted · 1 card · "));
      expect(find.text("Deleted"), findsOneWidget);
      expect(find.text("This cannot be undone."), findsOneWidget);
    });
  });

  group("the party's page from the activity", () {
    testWidgets("the request is over: no 'You still decide'; the portal "
        "and the technical details as rows", (tester) async {
      await pump(tester, _log(LogType.disclosure, url: "https://shop.example"));
      await openParty(tester);
      expect(find.text("You still decide"), findsNothing);
      expect(find.byKey(const Key("trust_sheet_portal")), findsOneWidget);
      // The web address is here.
      expect(
        tester
            .widget<Text>(find.byKey(const Key("trust_sheet_trust")))
            .textSpan!
            .toPlainText(),
        "Known to Yivi · shop.example",
      );
      expect(
        find.byKey(const Key("trust_sheet_technical_details")),
        findsOneWidget,
      );
    });

    testWidgets("nobody vouches: contact and register, but no 'Don't "
        "share'", (tester) async {
      await pump(tester, _log(LogType.disclosure, verified: false));
      await openParty(tester);
      expect(find.byKey(const Key("trust_sheet_dont_share")), findsNothing);
      expect(find.byKey(const Key("trust_sheet_contact")), findsOneWidget);
      expect(find.byKey(const Key("trust_sheet_register")), findsOneWidget);
    });

    testWidgets("the technical details: what the log keeps, in the past "
        "tense", (tester) async {
      await pump(tester, _log(LogType.disclosure));
      await openParty(tester);
      final row = find.byKey(const Key("trust_sheet_technical_details"));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("technical_details_page")), findsOneWidget);
      expect(
        find.text(
          "For the curious. This is what your activity keeps about it.",
        ),
        findsOneWidget,
      );
      for (final title in ["Who asked", "How you shared", "What they got"]) {
        expect(find.text(title), findsOneWidget);
      }
      expect(find.text("IRMA"), findsOneWidget);
      expect(find.text("Idemix · from Yivi"), findsOneWidget);
      // No session or response: the log does not keep them.
      expect(find.text("Session"), findsNothing);
      expect(find.text("Response"), findsNothing);
      expect(find.byKey(const Key("technical_details_copy")), findsOneWidget);
    });

    testWidgets("received: about the issuer, 'Who gave it'", (tester) async {
      await pump(tester, _log(LogType.issuance, verified: false));
      await openParty(tester);
      final row = find.byKey(const Key("trust_sheet_technical_details"));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      for (final title in ["Who gave it", "How you got it", "What you got"]) {
        expect(find.text(title), findsOneWidget);
      }
    });
  });
}

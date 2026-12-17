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
import "package:yivi_core/src/theme/yivi_palette.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";
import "package:yivi_core/src/widgets/credential_card/card_fan.dart";
import "package:yivi_core/src/widgets/surfaces/corner_badge.dart";
import "package:yivi_core/src/widgets/surfaces/row_highlight.dart";

import "helpers/credential_factory.dart";
import "support/onboarding_v2_harness.dart";

LogCredential _credential(String name, List<Attribute> attributes) =>
    LogCredential(
      credentialId: "pbdf.sidn-pbdf.$name",
      formats: const [CredentialFormat.idemix],
      name: name,
      issuer: testParty("Yivi"),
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
  final party = testParty(verifier, verified: verified, url: url);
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
            issuer: testParty("Yivi", url: url),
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

/// The hero's grey sentence above the name: what happened.
String heroSentence(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key("activity_hero_sentence"))).data!;

/// The words in one of the hero's pills: the day, the time.
String _pill(WidgetTester tester, String key) => tester
    .widget<Text>(
      find.descendant(of: find.byKey(Key(key)), matching: find.byType(Text)),
    )
    .data!;
String heroDate(WidgetTester tester) => _pill(tester, "activity_hero_date");
String heroTime(WidgetTester tester) => _pill(tester, "activity_hero_time");

/// The hero's line under the name: who vouches for the party (without its
/// shield and chevron).
String trustLine(WidgetTester tester) {
  final text = tester.widget<Text>(
    find.descendant(
      of: find.byKey(const Key("activity_hero_trust")),
      matching: find.byType(Text),
      matchRoot: true,
    ),
  );
  return (text.data ?? text.textSpan!.toPlainText()).replaceAll("\uFFFC", "");
}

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
    testWidgets("what happened, with whom, who vouches, the day and the "
        "time; no web address", (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, _log(LogType.disclosure, url: "https://shop.example"));
      expect(_hero, findsOneWidget);
      final time = DateTime.utc(2026, 10, 11, 14, 32).toLocal();
      expect(heroSentence(tester), "You shared data with");
      expect(heroDate(tester), DateFormat.yMMMMEEEEd("en").format(time));
      expect(heroTime(tester), DateFormat.jm("en").format(time));
      expect(trustLine(tester), "Known party");
      // One heading: what happened and with whom.
      expect(
        find.semantics.byPredicate(
          (n) =>
              n.label == "You shared data with Webshop Noord" &&
              n.getSemanticsData().flagsCollection.isHeader,
        ),
        findsOneWidget,
      );
      expect(find.textContaining("ago"), findsNothing);
      // The web address is on the party's page only.
      expect(find.textContaining("shop.example"), findsNothing);
      handle.dispose();
    });

    testWidgets("a party Yivi does not know: 'Not known', in red", (
      tester,
    ) async {
      await pump(
        tester,
        _log(LogType.disclosure, verified: false, url: "https://shop.example"),
      );
      expect(trustLine(tester), "Not known by Yivi");
      expect(find.textContaining("shop.example"), findsNothing);
      final line = find.descendant(
        of: find.byKey(const Key("activity_hero_trust")),
        matching: find.byType(Text),
      );
      expect(
        tester.widget<Text>(line).style?.color,
        YiviPalette.of(tester.element(line)).errorText,
      );
    });

    testWidgets("the line is a button named for who vouches; it and the "
        "logo open the party's page", (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, _log(LogType.disclosure));
      expect(find.byKey(const Key("activity_hero_chevron")), findsNothing);
      expect(
        tester.getSemantics(find.byKey(const Key("activity_hero_trust"))),
        isSemantics(isButton: true, label: "Known party"),
      );
      await tester.tap(find.byKey(const Key("activity_hero_trust")));
      await tester.pumpAndSettle();
      expect(_partyPage, findsOneWidget);
      expect(
        find.descendant(
          of: _partyPage,
          matching: find.byKey(const Key("trust_sheet_head")),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key("trust_page_back")));
      await tester.pumpAndSettle();
      // The pills are not part of it.
      await tester.tap(find.byKey(const Key("activity_hero_date")));
      await tester.pumpAndSettle();
      expect(_partyPage, findsNothing);
      await openParty(tester);
      handle.dispose();
    });

    testWidgets("the bar's title is the same for every kind: one line, "
        "what happened with its badge", (tester) async {
      for (final (type, action) in [
        (LogType.disclosure, "Data shared"),
        (LogType.issuance, "Data received"),
        (LogType.signature, "Message signed"),
        (LogType.removal, "Data deleted"),
      ]) {
        await pump(tester, _log(type, message: "I agree"));
        final title = find.byKey(
          const Key("activity_bar_title"),
          skipOffstage: false,
        );
        expect(title, findsOneWidget, reason: "$type");
        expect(
          find.descendant(
            of: title,
            matching: find.text(action, skipOffstage: false),
          ),
          findsOneWidget,
          reason: "$type",
        );
        expect(
          find.descendant(
            of: title,
            matching: find.byType(CornerBadge, skipOffstage: false),
          ),
          findsOneWidget,
          reason: "$type",
        );
      }
    });

    testWidgets("a deletion has no party: no button", (tester) async {
      await pump(tester, _log(LogType.removal));
      expect(find.byKey(const Key("activity_hero_party")), findsNothing);
      expect(heroSentence(tester), "You deleted");
    });

    testWidgets("a deletion shows the cards, not who issued them: the "
        "card in grey with the bin as the picture, its name as the title, "
        "no logo and no line about a party; help is offered", (tester) async {
      await pump(tester, _log(LogType.removal));
      final fan = find.byKey(const Key("activity_hero_deleted"));
      expect(fan, findsOneWidget);
      expect(tester.widget<CardFan>(fan).greyedOut, isTrue);
      expect(tester.widget<CardFan>(fan).cards, hasLength(1));
      expect(find.byType(ActivityPartyLogo), findsNothing);
      expect(find.byKey(const Key("activity_hero_logo")), findsNothing);
      expect(find.byKey(const Key("activity_hero_trust")), findsNothing);
      final name = _log(LogType.removal).removalLog!.credentials.single.name;
      expect(
        find.descendant(
          of: find.byKey(const Key("activity_hero")),
          matching: find.text(name),
        ),
        findsWidgets,
      );
      expect(find.byKey(const Key("activity_hero_date")), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key("activity_need_help_button")),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.byKey(const Key("activity_need_help_button")),
        findsOneWidget,
      );
    });

    testWidgets("shared: the cards fanned out, the party's logo on their "
        "corner", (tester) async {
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
      expect(find.byKey(const Key("activity_hero_logo")), findsNothing);
      final fan = find.byKey(const Key("activity_hero_fan"));
      expect(
        find.descendant(of: fan, matching: find.byType(CredentialCardArt)),
        findsNWidgets(3),
      );
      expect(
        find.descendant(of: fan, matching: find.byType(ActivityPartyLogo)),
        findsOneWidget,
      );
    });

    testWidgets("no cards: the party's logo, large, with what happened on "
        "its corner", (tester) async {
      await pump(tester, _log(LogType.disclosure, cards: []));
      final logo = find.byKey(const Key("activity_hero_logo"));
      expect(tester.getSize(logo), const Size.square(96));
      expect(
        find.descendant(
          of: logo,
          matching: find.byIcon(ActivityKind.shared.icon),
        ),
        findsOneWidget,
      );
    });

    testWidgets("received: the cards fanned out, the issuer's logo on "
        "their corner, how many in the sentence", (tester) async {
      await pump(
        tester,
        _log(
          LogType.issuance,
          cards: [
            for (final n in ["One", "Two", "Three"])
              _credential(n, [stringAttr("v", n)]),
          ],
        ),
      );
      expect(heroSentence(tester), "You got 3 cards from");
      final fan = find.byType(CardFan);
      expect(find.descendant(of: _hero, matching: fan), findsOneWidget);
      expect(tester.widget<CardFan>(fan).cards, hasLength(3));
      expect(
        find.descendant(of: fan, matching: find.byType(ActivityPartyLogo)),
        findsOneWidget,
      );
      expect(find.byKey(const Key("activity_hero_logo")), findsNothing);
      // No arrow: the cards say it.
      expect(
        find.descendant(
          of: _hero,
          matching: find.byIcon(ActivityKind.received.icon),
        ),
        findsNothing,
      );
      await openParty(tester);
    });

    testWidgets("the day in full, also today", (tester) async {
      final now = DateTime.now();
      await pump(tester, _log(LogType.disclosure, time: now.toUtc()));
      expect(heroDate(tester), DateFormat.yMMMMEEEEd("en").format(now));
      expect(heroTime(tester), DateFormat.jm("en").format(now));
    });

    testWidgets("the bar shows what happened, on one line, once the name "
        "has scrolled under it", (tester) async {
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
      final bar = find.byKey(const Key("activity_bar_title"));
      // One line: the party is in the header, not here.
      expect(
        find.descendant(of: bar, matching: find.text("Webshop Noord")),
        findsNothing,
      );
      expect(
        find.descendant(of: bar, matching: find.byType(Text)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: bar, matching: find.text("Message signed")),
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
      for (final type in [InkWell, RowPress, GestureDetector]) {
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

    testWidgets("the logo on the fan's corner is the hero into the party's "
        "page", (tester) async {
      await pump(tester, _log(LogType.disclosure));
      expect(
        find.descendant(
          of: find.byKey(const Key("activity_hero_fan")),
          matching: find.byType(Hero),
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
      expect(heroSentence(tester), "You signed for");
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
      expect(heroSentence(tester), "You got 1 card from");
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
      expect(heroSentence(tester), "You deleted");
      expect(find.text("Deleted"), findsOneWidget);
      expect(
        find.text(
          "This cannot be undone. To have this data in your app again, "
          "get it from the issuer again.",
        ),
        findsOneWidget,
      );
    });
  });

  group("the party's page from the activity", () {
    testWidgets("the request is over: no 'You still decide'; the facts "
        "and the technical details in one card", (tester) async {
      await pump(tester, _log(LogType.disclosure, url: "https://shop.example"));
      await openParty(tester);
      expect(find.text("You still decide"), findsNothing);
      expect(find.byKey(const Key("trust_sheet_portal")), findsNothing);
      expect(find.byKey(const Key("trust_sheet_about")), findsOneWidget);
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

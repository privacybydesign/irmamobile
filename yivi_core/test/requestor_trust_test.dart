import "package:flutter/gestures.dart" show kPressTimeout;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/log_entry.dart"
    show CredentialFormat, LogCredential;
import "package:yivi_core/src/models/protocol.dart";
import "package:yivi_core/src/models/requestor_trust.dart";
import "package:yivi_core/src/models/session_state.dart";
import "package:yivi_core/src/screens/session/models/technical_details.dart";
import "package:yivi_core/src/screens/session/pairing_required.dart";
import "package:yivi_core/src/screens/session/requestor/party_hero.dart";
import "package:yivi_core/src/screens/session/requestor/requestor_card.dart";
import "package:yivi_core/src/screens/session/requestor/requestor_trust_page.dart";
import "package:yivi_core/src/theme/yivi_palette.dart";
import "package:yivi_core/src/widgets/surfaces/corner_badge.dart";
import "package:yivi_core/src/widgets/surfaces/inset_group.dart";
import "package:yivi_core/src/widgets/surfaces/party_avatar.dart";

import "support/devices.dart";
import "support/pump_translated.dart";
import "support/row_lines.dart";
import "support/test_app.dart";

TrustedParty _party({
  bool verified = false,
  String? level,
  String? source,
  String? anchor,
  TrustEvidence? evidence,
  String id = "pbdf-requestors.webshopnoord",
}) => TrustedParty(
  id: id,
  name: "Webshop Noord",
  url: null,
  parent: null,
  verified: verified,
  // As irmago sends them, unknown values included.
  trustLevel: TrustedParty.fromJson({
    "id": "",
    "name": "",
    "trust_level": level,
  }).trustLevel,
  trustSource: TrustedParty.fromJson({
    "id": "",
    "name": "",
    "trust_source": source,
  }).trustSource,
  trustAnchor: anchor,
  evidence: evidence,
);

/// Keys as they are, with parameters appended: enough to see which string
/// a row uses and what went into it.
String _t(String key, [Map<String, String>? params]) =>
    params == null ? key : "$key ${params.values.join(" / ")}";

SessionState _session(TrustedParty party, {String protocol = "irma"}) =>
    SessionState(
      id: 1,
      protocol: protocol,
      type: SessionType.disclosure,
      status: SessionStatus.requestPermission,
      requestor: party,
      responseMode: protocol == "openid4vp" ? "direct_post.jwt" : null,
    );

SelectableCredentialInstance _card(String name, CredentialFormat format) =>
    SelectableCredentialInstance(
      credentialId: name,
      hash: "hash-$name",
      name: name,
      issuer: _party(verified: true, id: "issuer"),
      format: format,
      attributes: [
        Attribute(
          claimPath: ["value"],
          displayName: "Value",
          value: AttributeValue(
            type: AttributeType.string,
            string: "sanne@devries.example",
          ),
        ),
      ],
      revoked: false,
      revocationSupported: false,
    );

/// A page with [party]'s tile, which opens its page.
class _Host extends StatelessWidget {
  final TrustedParty party;
  final List<TechGroup>? groups;
  final bool past;
  final bool issuer;

  const _Host({
    required this.party,
    this.groups,
    this.past = false,
    this.issuer = false,
  });

  @override
  Widget build(BuildContext context) {
    void open() => pushRequestorTrustPage(
      context: context,
      requestor: party,
      technicalDetails: groups,
      past: past,
      issuer: issuer,
      onDontShare: past ? null : () {},
      logoHeroTag: requestorLogoHeroTag(party),
    );
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            RequestorCard(
              requestor: party,
              logoHeroTag: requestorLogoHeroTag(party),
              onInfo: open,
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _pumpHost(
  WidgetTester tester,
  TrustedParty party, {
  List<TechGroup>? groups,
  bool past = false,
  bool issuer = false,
}) async {
  await pumpTranslated(
    tester,
    testApp(_Host(party: party, groups: groups, past: past, issuer: issuer)),
  );
  await tester.pumpAndSettle();
}

void main() {
  group("the party's tile and page", () {
    final tile = find.byKey(const Key("session_requestor_info"));
    final page = find.byKey(const Key("requestor_trust_page"));

    testWidgets("the tile is one button, named for who it is, ending in a "
        "chevron; a tap anywhere on it opens the page, back returns", (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pumpHost(tester, _party(level: "high"));
      expect(tile, findsOneWidget);
      expect(
        tester.getSemantics(tile),
        isSemantics(
          isButton: true,
          label: "Webshop Noord, Known to Yivi. What does this mean?",
        ),
      );
      expect(
        find.descendant(
          of: tile,
          matching: find.byKey(const Key("session_requestor_chevron")),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.info_outline_rounded), findsNothing);

      // Near the card's corner, away from the logo and the chevron.
      await tester.tapAt(tester.getTopLeft(tile) + const Offset(6, 6));
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      expect(find.byKey(const Key("trust_sheet_head")), findsOneWidget);

      await tester.tap(find.byKey(const Key("trust_page_back")));
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(tile, findsOneWidget);
      handle.dispose();
    });

    testWidgets("the logo grows from the tile into the page as a hero", (
      tester,
    ) async {
      final party = _party(level: "high");
      await _pumpHost(tester, party);
      final logo = find.byWidgetPredicate(
        (w) => w is Hero && w.tag == requestorLogoHeroTag(party),
      );
      await tester.tap(tile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.descendant(of: find.byType(Overlay), matching: logo),
        findsWidgets,
      );
      await tester.pumpAndSettle();
      expect(find.descendant(of: page, matching: logo), findsOneWidget);
    });

    testWidgets("the technical details are a further page, back returns to "
        "the party's page", (tester) async {
      await _pumpHost(
        tester,
        _party(level: "high"),
        groups: technicalDetailsOf(
          _session(_party(level: "high")),
          const [],
          _t,
        ),
      );
      await tester.tap(tile);
      await tester.pumpAndSettle();
      final row = find.byKey(const Key("trust_sheet_technical_details"));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("technical_details_page")), findsOneWidget);
      // The copy icon in its label's colour.
      expect(
        IconTheme.of(
          tester.element(find.byIcon(Icons.copy_rounded, skipOffstage: false)),
        ).color,
        YiviPalette.light.buttonInk,
      );

      await tester.tap(find.byKey(const Key("technical_details_back")));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("technical_details_page")), findsNothing);
      expect(page, findsOneWidget);

      await tester.tap(find.byKey(const Key("trust_page_back")));
      await tester.pumpAndSettle();
      expect(page, findsNothing);
    });

    testWidgets("a party nobody vouches for: its red line, the chevron "
        "stays grey", (tester) async {
      await _pumpHost(tester, _party());
      final chevron = tester.widget<Icon>(
        find.byKey(const Key("session_requestor_chevron")),
      );
      final ink = tester
          .widget<Text>(find.byKey(const Key("session_requestor_trust")))
          .style
          ?.color;
      expect(chevron.color, isNot(ink));
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("trust_sheet_dont_share")), findsOneWidget);
    });

    testWidgets("held sideways: who it is in the panel at the left, the "
        "facts at the right", (tester) async {
      await pumpTestApp(
        tester,
        _Host(party: _party(level: "high")),
        size: iphone14Sideways,
      );
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      final head = tester.getRect(find.byKey(const Key("trust_sheet_head")));
      final facts = tester.getRect(
        find.text("Their name and logo are verified", skipOffstage: false),
      );
      expect(head.center.dx, lessThan(422));
      expect(facts.left, greaterThan(422));
      expect(tester.takeException(), isNull);
    });

    testWidgets("a party whose trust was not evaluated: no chevron, no tap", (
      tester,
    ) async {
      await _pumpHost(tester, _party(level: ""));
      expect(tile, findsNothing);
      expect(find.byKey(const Key("session_requestor_chevron")), findsNothing);
      await tester.tap(find.byKey(const Key("session_requestor_header")));
      await tester.pumpAndSettle();
      expect(page, findsNothing);
    });
  });

  group("the party's page", () {
    final tile = find.byKey(const Key("session_requestor_info"));
    final facts = find.byKey(const Key("trust_sheet_facts"));

    Future<void> open(
      WidgetTester tester,
      TrustedParty party, {
      bool past = false,
      bool issuer = false,
      List<TechGroup>? groups,
    }) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pumpHost(
        tester,
        party,
        past: past,
        issuer: issuer,
        groups: groups,
      );
      await tester.tap(tile);
      await tester.pumpAndSettle();
    }

    String trustLine(WidgetTester tester) => tester
        .widget<Text>(find.byKey(const Key("trust_sheet_trust")))
        .textSpan!
        .toPlainText();

    Color? factsFill(WidgetTester tester) =>
        (tester.widget<Container>(facts).decoration as ShapeDecoration?)?.color;

    testWidgets("Yivi knows it: the name as the title, who vouches, two "
        "facts on a white card, decide, no link to the portal", (tester) async {
      await open(
        tester,
        _party(
          level: "high",
          evidence: TrustEvidence(registrationId: "reg.1"),
        ),
      );
      final page = tester.element(facts);
      expect(
        tester.widget<Text>(find.byKey(const Key("trust_sheet_head"))).data,
        "Webshop Noord",
      );
      expect(trustLine(tester), "Known to Yivi");
      expect(find.text("What that means"), findsOneWidget);
      for (final fact in [
        "Their name and logo are verified",
        "They are listed on the Yivi Portal",
      ]) {
        expect(
          find.descendant(of: facts, matching: find.text(fact)),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(of: facts, matching: find.byIcon(Icons.check_rounded)),
        findsNWidgets(2),
      );
      expect(factsFill(tester), YiviPalette.of(page).surface);
      expect(find.text("You still decide"), findsOneWidget);
      // About the party, faint on the page.
      expect(find.text("Checked by"), findsOneWidget);
      expect(find.text("Yivi"), findsOneWidget);
      expect(find.text("Registered as"), findsOneWidget);
      expect(find.text("reg.1"), findsOneWidget);
      expect(find.byKey(const Key("trust_sheet_website")), findsNothing);
      // In one table; no link to the list of every organisation.
      expect(
        find.descendant(
          of: find.byKey(const Key("trust_sheet_about")),
          matching: find.text("Checked by"),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key("trust_sheet_portal")), findsNothing);
      // The old verdict heading and sentence are gone.
      expect(find.text("Yivi checked who Webshop Noord is."), findsNothing);
      expect(
        find.byKey(const Key("trust_sheet_technical_details")),
        findsNothing,
      );
    });

    testWidgets("someone else vouches: its facts, the EU list as a link, the "
        "anchor as who checked", (tester) async {
      await open(
        tester,
        _party(level: "medium", source: "eu_trusted_list", anchor: "QTSP"),
      );
      expect(trustLine(tester), "Verified in the EU");
      expect(find.text("What that means"), findsOneWidget);
      expect(find.text("Their name comes from that check"), findsOneWidget);
      expect(find.text("They are not known to Yivi itself"), findsOneWidget);
      expect(
        find.descendant(
          of: facts,
          matching: find.byIcon(Icons.info_outline_rounded),
        ),
        findsOneWidget,
      );
      expect(find.text("QTSP"), findsOneWidget);
      expect(find.byKey(const Key("trust_sheet_eu_list")), findsOneWidget);
      expect(find.byKey(const Key("trust_sheet_portal")), findsNothing);
      expect(find.text("You still decide"), findsOneWidget);
    });

    testWidgets("nobody vouches: a red card with two crosses, Don't share, "
        "contact, register; nobody checked them", (tester) async {
      await open(tester, _party(level: "low"));
      final page = tester.element(facts);
      expect(trustLine(tester), "Not known by Yivi");
      expect(find.text("What you should know"), findsOneWidget);
      expect(factsFill(tester), YiviPalette.of(page).errorSurface);
      expect(
        find.descendant(of: facts, matching: find.byIcon(Icons.close_rounded)),
        findsNWidgets(2),
      );
      expect(find.text("Nobody checked who they are"), findsOneWidget);
      expect(
        find.text("Their name and logo come from themselves"),
        findsOneWidget,
      );
      expect(find.text("Sharing is your own responsibility"), findsNothing);
      expect(find.byKey(const Key("trust_sheet_dont_share")), findsOneWidget);
      expect(find.byKey(const Key("trust_sheet_contact")), findsOneWidget);
      expect(find.byKey(const Key("trust_sheet_register")), findsOneWidget);
      expect(find.text("Nobody"), findsOneWidget);
      expect(find.byKey(const Key("trust_sheet_portal")), findsNothing);
    });

    testWidgets("the lines start at the rows' text and give way beside a "
        "pressed row", (tester) async {
      await open(tester, _party(level: "low"));
      final row = find.byKey(const Key("trust_sheet_dont_share"));
      final group = find.ancestor(of: row, matching: find.byType(InsetGroup));
      expect(tester.widget<InsetGroup>(group).dividerIndent, 68);
      expect(
        tester.getTopLeft(find.text("Don't share")).dx -
            tester.getTopLeft(group).dx,
        68,
      );
      expect(lineOpacities(tester, of: group), [1, 1]);

      Future<void> press(Finder row, List<double> lines) async {
        final gesture = await tester.startGesture(tester.getCenter(row));
        await tester.pump(kPressTimeout);
        expect(lineOpacities(tester, of: group), lines);
        await gesture.cancel();
        await tester.pumpAndSettle();
        expect(lineOpacities(tester, of: group), [1, 1]);
      }

      await press(row, [0, 1]);
      // Contact only says something: it cannot be pressed.
      await press(find.byKey(const Key("trust_sheet_contact")), [1, 1]);
      await press(find.byKey(const Key("trust_sheet_register")), [1, 0]);

      final about = find.byKey(const Key("trust_sheet_about"));
      expect(tester.widget<InsetGroup>(about).dividerIndent, 16);
    });

    testWidgets("from the activity (past): no decide and no Don't share", (
      tester,
    ) async {
      await open(tester, _party(level: "high"), past: true);
      expect(find.text("You still decide"), findsNothing);
      expect(find.text("Good to know"), findsNothing);
      expect(find.byKey(const Key("trust_sheet_portal")), findsNothing);

      await tester.tap(find.byKey(const Key("trust_page_back")));
      await tester.pumpAndSettle();
      await open(tester, _party(level: "low"), past: true);
      expect(find.byKey(const Key("trust_sheet_dont_share")), findsNothing);
      expect(find.byKey(const Key("trust_sheet_contact")), findsOneWidget);
      expect(find.byKey(const Key("trust_sheet_register")), findsOneWidget);
    });

    testWidgets("an issuer nobody vouches for, from the activity: only "
        "contact", (tester) async {
      await open(tester, _party(level: "low"), past: true, issuer: true);
      expect(find.byKey(const Key("trust_sheet_dont_share")), findsNothing);
      expect(find.byKey(const Key("trust_sheet_register")), findsNothing);
      expect(find.byKey(const Key("trust_sheet_contact")), findsOneWidget);
    });

    testWidgets("the website after who vouches, and on its own row", (
      tester,
    ) async {
      await open(
        tester,
        TrustedParty(
          id: "p",
          name: "Webshop Noord",
          url: "https://www.webshopnoord.nl/x",
          parent: null,
          verified: true,
        ),
      );
      expect(trustLine(tester), "Known to Yivi · webshopnoord.nl");
      expect(
        find.descendant(
          of: find.byKey(const Key("trust_sheet_website")),
          matching: find.text("webshopnoord.nl"),
        ),
        findsOneWidget,
      );
    });

    testWidgets("the technical details: a plain row with a chevron, in the "
        "links card", (tester) async {
      await open(
        tester,
        _party(level: "high"),
        groups: technicalDetailsOf(
          _session(_party(level: "high")),
          const [],
          _t,
        ),
      );
      final row = find.byKey(const Key("trust_sheet_technical_details"));
      expect(
        find.descendant(of: row, matching: find.text("Technical details")),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.byIcon(Icons.chevron_right)),
        findsOneWidget,
      );
      // Under the facts, in the same card.
      expect(
        find.descendant(
          of: find.byKey(const Key("trust_sheet_about")),
          matching: find.byKey(const Key("trust_sheet_technical_details")),
        ),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(row).dy,
        greaterThan(
          tester.getTopLeft(find.byKey(const Key("trust_sheet_checked_by"))).dy,
        ),
      );
    });
  });

  group("the party header", () {
    final page = find.byKey(const Key("requestor_trust_page"));
    final line = find.byKey(const Key("party_line"));

    Future<void> pumpHeader(WidgetTester tester, TrustedParty party) async {
      await pumpTranslated(
        tester,
        testApp(
          Scaffold(
            body: SafeArea(
              child: Builder(
                builder: (context) => PartyHero(
                  requestor: party,
                  sentence: "Share data with",
                  direction: PartyDirection.give,
                  lineKey: const Key("party_line"),
                  onInfo: () => pushRequestorTrustPage(
                    context: context,
                    requestor: party,
                    logoHeroTag: requestorLogoHeroTag(party),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// The line's shield: its fill and whether it has the check.
    ({Color fill, bool vouched})? shield(WidgetTester tester) {
      final found = find.byKey(const Key("party_line_shield"));
      if (found.evaluate().isEmpty) return null;
      final painter = tester.widget<CustomPaint>(found).painter! as dynamic;
      return (fill: painter.fill as Color, vouched: painter.vouched as bool);
    }

    for (final (name, party, text, vouched) in [
      ("Yivi knows it", _party(level: "high"), "Known party", true),
      (
        "verified in the EU",
        _party(level: "medium", source: "eu_trusted_list", anchor: "QTSP"),
        "Verified in the EU",
        true,
      ),
      (
        "verified by a named anchor",
        _party(level: "medium", source: "other", anchor: "Some CA"),
        "Verified by Some CA",
        true,
      ),
      (
        "confirmed by someone unnamed",
        _party(level: "medium"),
        "Identity confirmed",
        true,
      ),
      ("nobody vouches", _party(level: "low"), "Not known by Yivi", false),
      ("not evaluated", _party(level: ""), "About this party", null),
    ]) {
      testWidgets("$name: '$text', its shield, and it opens the party's page", (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await pumpHeader(tester, party);
        final words = find.descendant(
          of: line,
          matching: find.textContaining(text),
        );
        expect(words, findsOneWidget);
        // Blue; red when nobody vouches.
        final palette = YiviPalette.of(tester.element(line));
        expect(
          tester.widget<Text>(words).style?.color,
          vouched == false ? palette.errorText : palette.link,
        );
        // A button named by its text, 44 high at least.
        expect(
          tester.getSemantics(line),
          isSemantics(isButton: true, label: text),
        );
        expect(tester.getSize(line).height, greaterThanOrEqualTo(44));
        // The shield: a check, a cross, or none, in the trust's colour.
        expect(shield(tester)?.vouched, vouched);
        final style = RequestorTrustStyle.of(tester.element(line), party);
        if (vouched != null) expect(shield(tester)!.fill, style.badge);
        // On the logo which way the data goes, never the trust.
        final badge = tester.widget<CornerBadge>(
          find.descendant(
            of: find.byType(PartyHero),
            matching: find.byType(CornerBadge),
          ),
        );
        expect(badge.icon, Icons.arrow_upward_rounded);

        await tester.tap(line);
        await tester.pumpAndSettle();
        expect(page, findsOneWidget);
        handle.dispose();
      });
    }

    testWidgets("the logo is a button that opens the party's page too", (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpHeader(tester, _party(level: "high"));
      final logo = find.byKey(const Key("party_hero_logo"));
      expect(
        tester.getSemantics(logo),
        isSemantics(isButton: true, label: "About Webshop Noord"),
      );
      await tester.tap(logo);
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      handle.dispose();
    });

    testWidgets("the heading is a header; the logo is not read out", (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpHeader(tester, _party(level: "high"));
      expect(
        find.semantics.byPredicate(
          (n) =>
              n.label == "Share data with Webshop Noord" &&
              n.getSemanticsData().flagsCollection.isHeader,
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(PartyHero),
          matching: find.bySemanticsLabel(RegExp("^Webshop Noord\$")),
        ),
        findsNothing,
      );
      handle.dispose();
    });

    for (final dark in [false, true]) {
      testWidgets("Yivi knows it, ${dark ? "dark" : "light"}: the shield's "
          "green", (tester) async {
        final party = _party(level: "high");
        await pumpTranslated(
          tester,
          testApp(
            Scaffold(
              body: PartyHero(
                requestor: party,
                sentence: "Share data with",
                onInfo: () {},
              ),
            ),
            brightness: dark ? Brightness.dark : Brightness.light,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          shield(tester)!.fill,
          dark ? YiviPalette.successMark : YiviPalette.light.successText,
        );
        // No direction given: no badge on the logo.
        expect(find.byType(CornerBadge), findsNothing);
      });
    }

    testWidgets("a long anchor wraps; it is never cut off", (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const anchor =
          "Stichting Toezicht Vertrouwensdiensten Nederland en Omstreken";
      await pumpHeader(
        tester,
        _party(level: "medium", source: "other", anchor: anchor),
      );
      final text = tester.widget<Text>(
        find.descendant(of: line, matching: find.byType(Text)),
      );
      expect(text.maxLines, isNull);
      expect(text.overflow, isNull);
      expect(tester.getSize(line).height, greaterThan(44));
      expect(tester.takeException(), isNull);
    });
  });

  group("requestorTrustOf", () {
    test("before the trust ladder: verified or not", () {
      expect(requestorTrustOf(_party(verified: true)), RequestorTrust.yivi);
      expect(requestorTrustOf(_party()), RequestorTrust.unknown);
    });

    test("verified by a CA other than Yivi's: someone else vouches", () {
      expect(
        requestorTrustOf(_party(verified: true, source: "yivi_trust_list")),
        RequestorTrust.yivi,
      );
      expect(
        requestorTrustOf(_party(verified: true, source: "yivi_scheme")),
        RequestorTrust.yivi,
      );
      expect(
        requestorTrustOf(_party(verified: true, source: "other")),
        RequestorTrust.elsewhere,
      );
    });

    test("the ladder's rungs, which win over verified", () {
      expect(requestorTrustOf(_party(level: "high")), RequestorTrust.yivi);
      expect(
        requestorTrustOf(_party(level: "medium")),
        RequestorTrust.elsewhere,
      );
      expect(
        requestorTrustOf(_party(verified: true, level: "low")),
        RequestorTrust.unknown,
      );
      expect(requestorTrustOf(_party(level: "")), RequestorTrust.unevaluated);
    });

    test("a rung this app doesn't know is read cautiously", () {
      expect(requestorTrustOf(_party(level: "ultra")), RequestorTrust.unknown);
    });

    test("medium and high are vouched for; only unknown is risky", () {
      expect(RequestorTrust.yivi.vouched, isTrue);
      expect(RequestorTrust.elsewhere.vouched, isTrue);
      expect(RequestorTrust.elsewhere.risky, isFalse);
      expect(RequestorTrust.unknown.risky, isTrue);
      expect(RequestorTrust.unevaluated.vouched, isFalse);
      expect(RequestorTrust.unevaluated.risky, isFalse);
    });

    test("an EU trusted list, a named anchor, or nothing said", () {
      expect(
        elsewhereSourceOf(_party(source: "eu_trusted_list", anchor: "QTSP")),
        ElsewhereSource.euTrustedList,
      );
      expect(
        elsewhereSourceOf(_party(source: "other", anchor: "Some CA")),
        ElsewhereSource.namedAnchor,
      );
      expect(elsewhereSourceOf(_party()), ElsewhereSource.unspecified);
    });
  });

  group("technicalDetailsOf", () {
    test("IRMA, before the ladder: what the app knows", () {
      final groups = technicalDetailsOf(_session(_party(verified: true)), [
        _card("Email address", CredentialFormat.idemix),
      ], _t);
      expect(groups.map((g) => g.title), [
        "share.tech.group.who",
        "share.tech.group.how",
        "share.tech.group.what",
      ]);
      final who = {for (final r in groups[0].rows) r.label: r};
      expect(who["share.tech.row.name"]!.value, "Webshop Noord");
      expect(
        who["share.tech.row.identifier"]!.value,
        "pbdf-requestors.webshopnoord",
      );
      expect(
        who["share.tech.row.trust_level"]!.value,
        "share.tech.level.verified",
      );
      // Nothing irmago didn't send.
      expect(who.containsKey("share.tech.row.trust_source"), isFalse);
      expect(who.containsKey("share.tech.row.cert_issuer"), isFalse);

      final how = {for (final r in groups[1].rows) r.label: r.value};
      expect(how["share.tech.row.protocol"], "share.tech.protocol.irma");
      expect(how["share.tech.row.session"], "share.tech.session.disclosure");
      expect(how.containsKey("share.tech.row.response"), isFalse);

      expect(groups[2].rows.single.label, "Email address");
      expect(
        groups[2].rows.single.value,
        "share.tech.card share.tech.format.idemix / Webshop Noord",
      );
    });

    test("OpenID4VP at medium: the trust system, anchor and certificate", () {
      final groups = technicalDetailsOf(
        _session(
          _party(
            id: "x509_san_dns:webshopnoord.nl",
            level: "medium",
            source: "eu_trusted_list",
            anchor: "Example Trust Services",
            evidence: TrustEvidence(
              certificate: TrustCertificate(
                subject: "CN=webshopnoord.nl",
                issuer: "Example Trust Services CA",
                notAfter: 1893456000, // 2030-01-01
              ),
            ),
          ),
          protocol: "openid4vp",
        ),
        [_card("Email address", CredentialFormat.sdjwtvc)],
        _t,
      );
      final who = {for (final r in groups[0].rows) r.label: r.value};
      expect(who["share.tech.row.trust_level"], "share.tech.level.medium");
      expect(
        who["share.tech.row.trust_source"],
        "share.tech.source.eu_trusted_list",
      );
      expect(who["share.tech.row.trust_anchor"], "Example Trust Services");
      expect(who["share.tech.row.cert_subject"], "CN=webshopnoord.nl");
      expect(who["share.tech.row.cert_valid"], "2030-01-01");
      final how = {for (final r in groups[1].rows) r.label: r.value};
      expect(how["share.tech.row.response"], "direct_post.jwt");
    });

    test("from a log entry: who, the protocol only, and each card with a "
        "format; the past tense", () {
      LogCredential card(String name, List<CredentialFormat> formats) =>
          LogCredential(
            credentialId: name,
            formats: formats,
            name: name,
            issuer: _party(verified: true, id: "issuer"),
            attributes: const [],
            revoked: false,
            revocationSupported: false,
          );
      final groups = loggedTechnicalDetailsOf(
        party: _party(verified: true),
        protocol: Protocol.openid4vp,
        cards: [
          card("Email address", [CredentialFormat.sdjwtvc]),
          card("No format", const []),
        ],
        received: false,
        t: _t,
      );
      expect(groups.map((g) => g.title), [
        "activity.tech.shared.who",
        "activity.tech.shared.how",
        "activity.tech.shared.what",
      ]);
      expect(groups[0].rows.first.value, "Webshop Noord");
      expect(groups[1].rows.single.value, "share.tech.protocol.openid4vp");
      // A card whose format the log lacks is left out.
      expect(groups[2].rows.single.label, "Email address");

      final received = loggedTechnicalDetailsOf(
        party: _party(verified: true),
        protocol: Protocol.irma,
        cards: [card("No format", const [])],
        received: true,
        t: _t,
      );
      expect(received.map((g) => g.title), [
        "activity.tech.received.who",
        "activity.tech.received.how",
      ]);
    });

    test("the copied text holds no personal values", () {
      final text = technicalDetailsText(
        technicalDetailsOf(_session(_party(verified: true)), [
          _card("Email address", CredentialFormat.idemix),
        ], _t),
      );
      expect(
        text,
        contains("share.tech.row.protocol: share.tech.protocol.irma"),
      );
      expect(text, isNot(contains("sanne@devries.example")));
    });
  });

  // The wire values of the trust fields, every one of them and what an
  // unknown one does.
  group("the trust fields' values", () {
    test("read from irmago's JSON keys", () {
      final party = TrustedParty.fromJson({
        "id": "p",
        "name": "P",
        "trust_level": "medium",
        "trust_source": "eu_trusted_list",
        "trust_anchor": "QTSP",
      });
      expect(party.trustLevel, TrustLevel.medium);
      expect(party.trustSource, TrustSource.euTrustedList);
      expect(party.trustAnchor, "QTSP");
      expect(party.verified, isFalse);
      expect(requestorTrustOf(party), RequestorTrust.elsewhere);
    });

    test("every rung and source on the wire, and unknown ones", () {
      TrustedParty of(Map<String, dynamic> json) =>
          TrustedParty.fromJson({"id": "p", "name": "P", ...json});
      expect(of({"trust_level": "high"}).trustLevel, TrustLevel.high);
      expect(of({"trust_level": "medium"}).trustLevel, TrustLevel.medium);
      expect(of({"trust_level": "low"}).trustLevel, TrustLevel.low);
      expect(of({"trust_level": ""}).trustLevel, TrustLevel.unevaluated);
      expect(
        of({"trust_level": "extreme"}).trustLevel,
        TrustLevel.unrecognised,
      );
      expect(of({}).trustLevel, isNull);
      expect(
        of({"trust_source": "yivi_scheme"}).trustSource,
        TrustSource.yiviScheme,
      );
      expect(
        of({"trust_source": "yivi_trust_list"}).trustSource,
        TrustSource.yiviTrustList,
      );
      expect(
        of({"trust_source": "eu_trusted_list"}).trustSource,
        TrustSource.euTrustedList,
      );
      expect(of({"trust_source": "other"}).trustSource, TrustSource.other);
      expect(of({"trust_source": "somewhere"}).trustSource, isNull);
      expect(of({}).trustSource, isNull);
    });

    test("every source of a verified party before the ladder", () {
      RequestorTrust of(String? source) =>
          requestorTrustOf(_party(verified: true, source: source));
      expect(of("yivi_scheme"), RequestorTrust.yivi);
      expect(of("yivi_trust_list"), RequestorTrust.yivi);
      expect(of("eu_trusted_list"), RequestorTrust.elsewhere);
      expect(of("other"), RequestorTrust.elsewhere);
      expect(of(null), RequestorTrust.yivi);
      // A source this app does not know: Yivi's reading, as today.
      expect(of("somewhere"), RequestorTrust.yivi);
    });

    test("the rung decides, whatever the source", () {
      for (final source in [
        "yivi_scheme",
        "yivi_trust_list",
        "eu_trusted_list",
        "other",
        null,
      ]) {
        expect(
          requestorTrustOf(_party(level: "high", source: source)),
          RequestorTrust.yivi,
        );
        expect(
          requestorTrustOf(_party(level: "low", source: source)),
          RequestorTrust.unknown,
        );
      }
    });

    test("an unknown source names no EU list", () {
      expect(
        elsewhereSourceOf(_party(source: "somewhere")),
        ElsewhereSource.unspecified,
      );
    });

    test("the technical details: every rung, every source", () {
      Map<String, String?> who(TrustedParty party) => {
        for (final r in technicalDetailsOf(
          _session(party),
          const [],
          _t,
        )[0].rows)
          r.label: r.value,
      };
      String? level(String? rung, {bool verified = false}) => who(
        _party(level: rung, verified: verified),
      )["share.tech.row.trust_level"];
      expect(level("high"), "share.tech.level.high");
      expect(level("medium"), "share.tech.level.medium");
      expect(level("low"), "share.tech.level.low");
      expect(level(""), "share.tech.level.unevaluated");
      // Unlike requestorTrustOf, an unknown rung reads as not evaluated here.
      expect(level("ultra"), "share.tech.level.unevaluated");
      expect(level(null, verified: true), "share.tech.level.verified");
      expect(level(null), "share.tech.level.not_verified");

      String? source(String? source) => who(
        _party(verified: true, source: source, anchor: "Anchor"),
      )["share.tech.row.trust_source"];
      expect(source("yivi_scheme"), "share.tech.source.yivi_scheme");
      expect(source("yivi_trust_list"), "share.tech.source.yivi_trust_list");
      expect(source("eu_trusted_list"), "share.tech.source.eu_trusted_list");
      expect(source("other"), "Anchor");
      expect(source("somewhere"), isNull);
      expect(source(null), isNull);
    });

    test("the technical details: every protocol, and one it does not "
        "know", () {
      String? protocol(String protocol) => {
        for (final r in technicalDetailsOf(
          _session(_party(verified: true), protocol: protocol),
          const [],
          _t,
        )[1].rows)
          r.label: r.value,
      }["share.tech.row.protocol"];
      expect(protocol("irma"), "share.tech.protocol.irma");
      expect(protocol("openid4vp"), "share.tech.protocol.openid4vp");
      expect(protocol("openid4vci"), "share.tech.protocol.openid4vci");
      // Shown as irmago sent it.
      expect(protocol("future"), "future");
    });
  });

  testWidgets("on the pairing screen the logo grows into the party's page "
      "as a hero", (tester) async {
    final party = _party(level: "high");
    await pumpTranslated(
      tester,
      testApp(
        PairingRequired(
          pairingCode: "8K4Q",
          requestor: party,
          onDismiss: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    final logo = find.byType(PartyAvatar);
    final small = tester.getRect(logo).width;
    expect(small, PartyHero.logoSize);
    await tester.tap(find.byKey(const Key("party_hero_logo")));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final flying = tester.getRect(logo).width;
    expect(flying, lessThan(small));
    expect(flying, greaterThan(88));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key("requestor_trust_page")), findsOneWidget);
    expect(tester.getRect(logo).width, 88);
  });
}

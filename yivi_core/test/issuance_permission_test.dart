import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_riverpod/misc.dart" show Override;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:yivi_core/src/data/irma_bridge.dart";
import "package:yivi_core/src/data/irma_preferences.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/data/session_repository.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/credential_store.dart";
import "package:yivi_core/src/models/event.dart";
import "package:yivi_core/src/models/requestor_trust.dart";
import "package:yivi_core/src/models/session_state.dart";
import "package:yivi_core/src/providers/irma_repository_provider.dart";
import "package:yivi_core/src/providers/preferences_provider.dart";
import "package:yivi_core/src/providers/session_state_provider.dart";
import "package:yivi_core/src/screens/session/issuance/issuance_permission.dart";
import "package:yivi_core/src/screens/session/requestor/requestor_card.dart";
import "package:yivi_core/src/screens/session/requestor/requestor_trust_page.dart";
import "package:yivi_core/src/screens/session/result/card_pile.dart";
import "package:yivi_core/src/screens/session/session_screen.dart";
import "package:yivi_core/src/widgets/buttons/pill_buttons.dart";
import "package:yivi_core/src/widgets/credential_card/attribute_groups/driving_licence/driving_licence_categories_renderer.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";
import "package:yivi_core/src/widgets/surfaces/status_chip.dart";

import "missing_data_fixtures.dart";
import "support/pump_translated.dart";
import "support/test_app.dart";

// The issuance permission: one card or a pile of several, and what it says
// when the issuance runs inside a request.

class _SilentBridge extends IrmaBridge {
  @override
  void dispatch(Event event) {}
}

Attribute _value(String path, String name, String value) => Attribute(
  claimPath: [path],
  displayName: name,
  value: AttributeValue(type: AttributeType.string, string: value),
);

Credential _card(
  String id, {
  String issuer = "Gemeente",
  List<Attribute> attributes = const [],
}) => Credential(
  credentialId: id,
  hash: "hash-$id",
  name: "Card $id",
  issuer: testParty(issuer),
  credentialInstanceIds: const {},
  batchInstanceCountsRemaining: const {},
  attributes: attributes,
  revoked: false,
  revocationSupported: false,
  issueUrl: null,
);

CredentialDescriptor _wanted(
  String id, {
  List<Attribute> attributes = const [],
}) => CredentialDescriptor(
  credentialId: id,
  name: "Card $id",
  issuer: testParty("Gemeente"),
  category: null,
  attributes: attributes,
  issueURL: "https://gemeente.example",
);

SessionState _issuance(int id, List<Credential> cards) => SessionState(
  id: id,
  protocol: "irma",
  type: SessionType.issuance,
  status: SessionStatus.requestPermission,
  requestor: testParty("Gemeente"),
  offeredCredentials: cards,
);

Future<List<Override>> _env() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await IrmaPreferences.fromInstance(
    mostRecentTermsUrlNl: "",
    mostRecentTermsUrlEn: "",
  );
  final repo = IrmaRepository(client: _SilentBridge(), preferences: prefs);
  addTearDown(repo.close);
  return [
    preferencesProvider.overrideWithValue(prefs),
    irmaRepositoryProvider.overrideWithValue(repo),
  ];
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  List<Override> overrides = const [],
}) async {
  final env = (await tester.runAsync(_env))!;
  await pumpTranslated(
    tester,
    testApp(home, overrides: [...env, ...overrides]),
  );
  await tester.pumpAndSettle();
}

void main() {
  final email = _card(
    "email",
    attributes: [_value("email", "Email address", "me@example.com")],
  );
  final twoSteps = [
    testMissing([
      [_wanted("idin")],
    ]),
    testMissing([
      [_wanted("email")],
    ]),
  ];

  testWidgets("one card: the card, its title, where it comes from and every "
      "value", (tester) async {
    await _pump(
      tester,
      IssuancePermission(
        issuedCredentials: [email],
        onDismiss: () {},
        onGivePermission: () {},
      ),
    );

    // The same page as in the Change sheet: the card large at the top, the
    // title under it, then "From", the issuer's logo with its badge and
    // the name.
    final hero = find.byKey(const Key("issuance_hero"));
    expect(hero, findsOneWidget);
    expect(tester.getSize(hero).width, 312);
    expect(find.text("Add Card email"), findsOneWidget);
    final source = find.byKey(const Key("issuance_source"));
    expect(
      tester.getRect(source).top,
      greaterThan(tester.getRect(find.text("Add Card email")).bottom),
    );
    final line = tester.widget<RichText>(
      find.descendant(of: source, matching: find.byType(RichText)).first,
    );
    expect(line.text.toPlainText(), contains("From"));
    expect(line.text.toPlainText(), contains("Gemeente"));
    expect(
      tester.getSize(find.byKey(const Key("issuance_source_logo"))),
      const Size(28, 28),
    );
    final badge = tester.widget<RequestorTrustBadge>(
      find.byKey(const Key("issuance_source_badge")),
    );
    expect(badge.style.trust, RequestorTrust.yivi);
    expect(badge.size, 13);
    expect(
      find.bySemanticsLabel(
        "From Gemeente, Known to Yivi. More about this party",
      ),
      findsOneWidget,
    );
    // No lead sentence and no issuer block any more.
    expect(find.text("You get a card from"), findsNothing);
    expect(find.byKey(const Key("session_requestor_header")), findsNothing);
    expect(find.text("This goes in your app"), findsOneWidget);
    expect(find.byKey(const Key("issuance_card_0")), findsOneWidget);
    expect(find.text("Add"), findsOneWidget);
    expect(find.byType(CardPile), findsNothing);
    expect(find.text("me@example.com"), findsOneWidget);
    expect(find.byKey(const Key("issuance_mismatch")), findsNothing);
  });

  testWidgets("several cards: a pile, a group each, added together", (
    tester,
  ) async {
    var added = 0;
    await _pump(
      tester,
      IssuancePermission(
        issuedCredentials: [
          email,
          _card("phone", attributes: [_value("phone", "Phone", "0612345678")]),
          _card("name", attributes: [_value("name", "Name", "Anna")]),
        ],
        onDismiss: () {},
        onGivePermission: () => added++,
      ),
    );

    expect(find.text("Add 3 cards"), findsNWidgets(2));
    expect(find.byType(CardPile), findsOneWidget);
    expect(find.byKey(const Key("issuance_hero")), findsNothing);
    // The first card in front: drawn last.
    final pile = tester
        .widgetList<CredentialCardArt>(
          find.descendant(
            of: find.byType(CardPile),
            matching: find.byType(CredentialCardArt),
          ),
        )
        .toList();
    expect(pile.last.credential, email);
    // No "This goes in your app": per card its picture and name as a
    // section heading.
    expect(find.text("This goes in your app"), findsNothing);
    for (final (i, name) in ["Card email", "Card phone", "Card name"].indexed) {
      final card = find.byKey(Key("issuance_card_$i"));
      expect(card, findsOneWidget);
      expect(
        find.descendant(
          of: card,
          matching: find.byWidgetPredicate(
            (w) => w is Text && w.data == name && w.style?.fontSize == 16,
          ),
        ),
        findsOne,
      );
      final picture = tester.widget<CredentialCardArt>(
        find.descendant(of: card, matching: find.byType(CredentialCardArt)),
      );
      expect(picture.width, 36);
    }
    expect(find.text("Anna"), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key("bottom_bar_primary")));

    await tester.tap(find.byKey(const Key("bottom_bar_primary")));
    expect(added, 1);
  });

  testWidgets("a driving licence: its categories collapse to the ones held, "
      "as on its detail screen", (tester) async {
    Attribute flag(String code, bool held) => Attribute(
      claimPath: ["category$code"],
      displayName: "Category $code",
      value: AttributeValue(type: AttributeType.boolean, boolValue: held),
    );
    Attribute date(String code, String kind, String? value) =>
        _value("category$code$kind", "Category $code $kind", value ?? "");
    final licence = _card(
      "irma-demo.pbdf.drivinglicence",
      attributes: [
        _value("documentNumber", "Document number", "AB1234567"),
        for (final code in DrivingLicenceCategoriesRenderer.codes) ...[
          flag(code, code == "B"),
          date(code, "DateOfIssue", code == "B" ? "2015-03-01" : null),
          date(code, "DateOfExpiry", code == "B" ? "2030-03-01" : null),
        ],
      ],
    );
    await _pump(
      tester,
      IssuancePermission(
        issuedCredentials: [licence],
        onDismiss: () {},
        onGivePermission: () {},
      ),
    );

    final table = find.byKey(
      const Key("attribute_group_driving_licence_categories"),
    );
    expect(table, findsOneWidget);
    expect(find.text("Document number"), findsOneWidget);
    expect(
      find.byKey(const Key("driving_licence_categories_toggle")),
      findsOneWidget,
    );
    final notHeld = DrivingLicenceCategoriesRenderer.codes.length - 1;
    expect(
      find.descendant(
        of: table,
        matching: find.text("+ $notHeld categories not held"),
      ),
      findsOneWidget,
    );
    expect(find.descendant(of: table, matching: find.text("C")), findsNothing);
  });

  testWidgets("the band and the bar's title come once the title has "
      "scrolled away", (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await _pump(
      tester,
      IssuancePermission(
        issuedCredentials: [
          for (var n = 0; n < 4; n++)
            _card(
              "card$n",
              attributes: [
                for (var f = 0; f < 4; f++)
                  _value("f$f", "Field $f", "value $n.$f"),
              ],
            ),
        ],
        onDismiss: () {},
        onGivePermission: () {},
      ),
    );
    final band = find.byKey(const Key("scroll_edge_band"));
    final scroll = find.byKey(const Key("issuance_scroll_view"));
    double barTitle() => tester
        .widget<AnimatedOpacity>(find.byKey(const Key("irma_app_bar_title")))
        .opacity;
    expect(band, findsNothing);
    expect(barTitle(), 0);
    // No issuer under the bar any more.
    expect(find.byKey(const Key("requestor_compact_bar")), findsNothing);
    // Past the title: the bar's title, and the band with it.
    await tester.drag(scroll, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(band, findsOneWidget);
    expect(barTitle(), 1);
    expect(find.byKey(const Key("requestor_compact_bar")), findsNothing);
    await tester.drag(scroll, const Offset(0, 800));
    await tester.pumpAndSettle();
    expect(band, findsNothing);
  });

  testWidgets("the source line opens the issuer's page, its logo a hero into "
      "it", (tester) async {
    await _pump(
      tester,
      IssuancePermission(
        issuedCredentials: [_card("email")],
        onDismiss: () {},
        onGivePermission: () {},
      ),
    );
    final logo = find.byWidgetPredicate(
      (w) => w is Hero && w.tag == requestorLogoHeroTag(testParty("Gemeente")),
    );
    expect(logo, findsOneWidget);
    await tester.tap(find.byKey(const Key("issuance_source")));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // In flight: the logo goes from the card into the page.
    expect(
      find.descendant(of: find.byType(Overlay), matching: logo),
      findsWidgets,
    );
    await tester.pumpAndSettle();
    expect(find.byType(RequestorTrustPage), findsOneWidget);
    // On the page, and back in the line under it (offstage) to fly back to.
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Hero && w.tag == requestorLogoHeroTag(testParty("Gemeente")),
        skipOffstage: false,
      ),
      findsNWidgets(2),
    );
  });

  final phone = _card(
    "phone",
    attributes: [_value("phone", "Phone", "0612345678")],
  );

  testWidgets("no chips inside a request", (tester) async {
    await _pump(
      tester,
      IssuancePermission(
        issuedCredentials: [email, phone],
        forRequest: testSession(missing: twoSteps),
        onDismiss: () {},
        onGivePermission: () {},
      ),
    );

    // Both tiles, and no chip on either: not "Asked", not "Comes too".
    expect(find.byKey(const Key("issuance_card_0")), findsOneWidget);
    expect(find.byKey(const Key("issuance_card_1")), findsOneWidget);
    expect(find.byType(StatusChip), findsNothing);
    expect(find.text("Asked"), findsNothing);
    expect(find.text("Comes too"), findsNothing);
  });

  testWidgets("one card inside a request: no chip", (tester) async {
    await _pump(
      tester,
      IssuancePermission(
        issuedCredentials: [email],
        forRequest: testSession(missing: twoSteps),
        onDismiss: () {},
        onGivePermission: () {},
      ),
    );

    expect(find.text("Asked"), findsNothing);
    expect(find.text("Comes too"), findsNothing);
  });

  testWidgets("a value the request cannot use is warned about first", (
    tester,
  ) async {
    final bank = _card("bank", attributes: [_value("bic", "BIC", "INGBNL2A")]);
    await _pump(
      tester,
      IssuancePermission(
        issuedCredentials: [bank],
        forRequest: testSession(
          missing: [
            testMissing([
              [
                _wanted(
                  "bank",
                  attributes: [
                    Attribute(
                      claimPath: ["bic"],
                      displayName: "BIC",
                      requestedValue: AttributeValue(
                        type: AttributeType.string,
                        string: "RABONL2U",
                      ),
                    ),
                  ],
                ),
              ],
            ]),
          ],
        ),
        onDismiss: () {},
        onGivePermission: () {},
      ),
    );

    expect(find.byKey(const Key("issuance_mismatch")), findsOneWidget);
    final box = find.byKey(const Key("issuance_mismatch"));
    expect(
      find.descendant(
        of: box,
        matching: find.text(
          "This card has another value than Test Verifier asks for. "
          "You can add it, but you can't share this with it.",
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: box, matching: find.text("BIC RABONL2U")),
      findsOneWidget,
    );
    expect(
      find.descendant(of: box, matching: find.text("BIC INGBNL2A")),
      findsOneWidget,
    );
    // No verdict on the card: its value says what is asked beside it.
    expect(find.text("Doesn't count"), findsNothing);
    expect(find.text("Asked: BIC RABONL2U"), findsOneWidget);
  });

  String buttonLabel(WidgetTester tester) => tester
      .widgetList<Text>(
        find.descendant(
          of: find.byKey(const Key("bottom_bar_primary")),
          matching: find.byType(Text),
        ),
      )
      .map((t) => t.data)
      .join();

  testWidgets("a value the request cannot use: the note, and still only "
      "Add", (tester) async {
    final bank = _card("bank", attributes: [_value("bic", "BIC", "INGBNL2A")]);
    await _pump(
      tester,
      IssuancePermission(
        issuedCredentials: [bank],
        forRequest: testSession(
          missing: [
            testMissing([
              [
                _wanted(
                  "bank",
                  attributes: [
                    Attribute(
                      claimPath: ["bic"],
                      displayName: "BIC",
                      requestedValue: AttributeValue(
                        type: AttributeType.string,
                        string: "RABONL2U",
                      ),
                    ),
                  ],
                ),
              ],
            ]),
          ],
        ),
        onDismiss: () {},
        onGivePermission: () {},
      ),
    );

    expect(find.byKey(const Key("issuance_mismatch")), findsOneWidget);
    expect(buttonLabel(tester), "Add");
    expect(find.text("Try again"), findsNothing);
    expect(find.byKey(const Key("issuance_unknown_issuer")), findsNothing);
  });

  testWidgets("nobody vouches for the issuer: a neutral Add, with the "
      "unknown-issuer text above it and a red badge", (tester) async {
    var granted = 0;
    await _pump(
      tester,
      IssuancePermission(
        issuedCredentials: [
          Credential(
            credentialId: "email",
            hash: "hash-email",
            name: "Card email",
            issuer: testParty("Somebody", verified: false),
            credentialInstanceIds: const {},
            batchInstanceCountsRemaining: const {},
            attributes: const [],
            revoked: false,
            revocationSupported: false,
            issueUrl: null,
          ),
        ],
        onDismiss: () {},
        onGivePermission: () => granted++,
      ),
    );

    expect(buttonLabel(tester), "Add");
    expect(
      tester
          .widget<PillButton>(find.byKey(const Key("bottom_bar_primary")))
          .style,
      PillStyle.neutral,
    );
    final unknown = find.byKey(const Key("issuance_unknown_issuer"));
    expect(tester.widget<Text>(unknown).data, "Issuer not known to Yivi");
    expect(
      tester.getRect(unknown).bottom,
      lessThanOrEqualTo(
        tester.getRect(find.byKey(const Key("bottom_bar_primary"))).top,
      ),
    );
    expect(
      tester
          .widget<RequestorTrustBadge>(
            find.byKey(const Key("issuance_source_badge")),
          )
          .style
          .trust,
      RequestorTrust.unknown,
    );
    // No red wash, no confirmation.
    expect(find.byKey(const Key("issuance_trust_wash")), findsNothing);
    await tester.tap(find.byKey(const Key("bottom_bar_primary")));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(granted, 1);
  });

  testWidgets("an unknown issuer whose card does not count: the mismatch "
      "note wins, the badge stays red", (tester) async {
    final bank = Credential(
      credentialId: "bank",
      hash: "hash-bank",
      name: "Card bank",
      issuer: testParty("Somebody", verified: false),
      credentialInstanceIds: const {},
      batchInstanceCountsRemaining: const {},
      attributes: [_value("bic", "BIC", "INGBNL2A")],
      revoked: false,
      revocationSupported: false,
      issueUrl: null,
    );
    await _pump(
      tester,
      IssuancePermission(
        issuedCredentials: [bank],
        forRequest: testSession(
          missing: [
            testMissing([
              [
                _wanted(
                  "bank",
                  attributes: [
                    Attribute(
                      claimPath: ["bic"],
                      displayName: "BIC",
                      requestedValue: AttributeValue(
                        type: AttributeType.string,
                        string: "RABONL2U",
                      ),
                    ),
                  ],
                ),
              ],
            ]),
          ],
        ),
        onDismiss: () {},
        onGivePermission: () {},
      ),
    );

    expect(find.byKey(const Key("issuance_mismatch")), findsOneWidget);
    expect(find.byKey(const Key("issuance_unknown_issuer")), findsNothing);
    expect(
      tester
          .widget<RequestorTrustBadge>(
            find.byKey(const Key("issuance_source_badge")),
          )
          .style
          .trust,
      RequestorTrust.unknown,
    );
  });

  testWidgets("a card that expires: Valid until as its last row", (
    tester,
  ) async {
    final expiring = Credential(
      credentialId: "email",
      hash: "hash-email",
      name: "Card email",
      issuer: testParty("Gemeente"),
      credentialInstanceIds: const {},
      batchInstanceCountsRemaining: const {},
      attributes: [_value("email", "Email address", "me@example.com")],
      revoked: false,
      revocationSupported: false,
      issueUrl: null,
      expiryDate: DateTime(2031, 8, 2).millisecondsSinceEpoch ~/ 1000,
    );
    await _pump(
      tester,
      IssuancePermission(
        issuedCredentials: [expiring],
        onDismiss: () {},
        onGivePermission: () {},
      ),
    );

    final row = find.byKey(const Key("issuance_valid_until"));
    expect(
      find.descendant(of: row, matching: find.text("Valid until")),
      findsOne,
    );
    expect(
      tester.getRect(row).top,
      greaterThan(tester.getRect(find.text("me@example.com")).bottom),
    );
    // In the values block, not on a tile head.
    expect(
      find.descendant(
        of: find.byKey(const Key("issuance_card_0")),
        matching: row,
      ),
      findsOneWidget,
    );
  });

  testWidgets("a card that does not expire: no Valid until", (tester) async {
    await _pump(
      tester,
      IssuancePermission(
        issuedCredentials: [email],
        onDismiss: () {},
        onGivePermission: () {},
      ),
    );

    expect(find.byKey(const Key("issuance_valid_until")), findsNothing);
  });

  testWidgets("a matching value needs no warning", (tester) async {
    await _pump(
      tester,
      IssuancePermission(
        issuedCredentials: [email],
        forRequest: testSession(
          missing: [
            testMissing([
              [
                _wanted(
                  "email",
                  attributes: [
                    Attribute(
                      claimPath: ["email"],
                      displayName: "Email address",
                      requestedValue: AttributeValue(
                        type: AttributeType.string,
                        string: "me@example.com",
                      ),
                    ),
                  ],
                ),
              ],
            ]),
          ],
        ),
        onDismiss: () {},
        onGivePermission: () {},
      ),
    );

    expect(find.byKey(const Key("issuance_mismatch")), findsNothing);
  });

  testWidgets("a nested session screen reads the request underneath", (
    tester,
  ) async {
    const nestedId = 2;
    await _pump(
      tester,
      const SessionScreen(sessionId: nestedId, hasUnderlyingSession: true),
      overrides: [
        sessionStateProvider(nestedId).overrideWith(
          (ref) => Stream.value(_issuance(nestedId, [email, phone])),
        ),
        underlyingDisclosureProvider(
          nestedId,
        ).overrideWith((ref) => Stream.value(testSession(missing: twoSteps))),
      ],
    );

    expect(find.byType(IssuancePermission), findsOneWidget);
    // It knows the request it is for.
    expect(
      tester
          .widget<IssuancePermission>(find.byType(IssuancePermission))
          .forRequest,
      isNotNull,
    );
  });

  group("SessionRepository.underlyingDisclosure", () {
    late StreamController<Event> events;
    late SessionRepository sessions;

    setUp(() async {
      final overrides = await _env();
      final container = ProviderContainer(overrides: overrides);
      addTearDown(container.dispose);
      events = StreamController<Event>();
      final repo = container.read(irmaRepositoryProvider);
      sessions = SessionRepository(
        eventStream: events.stream,
        dispatch: repo.bridgedDispatch,
        preferences: repo.preferences,
      );
      addTearDown(events.close);
    });

    Future<SessionState?> underlying(int id) =>
        sessions.underlyingDisclosure(id).first;

    void emit(SessionState s) => events.add(SessionStateEvent(sessionState: s));

    test("is the request waiting under the issuance", () async {
      emit(testSession(missing: twoSteps));
      emit(_issuance(2, [email]));
      await Future<void>.delayed(Duration.zero);

      expect((await underlying(2))?.id, testSessionId);
    });

    test("is null for an issuance started on its own", () async {
      emit(_issuance(2, [email]));
      await Future<void>.delayed(Duration.zero);

      expect(await underlying(2), isNull);
    });

    test("ignores a request started after the issuance", () async {
      emit(_issuance(1, [email]));
      emit(
        SessionState(
          id: 2,
          protocol: "irma",
          type: SessionType.disclosure,
          status: SessionStatus.requestPermission,
          requestor: testParty("Later"),
          disclosurePlan: DisclosurePlan(choices: const []),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(await underlying(1), isNull);
    });
  });
}

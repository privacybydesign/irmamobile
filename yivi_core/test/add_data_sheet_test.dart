import "dart:async";

import "package:flutter/cupertino.dart" show CupertinoIcons;
import "package:flutter_i18n/flutter_i18n_delegate.dart";
import "package:flutter_i18n/loaders/file_translation_loader.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_riverpod/misc.dart" show Override;
import "package:flutter_test/flutter_test.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";
import "package:vcmrtd/vcmrtd.dart" show DocumentType;
import "package:yivi_core/routing.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/credential_store.dart";
import "package:yivi_core/src/models/protocol.dart";
import "package:yivi_core/src/models/session.dart";
import "package:yivi_core/src/models/session_state.dart";
import "package:yivi_core/src/models/session_user_interaction.dart";
import "package:yivi_core/src/providers/contact_issuance_provider.dart";
import "package:yivi_core/src/providers/contact_issuer_api_provider.dart";
import "package:yivi_core/src/providers/credential_store_provider.dart";
import "package:yivi_core/src/providers/email_linking_provider.dart";
import "package:yivi_core/src/providers/irma_repository_provider.dart";
import "package:yivi_core/src/providers/preferences_provider.dart";
import "package:yivi_core/src/providers/nested_issuance_host_provider.dart";
import "package:yivi_core/src/providers/nfc_availability_provider.dart";
import "package:yivi_core/src/providers/pane_selection_provider.dart";
import "package:yivi_core/src/providers/resend_wait.dart";
import "package:yivi_core/src/providers/session_launcher.dart";
import "package:yivi_core/src/providers/session_state_provider.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/add_data/add_data_row.dart";
import "package:yivi_core/src/screens/add_data/add_data_sheet.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/document_instruction_screen.dart";
import "package:yivi_core/src/screens/error/session_error_screen.dart";
import "package:yivi_core/src/screens/error/tx_code_lockout_screen.dart";
import "package:yivi_core/src/screens/session/issue_flow/issue_sheet.dart";
import "package:yivi_core/src/theme/theme.dart";
import "package:yivi_core/src/widgets/buttons/close_button.dart";
import "package:yivi_core/src/widgets/buttons/pill_buttons.dart";
import "package:yivi_core/src/widgets/credential_card/credential_type_thumbnail.dart";
import "package:yivi_core/src/widgets/feedback/spinner.dart";
import "package:yivi_core/src/widgets/input/search_input.dart";
import "package:yivi_core/src/widgets/input/unfocus_on_tap_outside.dart";
import "package:yivi_core/src/widgets/layout/legacy_material_bridge.dart";
import "package:yivi_core/src/widgets/sheet/sheet.dart";
import "package:yivi_core/src/widgets/sheet/sheet_layout.dart";
import "package:yivi_core/src/widgets/surfaces/party_avatar.dart";

import "helpers/credential_factory.dart";
import "support/onboarding_v2_harness.dart";
import "support/pump_translated.dart";
import "support/session_harness.dart";

TrustedParty _party(String name) =>
    TrustedParty(id: name, name: name, url: null, parent: null, verified: true);

CredentialStoreItem _item(
  String credentialId,
  String name, {
  String? issueURL,
  String issuer = "Issuer",
}) => CredentialStoreItem(
  credential: CredentialDescriptor(
    credentialId: credentialId,
    name: name,
    issuer: _party(issuer),
    category: "Personal",
    attributes: const [],
    issueURL: issueURL,
  ),
  faq: Faq(
    intro: "intro",
    purpose: "purpose",
    content: "content",
    howTo: "howto",
  ),
);

final _personal = _item(
  "pbdf.gemeente.personalData",
  "Personal data",
  issueURL: "https://mijn.overheid.example/issue",
  issuer: "Your Municipality",
);

// An NFC-requiring credential (passport), Yivi's own (email) and one issued
// on a website (personal data), in one category.
final _store = [
  CredentialStoreCategory(
    category: "Personal",
    items: [
      _item(
        "pbdf.pbdf.passport",
        "Passport",
        issueURL: "https://passport-issuer.example/issue",
      ),
      _item(
        "pbdf.sidn-pbdf.email",
        "Email",
        issueURL: "https://email-issuer.example/issue",
        issuer: "Yivi",
      ),
      _personal,
    ],
  ),
];

class _Wallet extends CredentialOrderController {
  final List<Credential> cards;
  _Wallet(this.cards);

  @override
  Future<List<Credential>> build() async => cards;
}

class _Calls {
  final obtained = <String>[];
  final bridge = RecordingBridge();
  late final IrmaRepository repo;
  late final RecordingBrowser browser;

  Iterable<SessionUserInteractionEvent> get interactions =>
      bridge.dispatched.whereType<SessionUserInteractionEvent>();
}

const _nestedId = 99;

/// The Data tab, stood in for by a page with a "+" that opens the sheet,
/// which is opened.
Future<_Calls> _pump(
  WidgetTester tester, {
  bool? nfcAvailable = true,
  List<CredentialStoreCategory>? store,
  List<Credential> wallet = const [],
  Map<int, Stream<SessionState>> nested = const {},
  List<Override> overrides = const [],
  bool settle = true,
  Size size = const Size(390, 844),
  bool open = true,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final calls = _Calls();
  final repo = (await tester.runAsync(
    () async => IrmaRepository(
      client: calls.bridge,
      preferences: await freshPreferences(),
    ),
  ))!;
  addTearDown(() => tester.runAsync(repo.close));
  calls.repo = repo;
  calls.browser = RecordingBrowser(repo.sessions);
  final router = GoRouter(
    routes: [
      // The session screen, stood in for.
      GoRoute(
        path: "/session",
        builder: (_, state) => Scaffold(
          body: Text("session ${state.uri.queryParameters["session_id"]}"),
        ),
      ),
      GoRoute(
        path: "/",
        builder: (context, _) => Scaffold(
          body: Center(
            child: Consumer(
              builder: (context, ref, _) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    key: const Key("open_add_data"),
                    onPressed: () => showAddDataSheet(context),
                    child: const Text("+"),
                  ),
                  // "Get again" on a card's page.
                  TextButton(
                    key: const Key("obtain_again"),
                    onPressed: () => obtainAgain(
                      context,
                      card: Credential(
                        credentialId: _personal.credential.credentialId,
                        hash: "personal",
                        name: _personal.credential.name,
                        issuer: _personal.credential.issuer,
                        credentialInstanceIds: const {},
                        batchInstanceCountsRemaining: const {},
                        attributes: const [],
                        revoked: false,
                        revocationSupported: false,
                        issueUrl: _personal.credential.issueURL,
                      ),
                    ),
                    child: const Text("again"),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );
  await pumpTranslated(
    tester,
    ProviderScope(
      overrides: [
        groupedCredentialStoreProvider.overrideWith(
          (ref) => Stream.value(store ?? _store),
        ),
        nfcAvailableProvider.overrideWith(
          (ref) => nfcAvailable == null
              // Never completes: the check stays loading.
              ? Completer<bool>().future
              : Future.value(nfcAvailable),
        ),
        credentialOrderControllerProvider.overrideWith(() => _Wallet(wallet)),
        irmaRepositoryProvider.overrideWithValue(repo),
        preferencesProvider.overrideWithValue(repo.preferences),
        browserProvider.overrideWithValue(calls.browser),
        routerProvider.overrideWithValue(router),
        for (final MapEntry(key: id, value: states) in nested.entries)
          sessionStateProvider(id).overrideWith((ref) => states),
        ...overrides,
        // Where "Add" sends the user, recorded instead of opened.
        issuerOpenerProvider.overrideWithValue(
          (d) async => calls.obtained.add(d.credentialId),
        ),
      ],
      child: YiviTheme(
        builder: (_) => MaterialApp.router(
          routerConfig: router,
          // As the app: a tap outside a text field puts the keyboard away.
          builder: (context, child) => UnfocusOnTapOutside(
            child: LegacyMaterialBridge(
              child: child ?? const SizedBox.shrink(),
            ),
          ),
          localizationsDelegates: [
            FlutterI18nDelegate(
              translationLoader: FileTranslationLoader(
                basePath: "assets/locales",
                forcedLocale: const Locale("en", "US"),
              ),
            ),
            ...GlobalMaterialLocalizations.delegates,
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (!open) return calls;
  await tester.tap(find.byKey(const Key("open_add_data")));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await _pumpFor(tester);
  }
  return calls;
}

final _sheet = find.byKey(const Key("add_data_sheet"));

Finder _row(String credentialId) => find.byWidgetPredicate(
  (w) => w is AddDataRow && w.item.credential.credentialId == credentialId,
);

const _nfcHint =
    "Requires NFC, which this device does not support. This credential cannot be loaded.";

Future<void> _pumpFor(
  WidgetTester tester, [
  Duration duration = const Duration(seconds: 1),
]) async {
  for (
    var t = Duration.zero;
    t < duration;
    t += const Duration(milliseconds: 50)
  ) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The bar's back button, to tell what sits in the bar sideways.
Rect _barBack(WidgetTester tester) =>
    tester.getRect(find.bySemanticsLabel("Go back").last);

void main() {
  _closingInADocument();
  group("the list", () {
    testWidgets("is a sheet: its title, a search field and the groups", (
      tester,
    ) async {
      await _pump(tester);
      expect(_sheet, findsOneWidget);
      expect(find.text("Adding data"), findsOneWidget);
      // The field is a button until tapped: no text field yet.
      expect(find.byKey(const Key("add_data_search")), findsOneWidget);
      expect(find.byType(SearchInput), findsNothing);
      // Each type as its card, not a round logo.
      expect(
        find.descendant(
          of: _row("pbdf.pbdf.passport"),
          matching: find.byType(CredentialTypeThumbnail),
        ),
        findsOneWidget,
      );
      expect(_row("pbdf.pbdf.passport"), findsOneWidget);
      expect(_row("pbdf.sidn-pbdf.email"), findsOneWidget);
    });

    testWidgets("the search: in the bar to type in, the list filtered", (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.byKey(const Key("add_data_search")));
      await tester.pumpAndSettle();
      final field = find.descendant(
        of: find.byKey(const Key("add_data_search_bar")),
        matching: find.byType(EditableText),
      );
      expect(field, findsOneWidget);
      await tester.enterText(field, "pass");
      await tester.pumpAndSettle();
      expect(_row("pbdf.pbdf.passport"), findsOneWidget);
      expect(_row("pbdf.sidn-pbdf.email"), findsNothing);

      await tester.enterText(field, "nothing like it");
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("add_data_no_results")), findsOneWidget);
    });

    testWidgets("scrolled away, the field leaves no button in the bar", (
      tester,
    ) async {
      await _pump(
        tester,
        store: [
          CredentialStoreCategory(
            category: "Personal",
            items: [
              for (var i = 0; i < 40; i++)
                _item("irma-demo.x.card$i", "Card $i"),
            ],
          ),
        ],
      );
      await tester.drag(_row("irma-demo.x.card3"), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key("glass_sheet")),
          matching: find.byIcon(CupertinoIcons.search),
        ),
        findsNothing,
      );
    });

    testWidgets("a long list builds only the rows on screen", (tester) async {
      await _pump(
        tester,
        store: [
          CredentialStoreCategory(
            category: "Personal",
            items: [
              for (var i = 0; i < 200; i++)
                _item(
                  "irma-demo.x.card$i",
                  "Card ${i.toString().padLeft(3, "0")}",
                ),
            ],
          ),
        ],
      );
      final built = find.byType(AddDataRow).evaluate().length;
      expect(built, greaterThan(0));
      expect(built, lessThan(40));
      // The last one comes when it scrolls into view.
      expect(_row("irma-demo.x.card199"), findsNothing);
      await tester.scrollUntilVisible(
        _row("irma-demo.x.card199"),
        600,
        // The list's own, not a sideways one inside a row.
        scrollable: find
            .descendant(
              of: _sheet,
              matching: find.byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              ),
            )
            .first,
      );
      expect(_row("irma-demo.x.card199"), findsOneWidget);
    });

    testWidgets("a bitmap logo on the card is decoded at its size", (
      tester,
    ) async {
      // A 1x1 PNG.
      const png =
          "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==";
      await _pump(
        tester,
        store: [
          CredentialStoreCategory(
            category: "Personal",
            items: [
              CredentialStoreItem(
                credential: CredentialDescriptor(
                  credentialId: "irma-demo.x.logo",
                  name: "With a logo",
                  issuer: _party("Issuer"),
                  category: "Personal",
                  image: LogoImage(base64: png, mimeType: "image/png"),
                  attributes: const [],
                  issueURL: null,
                ),
                faq: Faq(intro: "", purpose: "", content: "", howTo: ""),
              ),
            ],
          ),
        ],
      );
      final image = tester.widget<Image>(
        find.descendant(
          of: _row("irma-demo.x.logo"),
          matching: find.byType(Image),
        ),
      );
      expect(image.image, isA<ResizeImage>());
      expect((image.image as ResizeImage).width, 25);
    });

    testWidgets("a type already in the app says so", (tester) async {
      await _pump(
        tester,
        wallet: [
          testCredential(
            type: "pbdf.sidn-pbdf.email",
            hash: "mine",
            name: "Email",
          ),
        ],
      );
      // A check on the card, and said to screen readers.
      expect(
        find.byKey(const Key("pbdf.sidn-pbdf.email_owned_check")),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key("pbdf.pbdf.passport_owned_check")),
        findsNothing,
      );
      expect(
        tester.getSemantics(_row("pbdf.sidn-pbdf.email")).label,
        contains("In your app"),
      );
    });

    testWidgets("staging and demo credentials under their own headers", (
      tester,
    ) async {
      await _pump(
        tester,
        store: [
          ..._store,
          CredentialStoreCategory(
            category: "",
            items: [_item("pbdf-staging.sidn-pbdf.email", "Email")],
            source: CredentialStoreSource.staging,
          ),
          CredentialStoreCategory(
            category: "",
            items: [_item("irma-demo.gemeente.address", "Address")],
            source: CredentialStoreSource.demo,
          ),
        ],
      );
      expect(find.text("Staging (test environment)"), findsOneWidget);
      expect(find.text("Demo (example data)"), findsOneWidget);
    });
  });

  testWidgets("a document: its issuer as its subtitle, no word of NFC", (
    tester,
  ) async {
    await _pump(tester);
    expect(
      tester
          .widget<Text>(find.byKey(const Key("pbdf.pbdf.passport_subtitle")))
          .data,
      "Issuer",
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key("pbdf.sidn-pbdf.email_subtitle")))
          .data,
      isNot(contains("NFC")),
    );
  });

  group("NFC", () {
    testWidgets("without NFC a document is greyed out, with the reason", (
      tester,
    ) async {
      await _pump(tester, nfcAvailable: false);
      final passport = tester.widget<AddDataRow>(_row("pbdf.pbdf.passport"));
      expect(passport.nfcBlocked, isTrue);
      expect(
        find.descendant(
          of: _row("pbdf.pbdf.passport"),
          matching: find.text(_nfcHint),
        ),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(_row("pbdf.pbdf.passport")).label,
        contains(_nfcHint),
      );
      expect(
        tester.widget<AddDataRow>(_row("pbdf.sidn-pbdf.email")).nfcBlocked,
        isFalse,
      );

      // A tap explains instead of opening the details.
      await tester.tap(find.byKey(const Key("pbdf.pbdf.passport_tile")));
      await tester.pumpAndSettle();
      expect(find.text("NFC not supported"), findsOneWidget);
      expect(
        find.byKey(const ValueKey(("issue_sheet_progress", 1, 3))),
        findsNothing,
      );
    });

    testWidgets("enabled with NFC, and while the check is loading", (
      tester,
    ) async {
      await _pump(tester, nfcAvailable: null, settle: false);
      expect(
        tester.widget<AddDataRow>(_row("pbdf.pbdf.passport")).nfcBlocked,
        isFalse,
      );
    });
  });

  group("adding in the sheet", () {
    final personalCard = testCredential(
      type: "pbdf.gemeente.personalData",
      hash: "issued-personal",
      name: "Personal data",
      issuerName: "Your Municipality",
    );
    SessionState issuance(SessionStatus status) => SessionState(
      id: _nestedId,
      protocol: "irma",
      type: SessionType.issuance,
      status: status,
      requestor: _party("Your Municipality"),
      offeredCredentials: [personalCard],
    );

    testWidgets("the rows of the details open their pages, back returns; "
        "the issuer's card opens the issuer's page", (tester) async {
      await _pump(tester);
      await tester.tap(
        find.byKey(const Key("pbdf.gemeente.personalData_tile")),
      );
      await tester.pumpAndSettle();
      for (final (row, page, text) in [
        ("add_data_details_whatFor", "details_info_page_whatFor", "purpose"),
        ("add_data_details_how", "details_info_page_how", "howto"),
      ]) {
        await tester.tap(find.byKey(Key(row)));
        await tester.pumpAndSettle();
        expect(find.byKey(Key(page)), findsOneWidget);
        expect(find.text(text), findsOneWidget);
        await tester.tap(find.bySemanticsLabel("Go back").last);
        await tester.pumpAndSettle();
        expect(find.byKey(Key(page)), findsNothing);
        expect(find.byKey(const Key("add_data_you_get")), findsOneWidget);
      }
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key("add_data_details_issuer")),
          matching: find.byKey(const Key("session_requestor_info")),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("details_issuer_page")), findsOneWidget);
    });

    testWidgets("a row opens its details as a subpage, the card as the tag", (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(
        find.byKey(const Key("pbdf.gemeente.personalData_tile")),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey(("issue_sheet_progress", 1, 3))),
        findsOneWidget,
      );
      // The card's name is the bar's title; no tag, no line saying which
      // card of a set it is.
      expect(find.text("Personal data"), findsWidgets);
      expect(find.byKey(const Key("add_details_card_of_set")), findsNothing);
      // Step 1 is what you get: the title, the issuer, the card's fields.
      expect(find.text("Add Personal data"), findsWidgets);
      expect(find.byKey(const Key("add_data_details_issuer")), findsOneWidget);
      expect(find.byKey(const Key("add_data_you_get")), findsOneWidget);
      // Not during a request: no note about sharing only what is asked.
      expect(find.textContaining("you will only share"), findsNothing);
      // Issued on a website: no note about it on the details (the next
      // page says where it goes); the way on is the button at the bottom.
      expect(find.byKey(const Key("sheet_external_note")), findsNothing);
      expect(
        find.descendant(
          of: find.byType(SheetBottomBar),
          matching: find.byKey(const Key("sheet_go_button")),
        ),
        findsOneWidget,
      );

      // Back returns to the list, and closing never asked.
      await tester.tap(find.bySemanticsLabel("Go back"));
      await tester.pumpAndSettle();
      expect(_row("pbdf.pbdf.passport"), findsOneWidget);
      expect(
        find.byKey(const ValueKey(("issue_sheet_progress", 1, 3))),
        findsNothing,
      );
    });

    /// The sheet on the personal data's details, its website opened.
    Future<(_Calls, StreamController<SessionState>)> openWebsite(
      WidgetTester tester, {
      List<Credential> wallet = const [],
      Size size = const Size(390, 844),
    }) async {
      final nested = StreamController<SessionState>();
      addTearDown(() => unawaited(nested.close()));
      final calls = await _pump(
        tester,
        nested: {_nestedId: nested.stream},
        wallet: wallet,
        size: size,
      );
      await tester.tap(
        find.byKey(const Key("pbdf.gemeente.personalData_tile")),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("sheet_go_button")));
      await tester.pumpAndSettle();
      // Step 2 says where adding goes; its way on opens the website.
      await tester.tap(find.byKey(const Key("sheet_open_website")));
      await tester.pumpAndSettle();
      return (calls, nested);
    }

    /// The issuer's pointer as the user comes back: the session starts and
    /// goes to the sheet waiting for it (no request waits).
    void comeBack(WidgetTester tester) {
      final host = ProviderScope.containerOf(
        tester.element(_sheet),
      ).read(nestedIssuanceHostProvider);
      expect(host, isNotNull);
      expect(host!.underlyingSessionId, isNull);
      expect(
        hostForNewSession(host, hasUnderlying: false, isActive: (_) => false),
        host,
      );
      host.attach(_nestedId);
    }

    Future<(_Calls, StreamController<SessionState>)> toSuccess(
      WidgetTester tester, {
      List<Credential> wallet = const [],
      Size size = const Size(390, 844),
    }) async {
      final (calls, nested) = await openWebsite(
        tester,
        wallet: wallet,
        size: size,
      );
      comeBack(tester);
      nested.add(issuance(SessionStatus.requestPermission));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("sheet_issue_add")));
      await tester.pump();
      nested.add(issuance(SessionStatus.success));
      await tester.pumpAndSettle();
      return (calls, nested);
    }

    for (final (name, size, inBar) in [
      ("upright", const Size(390, 844), false),
      // Sideways the way on is in the bar, as on a tablet.
      ("sideways", const Size(874, 402), true),
      ("on a tablet", const Size(820, 1180), true),
    ]) {
      testWidgets("$name: Add first shows where adding goes, step 2; its way "
          "on opens the website", (tester) async {
        final calls = await _pump(tester, size: size);
        await tester.tap(
          find.byKey(const Key("pbdf.gemeente.personalData_tile")),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key("sheet_go_button")));
        await tester.pumpAndSettle();
        // Nothing opened yet: the page says where adding goes.
        expect(calls.obtained, isEmpty);
        expect(find.byKey(const Key("sheet_website_heading")), findsOneWidget);
        expect(find.byKey(const Key("sheet_website_host")), findsOneWidget);
        expect(
          find.byKey(const ValueKey(("issue_sheet_progress", 2, 3))),
          findsOneWidget,
        );
        final open = tester.getRect(
          find.byKey(const Key("sheet_open_website")),
        );
        // At the bottom upright; in the bar sideways (with the back button)
        // and on a tablet (with the title).
        final bar = size.width > size.height
            ? _barBack(tester)
            : tester.getRect(find.byKey(const Key("glass_sheet_title")).last);
        if (inBar) {
          expect(open.center.dy, closeTo(bar.center.dy, 2));
        } else {
          expect(open.top, greaterThan(size.height - 120));
          expect(open.left, lessThan(size.width / 2));
        }
        await tester.tap(find.byKey(const Key("sheet_open_website")));
        await tester.pumpAndSettle();
        expect(calls.obtained, ["pbdf.gemeente.personalData"]);
        // Back without the card: not done on the website yet, and on there.
        expect(find.text("Not done on the website yet?"), findsOneWidget);
        expect(find.text("Continue on the website"), findsOneWidget);
      });
    }

    testWidgets("back from the website page, before it opened: the details, "
        "without asking", (tester) async {
      await _pump(tester);
      await tester.tap(
        find.byKey(const Key("pbdf.gemeente.personalData_tile")),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("sheet_go_button")));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel("Go back").last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("sheet_stop_dialog")), findsNothing);
      expect(find.byKey(const Key("sheet_website_heading")), findsNothing);
      expect(
        find.byKey(const ValueKey(("issue_sheet_progress", 1, 3))),
        findsOneWidget,
      );
    });

    testWidgets("after Add the offer stays as it was until Success: no "
        "loading in its place, and a second tap adds nothing", (tester) async {
      final (calls, nested) = await openWebsite(tester);
      comeBack(tester);
      nested.add(issuance(SessionStatus.requestPermission));
      await tester.pumpAndSettle();
      final add = find.byKey(const Key("sheet_issue_add"));
      final before = calls.interactions.length;
      await tester.tap(add);
      // irmago is adding the card: the page does not change.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(find.byKey(const Key("issuance_heading")), findsOneWidget);
        expect(add, findsOneWidget);
        expect(
          find.descendant(of: _sheet, matching: find.byType(Spinner)),
          findsNothing,
        );
      }
      await tester.tap(add);
      await tester.pump();
      expect(calls.interactions.length, before + 1);

      nested.add(issuance(SessionStatus.success));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("sheet_added_text")), findsOneWidget);
    });

    testWidgets("scrolled, the issuer sticks in a row under the bar", (
      tester,
    ) async {
      // Low enough that the offer scrolls.
      final (_, nested) = await openWebsite(tester, size: const Size(390, 380));
      comeBack(tester);
      nested.add(issuance(SessionStatus.requestPermission));
      await tester.pumpAndSettle();
      final row = find.byKey(const Key("glass_sheet_under_bar"));
      expect(row, findsNothing);

      final heading = find.byKey(const Key("issuance_heading"));
      final scrollable = find
          .ancestor(of: heading, matching: find.byType(Scrollable))
          .first;
      final position = tester.state<ScrollableState>(scrollable).position;
      expect(position.maxScrollExtent, greaterThan(0));
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(row, findsOneWidget);
      expect(
        find.descendant(
          of: row,
          matching: find.byKey(const Key("requestor_compact_bar")),
        ),
        findsOneWidget,
      );
      // It hangs under the bar, over the content: the heading stays where
      // the scroll put it.
      final bar = tester.getRect(find.byKey(const Key("glass_sheet_title")));
      expect(tester.getRect(row).top, greaterThan(bar.bottom));

      position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(row, findsNothing);
    });

    testWidgets("the issuer's page comes in as a page of the sheet, the "
        "issuer's logo growing into it as a hero, and goes back with it", (
      tester,
    ) async {
      final (_, nested) = await openWebsite(tester);
      comeBack(tester);
      nested.add(issuance(SessionStatus.requestPermission));
      await tester.pumpAndSettle();
      final card = find.descendant(
        of: _sheet,
        matching: find.byKey(const Key("session_requestor_info")),
      );
      final small = _logoWidths(tester).single;
      await tester.tap(card);
      // Half way: the logo is between the card's size and the page's.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(SheetPages.slideDuration ~/ 2);
      expect(
        _logoWidths(tester),
        contains(allOf(greaterThan(small), lessThan(84))),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("issuer_trust_page")), findsOneWidget);
      // Inside the sheet: not a page of the app over it.
      expect(
        find.descendant(
          of: _sheet,
          matching: find.byKey(const Key("issuer_trust_page")),
        ),
        findsOneWidget,
      );
      expect(_logoWidths(tester), [84]);

      // Back: the logo shrinks into the card again.
      await tester.tap(find.bySemanticsLabel("Go back").last);
      await tester.pump();
      await tester.pump(SheetPages.slideDuration ~/ 2);
      expect(
        _logoWidths(tester),
        contains(allOf(greaterThan(small), lessThan(84))),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("issuer_trust_page")), findsNothing);
      expect(_logoWidths(tester), [small]);
    });

    testWidgets("a swipe back on the issuer's details goes back to the "
        "offer, not the step before it, the logo following the finger", (
      tester,
    ) async {
      final (_, nested) = await openWebsite(tester);
      comeBack(tester);
      nested.add(issuance(SessionStatus.requestPermission));
      await tester.pumpAndSettle();
      final small = _logoWidths(tester).single;
      await tester.tap(
        find.descendant(
          of: _sheet,
          matching: find.byKey(const Key("session_requestor_info")),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("issuer_trust_page")), findsOneWidget);

      final sheet = tester.getRect(find.byKey(const Key("glass_sheet")));
      final swipe = await tester.startGesture(
        Offset(sheet.left + 20, sheet.center.dy),
      );
      for (var i = 0; i < 10; i++) {
        await swipe.moveBy(Offset(sheet.width * 0.04, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      // Held part of the way: the logo is part of the way back too.
      expect(
        _logoWidths(tester),
        contains(allOf(greaterThan(small), lessThan(84))),
      );
      for (var i = 0; i < 5; i++) {
        await swipe.moveBy(Offset(sheet.width * 0.04, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await swipe.up();
      await tester.pumpAndSettle();

      expect(find.byKey(const Key("issuer_trust_page")), findsNothing);
      expect(find.byKey(const Key("issuance_heading")), findsOneWidget);
      expect(find.byKey(const Key("sheet_issue_add")), findsOneWidget);
      expect(_logoWidths(tester), [small]);
    });

    testWidgets("Success says so in the bar", (tester) async {
      await toSuccess(tester);
      expect(
        tester
            .widget<Text>(find.byKey(const Key("glass_sheet_title")).last)
            .data,
        "Success",
      );
    });

    testWidgets("Success comes in as a page of its own, from the right", (
      tester,
    ) async {
      final (_, nested) = await openWebsite(tester);
      comeBack(tester);
      nested.add(issuance(SessionStatus.requestPermission));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("sheet_issue_add")));
      await tester.pump();
      nested.add(issuance(SessionStatus.success));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      // A new page's first frame is hidden while its heroes are measured.
      await tester.pump(const Duration(milliseconds: 16));
      // Half way: the offer goes out to the left as Success comes in.
      final added = tester.getRect(find.byKey(const Key("sheet_added_text")));
      expect(added.left, greaterThan(40));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(const Key("sheet_added_text"))).left,
        lessThan(added.left),
      );
    });

    testWidgets("the website opens; the issuance comes back as step 3", (
      tester,
    ) async {
      final (calls, nested) = await openWebsite(tester);
      expect(calls.obtained, ["pbdf.gemeente.personalData"]);
      expect(
        find.byKey(const ValueKey(("issue_sheet_progress", 2, 3))),
        findsOneWidget,
      );
      // No request waits under Add data: no note that it waits.
      expect(find.byKey(const Key("sheet_opened_note")), findsNothing);
      expect(find.text("Not done on the website yet?"), findsOneWidget);
      expect(find.byKey(const Key("sheet_external_note")), findsNothing);

      comeBack(tester);
      nested.add(issuance(SessionStatus.requestPermission));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey(("issue_sheet_progress", 3, 3))),
        findsOneWidget,
      );
      expect(find.text("You get a card from"), findsOneWidget);
      await tester.tap(find.byKey(const Key("sheet_issue_add")));
      await tester.pump();
      final granted = calls.interactions.last;
      expect(
        (granted.sessionId, granted.type),
        (_nestedId, UserInteractionType.permission),
      );
    });

    testWidgets("Success: Add more and Close, nothing waits any more", (
      tester,
    ) async {
      await toSuccess(tester);
      expect(find.text("Close"), findsWidgets);
      // "Success" is the page's heading (and names the page in the bar).
      expect(find.text("Success"), findsWidgets);
      expect(
        find.text("Personal data has been added to Yivi."),
        findsOneWidget,
      );
      expect(find.byKey(const Key("sheet_add_more")), findsOneWidget);
      expect(find.byKey(const Key("sheet_done")), findsOneWidget);
      expect(
        ProviderScope.containerOf(
          tester.element(_sheet),
        ).read(nestedIssuanceHostProvider),
        isNull,
      );
    });

    testWidgets("Add more goes back to the list, which says what was added", (
      tester,
    ) async {
      await toSuccess(tester);
      await tester.tap(find.byKey(const Key("sheet_add_more")));
      await tester.pumpAndSettle();
      expect(_row("pbdf.pbdf.passport"), findsOneWidget);
      expect(
        find.text("Personal data added. Add something else?"),
        findsOneWidget,
      );
      // Closing now does not ask.
      await tester.tap(find.bySemanticsLabel("Close"));
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
    });

    testWidgets("Done closes the sheet", (tester) async {
      await toSuccess(tester);
      await tester.tap(find.byKey(const Key("sheet_done")));
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
    });

    testWidgets("tablet: Done opens the new card in the detail pane", (
      tester,
    ) async {
      await toSuccess(
        tester,
        wallet: [personalCard],
        size: const Size(1180, 820),
      );
      await tester.tap(find.byKey(const Key("sheet_done")));
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
      expect(
        ProviderScope.containerOf(
          tester.element(find.byKey(const Key("open_add_data"))),
        ).read(selectedCardProvider),
        personalCard.hash,
      );
    });

    testWidgets("on a phone held upright the close button is at the top "
        "right on the list and on every page of adding", (tester) async {
      await _pump(tester);
      final close = tester.getRect(find.byType(YiviCloseButton));
      final title = tester.getRect(
        find.byKey(const Key("glass_sheet_title")).last,
      );
      expect(close.left, greaterThan(title.right));
      await tester.tap(
        find.byKey(const Key("pbdf.gemeente.personalData_tile")),
      );
      await tester.pumpAndSettle();
      // Back at the left, the close button still at the right.
      expect(find.bySemanticsLabel("Go back"), findsWidgets);
      final onDetails = find.byType(YiviCloseButton).hitTestable();
      expect(onDetails, findsOneWidget);
      expect(
        tester.getRect(onDetails).left,
        greaterThan(
          tester.getRect(find.byKey(const Key("glass_sheet_title")).last).right,
        ),
      );
    });

    testWidgets("closing asks once adding has started, not before", (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(
        find.byKey(const Key("pbdf.gemeente.personalData_tile")),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("sheet_go_button")));
      await tester.pumpAndSettle();

      // The close button stays at the top right, and asks; so does a drag
      // down on the header.
      await tester.tap(find.byType(YiviCloseButton).hitTestable());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("sheet_stop_dialog")), findsOneWidget);
      await tester.tap(find.byKey(const Key("sheet_stop_keep")));
      await tester.pumpAndSettle();
      expect(_sheet, findsOneWidget);
      final g = await tester.startGesture(
        tester.getCenter(find.byKey(const Key("glass_sheet_title")).last),
      );
      for (var i = 0; i < 10; i++) {
        await g.moveBy(const Offset(0, 50));
        await tester.pump();
      }
      await g.up();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("sheet_stop_dialog")), findsOneWidget);
      expect(
        find.text("What you entered so far is lost and nothing is added."),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key("sheet_stop_confirm")));
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
    });

    group("the card in the bar", () {
      /// How visible the card in the bar of [page] is; null without one.
      double? cardInBar(WidgetTester tester, Finder page) {
        final card = find.descendant(
          of: page,
          matching: find.byKey(const Key("sheet_card_title")),
        );
        if (card.evaluate().isEmpty) return null;
        return tester
            .widget<AnimatedOpacity>(
              find
                  .ancestor(of: card, matching: find.byType(AnimatedOpacity))
                  .first,
            )
            .opacity;
      }

      Finder top(String key) => find.byKey(Key(key));

      testWidgets("step 1: not at rest; once the title has scrolled away", (
        tester,
      ) async {
        await _pump(tester, size: const Size(390, 600));
        await tester.tap(
          find.byKey(const Key("pbdf.gemeente.personalData_tile")),
        );
        await tester.pumpAndSettle();
        final page = find.ancestor(
          of: find.byKey(const Key("add_data_you_get")),
          matching: find.byType(SheetPage),
        );
        expect(cardInBar(tester, page), 0);
        await tester.drag(
          find.byKey(const Key("add_data_you_get")),
          const Offset(0, -150),
        );
        await tester.pumpAndSettle();
        expect(cardInBar(tester, page), 1);
      });

      testWidgets("a page behind step 1: from the start", (tester) async {
        await _pump(tester);
        await tester.tap(
          find.byKey(const Key("pbdf.gemeente.personalData_tile")),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key("add_data_details_how")));
        await tester.pumpAndSettle();
        expect(cardInBar(tester, top("details_info_page_how")), 1);
      });

      testWidgets("the question whether to add it: once the card's head has "
          "scrolled away", (tester) async {
        final (_, nested) = await openWebsite(tester);
        comeBack(tester);
        // A card with values, so the question scrolls.
        nested.add(
          SessionState(
            id: _nestedId,
            protocol: "irma",
            type: SessionType.issuance,
            status: SessionStatus.requestPermission,
            requestor: _party("Your Municipality"),
            offeredCredentials: [
              testCredential(
                type: "pbdf.gemeente.personalData",
                hash: "issued-personal",
                name: "Personal data",
                issuerName: "Your Municipality",
                attributes: [
                  for (var i = 0; i < 20; i++) stringAttr("Field $i", "v$i"),
                ],
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        final page = find.ancestor(
          of: find.byKey(const Key("issuance_card_0")),
          matching: find.byType(SheetPage),
        );
        expect(cardInBar(tester, page), 0);
        await tester.drag(
          find.byKey(const Key("issuance_heading")),
          const Offset(0, -500),
        );
        await tester.pumpAndSettle();

        expect(cardInBar(tester, page), 1);
        expect(
          find.descendant(
            of: find.byKey(const Key("sheet_card_title")),
            matching: find.text("Personal data"),
          ),
          findsOneWidget,
        );
        // The issuer stays in its row under the bar; the card is in the bar
        // above it, not on it.
        final row = find.byKey(const Key("glass_sheet_under_bar"));
        expect(row, findsOneWidget);
        expect(
          tester.getRect(find.byKey(const Key("sheet_card_title"))).bottom,
          lessThanOrEqualTo(tester.getRect(row).top + 1),
        );
      });
    });

    group("OpenID4VCI in the sheet", () {
      SessionState openId(
        SessionStatus status, {
        PreAuthorizationCodeTransactionCodeParameters? txCode,
        int? attempts,
        String? authUrl,
      }) => SessionState(
        id: _nestedId,
        protocol: "openid4vci",
        type: SessionType.issuance,
        status: status,
        requestor: _party("Your Municipality"),
        offeredCredentialTypes: [_personal.credential],
        transactionCodeParameters: txCode,
        remainingTxCodeAttempts: attempts,
        authorizationRequestUrl: authUrl,
      );
      final txCode = PreAuthorizationCodeTransactionCodeParameters(
        inputMode: "numeric",
        length: 4,
      );

      /// The session in the sheet, at [state].
      Future<(_Calls, StreamController<SessionState>)> start(
        WidgetTester tester,
        SessionState state,
      ) async {
        final (calls, nested) = await openWebsite(tester);
        comeBack(tester);
        nested.add(state);
        await _pumpFor(tester);
        return (calls, nested);
      }

      Iterable<SessionUserInteractionEvent> ofType(
        _Calls calls,
        UserInteractionType type,
      ) => calls.interactions.where(
        (e) => e.sessionId == _nestedId && e.type == type,
      );

      testWidgets("without a transaction code: granted once, a spinner", (
        tester,
      ) async {
        final (calls, nested) = await start(
          tester,
          openId(SessionStatus.requestPreAuthorizedCode),
        );
        expect(
          ofType(calls, UserInteractionType.preAuthorizedCode),
          hasLength(1),
        );
        expect(
          ofType(
            calls,
            UserInteractionType.preAuthorizedCode,
          ).single.payload?["transaction_code"],
          isNull,
        );
        expect(find.byType(Spinner), findsOneWidget);
        // The same state again grants nothing more.
        nested.add(openId(SessionStatus.requestPreAuthorizedCode));
        await _pumpFor(tester);
        expect(
          ofType(calls, UserInteractionType.preAuthorizedCode),
          hasLength(1),
        );
      });

      testWidgets("with a transaction code: its page; Continue sends the "
          "code; back declines", (tester) async {
        final (calls, _) = await start(
          tester,
          openId(SessionStatus.requestPreAuthorizedCode, txCode: txCode),
        );
        expect(
          find.byKey(const Key("sheet_openid4vci_tx_code")),
          findsOneWidget,
        );
        expect(ofType(calls, UserInteractionType.preAuthorizedCode), isEmpty);
        await tester.enterText(
          find.byKey(const Key("openid4vci_tx_code_input_field")),
          "1234",
        );
        await _pumpFor(tester);
        final sent = ofType(calls, UserInteractionType.preAuthorizedCode);
        expect(sent.last.payload?["transaction_code"], "1234");
        expect(ofType(calls, UserInteractionType.dismiss), isEmpty);
        await tester.tap(find.bySemanticsLabel("Go back").last);
        await _pumpFor(tester);
        expect(ofType(calls, UserInteractionType.dismiss), hasLength(1));
      });

      testWidgets("an authorization code: the website page with its host; "
          "open logs in; back declines", (tester) async {
        final (calls, _) = await start(
          tester,
          openId(
            SessionStatus.requestAuthorizationCode,
            authUrl: "https://login.issuer.example/authorize",
          ),
        );
        expect(
          find.byKey(const Key("sheet_openid4vci_authcode")),
          findsOneWidget,
        );
        expect(find.text("login.issuer.example"), findsWidgets);
        final browser = calls.browser;
        await tester.tap(find.byKey(const Key("sheet_open_website")).last);
        await _pumpFor(tester);
        expect(browser.authorizations, [
          "https://login.issuer.example/authorize",
        ]);
        await tester.tap(find.bySemanticsLabel("Go back").last);
        await _pumpFor(tester);
        expect(ofType(calls, UserInteractionType.dismiss), hasLength(1));
      });

      testWidgets("an error: the error screen over the sheet; closed, the "
          "sheet without the session", (tester) async {
        final (_, nested) = await start(
          tester,
          openId(SessionStatus.requestPreAuthorizedCode, txCode: txCode),
        );
        nested.add(openId(SessionStatus.error));
        await _pumpFor(tester);
        expect(find.byType(SessionErrorScreen), findsOneWidget);
        expect(find.byType(TxCodeLockoutScreen), findsNothing);
        tester
            .widget<SessionErrorScreen>(find.byType(SessionErrorScreen))
            .onTapClose();
        await _pumpFor(tester);
        expect(find.byType(SessionErrorScreen), findsNothing);
        expect(_sheet, findsOneWidget);
        expect(find.byKey(const Key("sheet_openid4vci_tx_code")), findsNothing);
        // Back on the website page, step 2.
        expect(
          find.byKey(const ValueKey(("issue_sheet_progress", 2, 3))),
          findsOneWidget,
        );
      });

      testWidgets("the last transaction code wrong, then an error: the "
          "lockout over the sheet; closed, the sheet without the session", (
        tester,
      ) async {
        final (_, nested) = await start(
          tester,
          openId(SessionStatus.requestPreAuthorizedCode, txCode: txCode),
        );
        nested.add(
          openId(
            SessionStatus.requestPreAuthorizedCode,
            txCode: txCode,
            attempts: 1,
          ),
        );
        await _pumpFor(tester);
        nested.add(openId(SessionStatus.error));
        await _pumpFor(tester);
        expect(find.byType(TxCodeLockoutScreen), findsOneWidget);
        expect(find.byType(SessionErrorScreen), findsNothing);
        tester
            .widget<TxCodeLockoutScreen>(find.byType(TxCodeLockoutScreen))
            .onTapClose();
        await _pumpFor(tester);
        expect(find.byType(TxCodeLockoutScreen), findsNothing);
        expect(_sheet, findsOneWidget);
        expect(find.byKey(const Key("sheet_openid4vci_tx_code")), findsNothing);
        expect(
          find.byKey(const ValueKey(("issue_sheet_progress", 2, 3))),
          findsOneWidget,
        );
      });

      testWidgets("a pairing code: the session screen is pushed, the sheet "
          "stays", (tester) async {
        await start(tester, openId(SessionStatus.showPairingCode));
        expect(find.text("session $_nestedId"), findsOneWidget);
        // Under the session screen.
        expect(
          find.byKey(const Key("add_data_sheet"), skipOffstage: false),
          findsOneWidget,
        );
      });
    });

    group("sideways", () {
      const side = Size(874, 402);

      testWidgets("details: Add in the bar, after the progress; the title and "
          "the issuer at the left, what you get at the right", (tester) async {
        await _pump(tester, size: side);
        await tester.tap(
          find.byKey(const Key("pbdf.gemeente.personalData_tile")),
        );
        await tester.pumpAndSettle();
        final go = tester.getRect(find.byKey(const Key("sheet_go_button")));
        // In the bar, at its end: no bottom bar.
        final back = _barBack(tester);
        expect(go.center.dy, closeTo(back.center.dy, 2));
        expect(go.right, closeTo(side.width - 16, 1));
        expect(find.byType(SheetBottomBar), findsNothing);
        final issuer = tester.getRect(
          find.byKey(const Key("add_data_details_issuer")),
        );
        final youGet = tester.getRect(
          find.byKey(const Key("add_data_you_get")),
        );
        expect(issuer.right, lessThan(side.width / 2));
        expect(youGet.left, greaterThan(side.width / 2));
        // The progress in the bar too, right before the button.
        final progress = tester.getRect(
          find.byKey(const Key("issue_sheet_progress_parts")),
        );
        expect(progress.center.dy, closeTo(go.center.dy, 2));
        expect(progress.right, lessThan(go.left));
        expect(
          find.byKey(const ValueKey(("issue_sheet_progress", 1, 3))),
          findsOneWidget,
        );
      });

      testWidgets("opened: Continue on the website in the bar", (tester) async {
        await openWebsite(tester, size: side);
        // The website page: its way on in the bar, its words at the left.
        final go = tester.getRect(find.byKey(const Key("sheet_open_website")));
        final heading = tester.getRect(
          find.byKey(const Key("sheet_website_heading")),
        );
        expect(go.center.dy, closeTo(_barBack(tester).center.dy, 2));
        expect(go.bottom, lessThan(heading.top));
        expect(heading.right, lessThan(side.width / 2));
        expect(find.text("Continue on the website"), findsOneWidget);
        expect(
          find.byKey(const ValueKey(("issue_sheet_progress", 2, 3))),
          findsOneWidget,
        );
        // The issuer's pointer as the user comes back: the session is
        // followed (and its stream can close).
        comeBack(tester);
        await tester.pump();
      });

      testWidgets("added: Success, Done in the bar, the words at the left, "
          "the card with its check at the right", (tester) async {
        await toSuccess(tester, size: side);
        final done = tester.getRect(find.byKey(const Key("sheet_done")));
        final title = tester.getRect(
          find.byKey(const Key("glass_sheet_title")).last,
        );
        expect(done.center.dy, closeTo(title.center.dy, 2));
        expect(done.left, greaterThan(side.width / 2));
        final card = tester.getRect(
          find.byKey(const Key("sheet_added_values")),
        );
        final added = tester.getRect(find.byKey(const Key("sheet_added_text")));
        expect(card.left, greaterThan(added.right));
        // Only the card at the right, not its values.
        expect(find.text("In your app"), findsNothing);
        // "Add more" is a link under the words.
        final more = tester.getRect(find.byKey(const Key("sheet_add_more")));
        expect(more.top, greaterThan(added.bottom));
        expect(more.right, lessThan(side.width / 2));
      });
    });
  });

  testWidgets("Get again opens the sheet on the type's details", (
    tester,
  ) async {
    await _pump(tester, open: false);
    await tester.tap(find.byKey(const Key("obtain_again")));
    await tester.pumpAndSettle();
    expect(_sheet, findsOneWidget);
    expect(
      find.byKey(const ValueKey(("issue_sheet_progress", 1, 3))),
      findsOneWidget,
    );
    // The card's name is the bar's title.
    expect(find.text("Personal data"), findsWidgets);
    // The details are the sheet's first page: no back button, and a swipe
    // does not go back to the list.
    expect(find.bySemanticsLabel("Go back"), findsNothing);
    await tester.drag(
      find.byKey(const ValueKey(("issue_sheet_progress", 1, 3))),
      const Offset(300, 0),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey(("issue_sheet_progress", 1, 3))),
      findsOneWidget,
    );
    expect(_row("pbdf.pbdf.passport"), findsNothing);
  });

  testWidgets("an e-mail address: the address step in the sheet", (
    tester,
  ) async {
    await _pump(
      tester,
      overrides: [emailIssuerApiProvider.overrideWithValue(_FakeEmailApi())],
    );
    await tester.tap(find.byKey(const Key("pbdf.sidn-pbdf.email_tile")));
    await tester.pumpAndSettle();
    // Yivi's own: no note about leaving for a website.
    expect(find.byKey(const Key("sheet_external_note")), findsNothing);
    await tester.tap(find.byKey(const Key("sheet_go_button")));
    await _pumpFor(tester);
    expect(find.text("Add email address"), findsOneWidget);
    expect(
      find.byKey(const ValueKey(("issue_sheet_progress", 2, 4))),
      findsOneWidget,
    );
  });

  testWidgets("a link in an e-mail while the sheet waits for the code is "
      "dropped", (tester) async {
    final api = _FakeEmailApi();
    await _pump(
      tester,
      overrides: [emailIssuerApiProvider.overrideWithValue(api)],
    );
    await tester.tap(find.byKey(const Key("pbdf.sidn-pbdf.email_tile")));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key("sheet_go_button")));
    await _pumpFor(tester);
    await tester.enterText(
      find.byKey(const Key("email_input_field")),
      "jan@example.com",
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key("contact_sheet_send")));
    await _pumpFor(tester);
    expect(find.byKey(const Key("contact_sheet_code")), findsOneWidget);

    ProviderScope.containerOf(
          tester.element(find.byKey(const Key("contact_sheet_code"))),
        )
        .read(sessionLauncherProvider)
        .handle(EmailCodePointer(email: "jan@example.com", code: "XYZ789"));
    await _pumpFor(tester);
    expect(api.verified, isEmpty);
    final container = ProviderScope.containerOf(
      tester.element(find.byKey(const Key("contact_sheet_code"))),
    );
    expect(container.read(emailLinkingProvider).link, isNull);
    expect(find.text("XYZ789"), findsNothing);
  });

  testWidgets("a phone number: number, code, checked, all in the sheet", (
    tester,
  ) async {
    final api = _FakeSmsApi();
    await _pump(
      tester,
      store: [
        CredentialStoreCategory(
          category: "Personal",
          items: [
            _item(
              "pbdf.sidn-pbdf.mobilenumber",
              "Mobile number",
              issueURL: "https://sms-issuer.example/issue",
              issuer: "Yivi",
            ),
          ],
        ),
      ],
      overrides: [smsIssuerApiProvider.overrideWithValue(api)],
    );
    await tester.tap(find.byKey(const Key("pbdf.sidn-pbdf.mobilenumber_tile")));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key("sheet_go_button")));
    await _pumpFor(tester);
    expect(
      find.byKey(const ValueKey(("issue_sheet_progress", 2, 4))),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key("phone_number_input_field")),
      "612345678",
    );
    await _pumpFor(tester);
    await tester.tap(find.byKey(const Key("contact_sheet_send")));
    await _pumpFor(tester);
    expect(api.sent, ["+31612345678"]);
    expect(find.byKey(const Key("contact_sheet_code")), findsOneWidget);
    expect(
      find.byKey(const ValueKey(("issue_sheet_progress", 3, 4))),
      findsOneWidget,
    );

    // A wrong code: said under the boxes, gone once typing again.
    api.failCodes = true;
    await tester.enterText(
      find.byKey(const Key("sms_verification_code_input_field")),
      "111111",
    );
    await _pumpFor(tester);
    expect(find.byKey(const Key("contact_sheet_error")), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key("sms_verification_code_input_field")),
      "1",
    );
    await _pumpFor(tester);
    expect(find.byKey(const Key("contact_sheet_error")), findsNothing);

    api.failCodes = false;
    await tester.enterText(
      find.byKey(const Key("sms_verification_code_input_field")),
      "123456",
    );
    await _pumpFor(tester);
    expect(api.verified, ["111111", "123456"]);
  });

  for (final email in [false, true]) {
    testWidgets("${email ? "an e-mail address" : "a phone number"}: the "
        "keyboard stays up from the field to the code boxes", (tester) async {
      // Sending takes a moment, as over the network.
      final sms = _FakeSmsApi()..delay = const Duration(milliseconds: 800);
      final mail = _FakeEmailApi()..delay = const Duration(milliseconds: 800);
      await _pump(
        tester,
        store: email
            ? null
            : [
                CredentialStoreCategory(
                  category: "Personal",
                  items: [
                    _item(
                      "pbdf.sidn-pbdf.mobilenumber",
                      "Mobile number",
                      issueURL: "https://sms-issuer.example/issue",
                      issuer: "Yivi",
                    ),
                  ],
                ),
              ],
        overrides: [
          smsIssuerApiProvider.overrideWithValue(sms),
          emailIssuerApiProvider.overrideWithValue(mail),
        ],
      );
      await tester.tap(
        find.byKey(
          Key(
            email
                ? "pbdf.sidn-pbdf.email_tile"
                : "pbdf.sidn-pbdf.mobilenumber_tile",
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("sheet_go_button")));
      await _pumpFor(tester);
      await tester.enterText(
        find.byKey(
          Key(email ? "email_input_field" : "phone_number_input_field"),
        ),
        email ? "jan@example.com" : "612345678",
      );
      await _pumpFor(tester);

      tester.testTextInput.log.clear();
      await tester.tap(find.byKey(const Key("contact_sheet_send")));
      // Sending, then the code page sliding in.
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byKey(const Key("contact_sheet_code")), findsOneWidget);
      // Never hidden on the way: the code boxes take it over.
      expect(
        tester.testTextInput.log.map((c) => c.method),
        isNot(contains("TextInput.hide")),
      );
      // And the code boxes have it.
      final code = find.byKey(
        Key(
          email
              ? "email_verification_code_input_field"
              : "sms_verification_code_input_field",
        ),
      );
      final editable = tester.widget<EditableText>(
        find.descendant(of: code, matching: find.byType(EditableText)),
      );
      expect(editable.focusNode.hasFocus, isTrue);
    });
  }

  testWidgets("Send again waits a minute, counting down, then sends", (
    tester,
  ) async {
    final api = _FakeEmailApi();
    var now = DateTime(2026, 10, 26, 9);
    await _pump(
      tester,
      overrides: [
        emailIssuerApiProvider.overrideWithValue(api),
        resendClockProvider.overrideWithValue(() => now),
      ],
    );
    await tester.tap(find.byKey(const Key("pbdf.sidn-pbdf.email_tile")));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key("sheet_go_button")));
    await _pumpFor(tester);
    await tester.enterText(
      find.byKey(const Key("email_input_field")),
      "jan@example.com",
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key("contact_sheet_send")));
    await _pumpFor(tester);
    expect(find.byKey(const Key("contact_sheet_code")), findsOneWidget);
    expect(api.sent, ["jan@example.com"]);

    final again = find.byKey(const Key("contact_sheet_send_again"));
    expect(
      find.descendant(of: again, matching: find.text("Send again in 1:00")),
      findsOneWidget,
    );
    // Dimmed, no action, and disabled for a screen reader.
    expect(tester.widget<TextLink>(again).onPressed, isNull);
    expect(
      tester.getSemantics(again),
      isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
    );
    await tester.tap(again, warnIfMissed: false);
    await tester.pump();
    expect(api.sent, ["jan@example.com"]);

    now = now.add(const Duration(seconds: 18));
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.descendant(of: again, matching: find.text("Send again in 0:42")),
      findsOneWidget,
    );

    now = now.add(const Duration(seconds: 42));
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.descendant(of: again, matching: find.text("Send again")),
      findsOneWidget,
    );
    await tester.tap(again);
    await _pumpFor(tester);
    expect(api.sent, ["jan@example.com", "jan@example.com"]);
    // Sent again: the minute starts over.
    expect(
      find.descendant(of: again, matching: find.text("Send again in 1:00")),
      findsOneWidget,
    );
  });

  for (final (credentialId, documentType) in [
    ("pbdf.pbdf.passport", DocumentType.passport),
    ("pbdf.pbdf.idcard", DocumentType.identityCard),
    ("pbdf.pbdf.drivinglicence", DocumentType.drivingLicence),
  ]) {
    testWidgets("$credentialId: its details first, then its instruction", (
      tester,
    ) async {
      await _pump(
        tester,
        store: [
          CredentialStoreCategory(
            category: "Documents",
            items: [
              _item(
                credentialId,
                "Document",
                issueURL: "https://document-issuer.example/issue",
              ),
            ],
          ),
        ],
      );
      await tester.tap(find.byKey(Key("${credentialId}_tile")));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey(("issue_sheet_progress", 1, 5))),
        findsOneWidget,
      );
      expect(find.byType(DocumentInstructionScreen), findsNothing);

      final add = tester.getRect(find.byKey(const Key("sheet_go_button")));
      await tester.tap(find.byKey(const Key("sheet_go_button")));
      await _pumpFor(tester);
      final screen = tester.widget<DocumentInstructionScreen>(
        find.descendant(
          of: _sheet,
          matching: find.byType(DocumentInstructionScreen),
        ),
      );
      expect(screen.documentType, documentType);
      // Start is the sheet's own button, where "Add" was: in the page's
      // bottom bar, not in the instruction screen.
      final startButton = find.descendant(
        of: _sheet,
        matching: find.byKey(const Key("bottom_bar_primary")),
      );
      expect(
        find.descendant(
          of: find.byType(DocumentInstructionScreen),
          matching: find.byKey(const Key("bottom_bar_primary")),
        ),
        findsNothing,
      );
      expect(tester.getRect(startButton), add);

      // On to typing it in: the bar stays put while the screen slides in;
      // only its labels change.
      await tester.tap(startButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final next = find.descendant(
        of: _sheet,
        matching: find.byKey(const Key("bottom_bar_primary")),
      );
      expect(next, findsOneWidget);
      expect(tester.getRect(next), add);
      await _pumpFor(tester);
      expect(tester.getRect(next), add);
    });
  }

  group("sideways", () {
    const side = Size(874, 402);

    testWidgets("the list: two cards side by side", (tester) async {
      await _pump(tester, size: side);
      expect(find.byType(SearchInput), findsNothing);
      final passport = tester.getRect(_row("pbdf.pbdf.passport"));
      final email = tester.getRect(_row("pbdf.sidn-pbdf.email"));
      expect(email.top, passport.top);
      expect(email.left, greaterThan(passport.right));
      expect(find.text("Adding data"), findsOneWidget);
    });

    testWidgets("an e-mail address: Send code in the bar, the field at the "
        "right", (tester) async {
      await _pump(
        tester,
        size: side,
        overrides: [emailIssuerApiProvider.overrideWithValue(_FakeEmailApi())],
      );
      await tester.tap(find.byKey(const Key("pbdf.sidn-pbdf.email_tile")));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("sheet_go_button")));
      await _pumpFor(tester);
      final send = tester.getRect(find.byKey(const Key("contact_sheet_send")));
      final field = tester.getRect(find.byKey(const Key("email_input_field")));
      expect(send.center.dy, closeTo(_barBack(tester).center.dy, 2));
      expect(send.bottom, lessThan(field.top));
      // The explanation at the left, the field in the right column.
      expect(field.left, greaterThan(side.width / 2));
      expect(
        find.byKey(const ValueKey(("issue_sheet_progress", 2, 4))),
        findsOneWidget,
      );
      expect(find.byType(SheetBottomBar), findsNothing);
    });

    testWidgets("a passport: Start in the bar, the words at the left, the "
        "picture at the right", (tester) async {
      await _pump(
        tester,
        size: side,
        store: [
          CredentialStoreCategory(
            category: "Documents",
            items: [
              _item(
                "pbdf.pbdf.passport",
                "Passport",
                issueURL: "https://document-issuer.example/issue",
              ),
            ],
          ),
        ],
      );
      await tester.tap(find.byKey(const Key("pbdf.pbdf.passport_tile")));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("sheet_go_button")));
      await _pumpFor(tester);
      final picture = tester.getRect(
        find.byKey(const Key("document_instruction_picture")),
      );
      // The screen's Start in the bar, the words and picture under it.
      final start = tester.getRect(find.byKey(const Key("bottom_bar_primary")));
      final title = tester.getRect(
        find.text("Open your passport on the photo page"),
      );
      expect(start.center.dy, closeTo(_barBack(tester).center.dy, 2));
      expect(start.bottom, lessThan(title.top));
      expect(title.right, lessThan(picture.left));
      expect(
        find.byKey(const ValueKey(("issue_sheet_progress", 2, 5))),
        findsOneWidget,
      );
    });
  });
}

/// The e-mail issuer, faked: sending always works; any code gives a session.
class _FakeSmsApi implements ContactIssuerApi {
  final sent = <String>[];
  final verified = <String>[];
  var failCodes = false;

  /// How long sending takes, as over the network.
  var delay = Duration.zero;

  @override
  Future<void> send({required String target, required String language}) async {
    await Future<void>.delayed(delay);
    sent.add(target);
  }

  @override
  Future<SessionPointer> verify({
    required String target,
    required String code,
  }) async {
    verified.add(code);
    if (failCodes) throw Exception("not this code");
    return SessionPointer(
      u: "https://irma.example/session/abc",
      irmaqr: "issuing",
      protocol: Protocol.irma,
      continueOnSecondDevice: true,
    );
  }
}

class _FakeEmailApi implements ContactIssuerApi {
  final sent = <String>[];
  final verified = <String>[];

  /// How long sending takes, as over the network.
  var delay = Duration.zero;

  @override
  Future<void> send({required String target, required String language}) async {
    await Future<void>.delayed(delay);
    sent.add(target);
  }

  @override
  Future<SessionPointer> verify({
    required String target,
    required String code,
  }) async {
    verified.add(code);
    return SessionPointer(
      u: "https://irma.example/session/abc",
      irmaqr: "issuing",
      protocol: Protocol.irma,
      continueOnSecondDevice: true,
    );
  }
}

/// Closing the sheet in the middle of adding a document: the screen it is
/// on stays while the sheet asks and goes, as with the sheet's own pages
/// (the document's back handler only steps back on the system back).
void _closingInADocument() {
  testWidgets("closing during a document stays on its screen", (tester) async {
    await _pump(
      tester,
      store: [
        CredentialStoreCategory(
          category: "Documents",
          items: [
            _item(
              "pbdf.pbdf.passport",
              "Document",
              issueURL: "https://document-issuer.example/issue",
            ),
          ],
        ),
      ],
    );
    await tester.tap(find.byKey(const Key("pbdf.pbdf.passport_tile")));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key("sheet_go_button")));
    await _pumpFor(tester);
    await tester.tap(
      find.descendant(
        of: _sheet,
        matching: find.byKey(const Key("bottom_bar_primary")),
      ),
    );
    await _pumpFor(tester);
    final instruction = find.byType(DocumentInstructionScreen);
    expect(instruction, findsNothing);

    await tester.tap(find.byType(YiviCloseButton).hitTestable());
    await _pumpFor(tester);
    expect(find.byKey(const Key("sheet_stop_dialog")), findsOneWidget);
    expect(instruction, findsNothing);
    await tester.tap(find.byKey(const Key("sheet_stop_confirm")));
    while (_sheet.evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(instruction, findsNothing);
    }
  });
}

/// The widths of the party logos on screen: the one of a page that is
/// hidden while its hero flies is not counted, the one in flight is.
List<double> _logoWidths(WidgetTester tester) => [
  for (var i = 0; i < find.byType(PartyAvatar).evaluate().length; i++)
    tester.getRect(find.byType(PartyAvatar).at(i)).width,
];

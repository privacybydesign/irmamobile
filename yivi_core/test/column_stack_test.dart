import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/client_preferences.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/event.dart";
import "package:yivi_core/src/models/log_entry.dart";
import "package:yivi_core/src/models/protocol.dart";
import "package:yivi_core/src/providers/column_stack_provider.dart";
import "package:yivi_core/src/providers/credentials_provider.dart";
import "package:yivi_core/src/providers/pane_selection_provider.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/activity/widgets/activity_card.dart";
import "package:yivi_core/src/screens/change_language/change_language_screen.dart";
import "package:yivi_core/src/screens/data/card_transition/card_transition.dart";
import "package:yivi_core/src/screens/data/credential_detail/credential_detail_screen.dart";
import "package:yivi_core/src/screens/home/home_screen.dart";
import "package:yivi_core/src/screens/home/pane_handoffs.dart";
import "package:yivi_core/src/screens/home/widgets/home_tab.dart";
import "package:yivi_core/src/screens/more/widgets/tiles.dart";
import "package:yivi_core/src/screens/need_help/help_problem.dart";
import "package:yivi_core/src/screens/need_help/need_help_screen.dart";
import "package:yivi_core/src/screens/session/requestor/requestor_card.dart";
import "package:yivi_core/src/screens/session/requestor/requestor_trust_page.dart";
import "package:yivi_core/src/screens/settings/settings_screen.dart";
import "package:yivi_core/src/widgets/credential_card/card_attribute_list.dart";
import "package:yivi_core/src/widgets/layout/column_page.dart";
import "package:yivi_core/src/widgets/layout/two_pane.dart";
import "package:yivi_core/src/widgets/surfaces/list_row.dart";

import "helpers/credential_factory.dart";
import "support/devices.dart";
import "support/ids.dart";
import "support/onboarding_v2_harness.dart";
import "support/platform.dart";
import "support/waits.dart";

class _Bridge extends RecordingBridge {
  void send(Event event) => addEvent(event);
}

class _FixedOrder extends CredentialOrderController {
  _FixedOrder(this.items);

  final List<Credential> items;

  @override
  Future<List<Credential>> build() async => items;
}

final _wallet = [
  testCredential(type: pbdfPersonalData, hash: "personal"),
  testCredential(type: "pbdf.gemeente.address", hash: "address"),
];

/// A request the first card went along with.
final _shared = LogInfo(
  id: "e1",
  type: LogType.disclosure,
  time: DateTime.utc(2026, 10, 20, 12),
  issuanceLog: null,
  disclosureLog: DisclosureLog(
    protocol: Protocol.irma,
    credentials: [
      LogCredential(
        credentialId: pbdfPersonalData,
        formats: const [CredentialFormat.idemix],
        name: "Test credential",
        issuer: testParty("Yivi"),
        attributes: [stringAttr("name", "Sanne")],
        revoked: false,
        revocationSupported: false,
        hash: "personal",
      ),
    ],
    verifier: testParty("Shop"),
  ),
  signedMessageLog: null,
  removalLog: null,
);

/// Every wide window: beside the rail always two columns.
const _wide = [
  ("phone sideways", iphone16ProSideways, iphoneSidewaysInsets),
  ("large phone sideways", iphone17ProMaxSideways, iphoneSidewaysInsets),
  ("small tablet upright", ipadMini, FakeViewPadding.zero),
  ("tablet upright", ipadAir, FakeViewPadding.zero),
  ("tablet sideways", ipadAirSideways, FakeViewPadding.zero),
  ("13-inch sideways", Size(1376, 1032), FakeViewPadding.zero),
];

void main() {
  late IrmaRepository repo;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel("irma.app/irma_mobile_bridge"),
          (_) async => null,
        );
    // The card's activity: one request it went along with.
    final bridge = _Bridge()
      ..respond = (event) => switch (event) {
        QueryLogsEvent() => LogPageEvent(
          requestId: event.requestId,
          page: LogPage(
            entries: [_shared],
            counts: LogCounts(total: 1, byType: const {}),
          ),
        ),
        ListPartiesEvent() => PartiesEvent(
          requestId: event.requestId,
          parties: [
            PartySummary(
              key: _shared.requestor!.id,
              party: _shared.requestor!,
              lastTime: _shared.time,
              count: 1,
              byType: const {LogType.disclosure: 1},
            ),
          ],
        ),
        _ => null,
      };
    repo = IrmaRepository(
      client: bridge,
      preferences: await freshPreferences(),
    );
    bridge.send(
      ClientPreferencesEvent(
        clientPreferences: ClientPreferences(developerMode: false),
      ),
    );
  });
  tearDown(() => repo.close());

  void size(WidgetTester tester, Size size, FakeViewPadding insets) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size
      ..padding = insets
      ..viewPadding = insets;
  }

  Future<GoRouter> pump(
    WidgetTester tester, {
    Size view = iphone16ProSideways,
    FakeViewPadding insets = iphoneSidewaysInsets,
  }) async {
    size(tester, view, insets);
    addTearDown(tester.view.reset);
    final router = await pumpRoutes(
      tester,
      repo: repo,
      initialLocation: "/home",
      appBuilder: (context, child) =>
          CardTransitions(child: child ?? const SizedBox.shrink()),
      overrides: [
        credentialsProvider.overrideWith(
          (ref) => Stream.value((credentials: _wallet, problematic: [])),
        ),
        credentialOrderControllerProvider.overrideWith(
          () => _FixedOrder(_wallet),
        ),
      ],
      // The More tab's routes as routing.dart has them.
      routes: [
        GoRoute(
          path: "/home",
          builder: (context, state) => HomeScreen(),
          routes: [
            GoRoute(
              path: "settings",
              builder: (context, state) =>
                  morePageHandoff(MorePage.settings, const SettingsScreen()),
              routes: [
                GoRoute(
                  path: "change_language",
                  builder: (context, state) => moreSubpageHandoff(
                    MorePage.settings,
                    source: languageSettingsSource,
                    column: (_) => ChangeLanguageScreen(),
                    child: ChangeLanguageScreen(),
                  ),
                ),
              ],
            ),
            GoRoute(
              path: "need_help",
              builder: (context, state) =>
                  morePageHandoff(MorePage.needHelp, const NeedHelpScreen()),
              routes: [
                for (final path in ["answer", "contact", "search"])
                  GoRoute(
                    path: path,
                    builder: (context, state) {
                      final step = state.extra! as NeedHelpStep;
                      return moreSubpageHandoff(
                        MorePage.needHelp,
                        source: needHelpStepSource(path, step),
                        column: (_) => needHelpStepPage(path, step),
                        child: needHelpStepPage(path, step),
                      );
                    },
                  ),
              ],
            ),
          ],
        ),
      ],
    );
    await settle(tester);
    await tester.pumpAndSettle();
    return router;
  }

  ProviderContainer container(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(HomeScreen, skipOffstage: false)),
  );

  final detail = find.byKey(const Key("credential_detail_pane_personal"));
  final issuerRow = find.byKey(const Key("session_requestor_info"));
  final trustPage = find.byKey(const Key("requestor_trust_page"));
  final back = find.byKey(const Key("column_stack_back"));

  /// The column (a [ColumnPage]) [what] is in.
  Rect columnOf(WidgetTester tester, Finder what) {
    final around = find.ancestor(of: what, matching: find.byType(ColumnPage));
    return tester.getRect(
      around.evaluate().isNotEmpty
          ? around.first
          : find.descendant(of: what, matching: find.byType(ColumnPage)).first,
    );
  }

  /// The width beside the rail the columns share.
  Rect besideRail(WidgetTester tester) =>
      tester.getRect(find.byType(TwoPane).first);

  Future<void> openIssuer(WidgetTester tester) async {
    await tester.ensureVisible(issuerRow);
    await tester.pumpAndSettle();
    await tester.tap(issuerRow);
    await tester.pumpAndSettle();
  }

  for (final (name, view, insets) in _wide) {
    iosTest("$name: two columns; the issuer shifts them one to the left, "
        "both as wide, the back arrow at the left column's top left", (
      tester,
    ) async {
      await pump(tester, view: view, insets: insets);
      final area = besideRail(tester);
      final before = columnOf(tester, detail);
      // At the root: the list at its own width, the details the rest.
      expect(before.right, closeTo(area.right, 0.5));
      expect(
        before.left - area.left,
        closeTo(listColumnWidth(tester.element(detail), area.width), 0.5),
      );

      await openIssuer(tester);
      expect(trustPage, findsOneWidget);
      // No page of its own: the root navigator has only home.
      expect(find.byType(RequestorTrustPage), findsOneWidget);
      final left = columnOf(tester, detail);
      final right = columnOf(tester, trustPage);
      expect(left.left, closeTo(area.left, 0.5));
      expect(left.width, closeTo(area.width / 2, 0.5));
      expect(right.left, closeTo(left.right, 0.5));
      expect(right.right, closeTo(area.right, 0.5));
      expect(right.width, closeTo(left.width, 0.5));
      // The list has left.
      expect(
        find.byKey(const Key("wallet_scroll")).hitTestable(),
        findsNothing,
      );
      // The back arrow at the top left of the left column, none on the
      // right.
      expect(back, findsOneWidget);
      final arrow = tester.getRect(back);
      expect(arrow.left - left.left, lessThan(12));
      expect(arrow.top - left.top, lessThan(24));
      // The issuer's row stays tinted.
      expect(
        tester.widget<RequestorCard>(find.byType(RequestorCard)).selected,
        isTrue,
      );
    });
  }

  iosTest("the left column keeps its state across the slide", (tester) async {
    await pump(tester);
    ScrollableState scrollable() => tester.state<ScrollableState>(
      find.descendant(of: detail, matching: find.byType(Scrollable)).first,
    );
    final stateBefore = scrollable();
    await openIssuer(tester);
    final offset = scrollable().position.pixels;
    expect(offset, greaterThan(0));
    expect(scrollable(), same(stateBefore));
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(scrollable(), same(stateBefore));
    expect(scrollable().position.pixels, offset);
  });

  iosTest("halfway the slide: the columns move, nothing fades", (tester) async {
    await pump(tester, view: ipadAir, insets: FakeViewPadding.zero);
    final area = besideRail(tester);
    await tester.ensureVisible(issuerRow);
    await tester.pumpAndSettle();
    final start = columnOf(tester, detail).left;
    await tester.tap(issuerRow);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final mid = columnOf(tester, detail).left;
    expect(mid, lessThan(start));
    expect(mid, greaterThan(area.left));
    expect(
      find.ancestor(of: trustPage, matching: find.byType(FadeTransition)),
      findsNothing,
    );
    await tester.pumpAndSettle();
    expect(columnOf(tester, detail).left, closeTo(area.left, 0.5));
  });

  for (final (how, close) in <(String, Future<void> Function(WidgetTester))>[
    ("the back arrow", (tester) => tester.tap(back)),
    ("the issuer's row again", (tester) => tester.tap(issuerRow)),
    (
      "a swipe to the right",
      (tester) async {
        await tester.timedDrag(
          find.byType(TwoPane).first,
          const Offset(300, 0),
          const Duration(milliseconds: 200),
        );
      },
    ),
    (
      "the system's back",
      (tester) async {
        await tester.binding.handlePopRoute();
      },
    ),
    (
      "the Data tab again in the rail",
      (tester) async {
        await tester.tap(find.byKey(const Key("nav_button_data")));
      },
    ),
  ]) {
    iosTest("$how shifts the columns back", (tester) async {
      await pump(tester, view: ipadAirSideways, insets: FakeViewPadding.zero);
      final area = besideRail(tester);
      await openIssuer(tester);
      expect(trustPage, findsOneWidget);
      await close(tester);
      await tester.pumpAndSettle();
      expect(trustPage, findsNothing);
      expect(back, findsNothing);
      expect(
        container(
          tester,
        ).read(columnStacksProvider.notifier).of(HomeTab.data).pages,
        isEmpty,
      );
      final root = columnOf(tester, detail);
      expect(root.right, closeTo(area.right, 0.5));
      expect(
        find.byKey(const Key("wallet_scroll")).hitTestable(),
        findsWidgets,
      );
    });
  }

  iosTest("a short slow swipe to the right: the page stays", (tester) async {
    await pump(tester, view: ipadAirSideways, insets: FakeViewPadding.zero);
    final area = besideRail(tester);
    await openIssuer(tester);
    await tester.timedDrag(
      find.byType(TwoPane).first,
      const Offset(60, 0),
      const Duration(milliseconds: 600),
    );
    await tester.pumpAndSettle();
    expect(trustPage, findsOneWidget);
    expect(back, findsOneWidget);
    expect(columnOf(tester, detail).left, closeTo(area.left, 0.5));
    expect(columnOf(tester, trustPage).right, closeTo(area.right, 0.5));
    // And it still closes after.
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(trustPage, findsNothing);
  });

  iosTest("another tab and back keeps the page open", (tester) async {
    await pump(tester, view: ipadAir, insets: FakeViewPadding.zero);
    await openIssuer(tester);
    await tester.tap(find.byKey(const Key("nav_button_more")));
    await tester.pumpAndSettle();
    expect(trustPage, findsNothing);
    await tester.tap(find.byKey(const Key("nav_button_data")));
    await tester.pumpAndSettle();
    expect(trustPage, findsOneWidget);
    expect(back, findsOneWidget);
  });

  iosTest("technical details, then the card's activity: one page at a "
      "time beside the details", (tester) async {
    await pump(tester, view: ipadAir, insets: FakeViewPadding.zero);
    final technical = find.byKey(const Key("credential_detail_technical"));
    await tester.ensureVisible(technical);
    await tester.pumpAndSettle();
    await tester.tap(technical);
    await tester.pumpAndSettle();
    final page = find.byKey(const Key("credential_technical_details_page"));
    expect(page, findsOneWidget);
    expect(
      columnOf(tester, page).left,
      closeTo(columnOf(tester, detail).right, 0.5),
    );
    // The issuer in its place.
    await openIssuer(tester);
    expect(page, findsNothing);
    expect(trustPage, findsOneWidget);
    expect(
      container(
        tester,
      ).read(columnStacksProvider.notifier).of(HomeTab.data).pages,
      hasLength(1),
    );
  });

  iosTest("an entry of the card's activity beside it; the entry's party "
      "shifts once more: the entry left, the party right", (tester) async {
    await pump(tester, view: ipadAirSideways, insets: FakeViewPadding.zero);
    await pumpRealAsync(tester, rounds: 6);
    await tester.pumpAndSettle();
    final row = find.byKey(const Key("card_activity_e1"));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    final entry = find.byKey(const Key("activity_detail_pane_e1"));
    expect(entry, findsOneWidget);
    expect(
      tester
          .widget<ActivityCard>(find.byKey(const Key("card_activity_e1")))
          .selected,
      isTrue,
    );
    final area = besideRail(tester);
    expect(columnOf(tester, entry).right, closeTo(area.right, 0.5));

    // The party, from the entry's top.
    await tester.tap(find.byKey(const Key("activity_hero_party")));
    await tester.pumpAndSettle();
    expect(trustPage, findsOneWidget);
    expect(columnOf(tester, entry).left, closeTo(area.left, 0.5));
    expect(columnOf(tester, trustPage).right, closeTo(area.right, 0.5));
    expect(detail.hitTestable(), findsNothing);
    expect(
      container(
        tester,
      ).read(columnStacksProvider.notifier).of(HomeTab.data).pages,
      hasLength(2),
    );

    // Back: the card's details and the entry again.
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(trustPage, findsNothing);
    expect(columnOf(tester, detail).left, closeTo(area.left, 0.5));
    expect(columnOf(tester, entry).right, closeTo(area.right, 0.5));
  });

  iosTest("Activity: the party of the entry in the pane beside it", (
    tester,
  ) async {
    await pump(tester, view: ipadAir, insets: FakeViewPadding.zero);
    await tester.tap(find.byKey(const Key("nav_button_activity")));
    await pumpRealAsync(tester, rounds: 6);
    await tester.pumpAndSettle();
    final entry = find.byKey(const Key("activity_detail_pane_e1"));
    expect(entry, findsOneWidget);
    await tester.tap(
      find.descendant(
        of: entry,
        matching: find.byKey(const Key("activity_hero_party")),
      ),
    );
    await tester.pumpAndSettle();
    final area = besideRail(tester);
    expect(trustPage, findsOneWidget);
    expect(columnOf(tester, entry).left, closeTo(area.left, 0.5));
    expect(columnOf(tester, trustPage).right, closeTo(area.right, 0.5));
    expect(
      container(
        tester,
      ).read(columnStacksProvider.notifier).of(HomeTab.activity).pages,
      hasLength(1),
    );
    // The Data tab's own columns are as they were.
    expect(
      container(
        tester,
      ).read(columnStacksProvider.notifier).of(HomeTab.data).pages,
      isEmpty,
    );
  });

  iosTest("sideways to upright with the issuer open: the tab, no page", (
    tester,
  ) async {
    await pump(tester);
    await openIssuer(tester);
    size(tester, iphone16Pro, iphoneUprightInsets);
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(trustPage, findsNothing);
    expect(find.byType(CredentialDetailScreen), findsNothing);
    expect(
      container(
        tester,
      ).read(columnStacksProvider).values.every((s) => s.pages.isEmpty),
      isTrue,
    );
  });

  iosTest("upright phone: the issuer is a page of its own, as before", (
    tester,
  ) async {
    await pump(tester, view: iphone16Pro, insets: iphoneUprightInsets);
    await tester.tapAt(
      tester.getTopLeft(find.byKey(const Key("${pbdfPersonalData}_tile"))) +
          const Offset(60, 20),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CredentialDetailScreen), findsOneWidget);
    await tester.ensureVisible(issuerRow);
    await tester.pumpAndSettle();
    await tester.tap(issuerRow);
    await tester.pumpAndSettle();
    expect(trustPage, findsOneWidget);
    expect(find.byType(TwoPane), findsNothing);
    expect(back, findsNothing);
    expect(find.byKey(const Key("trust_page_back")), findsOneWidget);
    expect(
      container(
        tester,
      ).read(columnStacksProvider).values.every((s) => s.pages.isEmpty),
      isTrue,
    );

    // Turned sideways: the card in the pane, its issuer beside it.
    size(tester, iphone16ProSideways, iphoneSidewaysInsets);
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(CredentialDetailScreen), findsNothing);
    expect(detail, findsOneWidget);
    expect(trustPage, findsOneWidget);
    expect(find.byKey(const Key("trust_page_back")), findsNothing);
    expect(back, findsOneWidget);
  });

  group("More", () {
    final settingsPane = find.byKey(const Key("more_pane_settings"));
    final helpPane = find.byKey(const Key("more_pane_need_help"));
    final languageRow = find.byKey(const Key("change_language_link"));
    final language = find.byKey(const Key("change_language_column"));

    Future<void> openMore(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key("nav_button_more")));
      await tester.pumpAndSettle();
    }

    for (final (name, view, insets) in _wide) {
      iosTest("$name: Taal beside Instellingen, the list gone; back to the "
          "list", (tester) async {
        final router = await pump(tester, view: view, insets: insets);
        final area = besideRail(tester);
        await openMore(tester);
        await tester.ensureVisible(languageRow);
        await tester.pumpAndSettle();
        await tester.tap(languageRow);
        await tester.pumpAndSettle();
        expect(router.state.uri.toString(), "/home");
        expect(language, findsOneWidget);
        final left = columnOf(tester, settingsPane);
        final right = columnOf(tester, language);
        expect(left.left, closeTo(area.left, 0.5));
        expect(right.left, closeTo(left.right, 0.5));
        expect(right.width, closeTo(left.width, 0.5));
        expect(
          find.byKey(const Key("open_settings_screen_button")).hitTestable(),
          findsNothing,
        );
        expect(back, findsOneWidget);
        expect(tester.getRect(back).left - left.left, lessThan(12));

        await tester.tap(back);
        await tester.pumpAndSettle();
        expect(language, findsNothing);
        expect(
          find.byKey(const Key("open_settings_screen_button")).hitTestable(),
          findsOneWidget,
        );
      });
    }

    iosTest("Hulp nodig?: an answer, then who helps further; the arrow "
        "goes back one column, Opgelost to the first", (tester) async {
      await pump(tester, view: ipadAir, insets: FakeViewPadding.zero);
      final area = besideRail(tester);
      await openMore(tester);
      await tester.tap(find.byKey(const Key("open_need_help_button")));
      await tester.pumpAndSettle();
      expect(helpPane, findsOneWidget);

      final pin = find.byKey(Key("need_help_problem_${HelpProblems.pin.id}"));
      await tester.ensureVisible(pin);
      await tester.pumpAndSettle();
      await tester.tap(pin);
      await tester.pumpAndSettle();
      final answer = find.byKey(const Key("need_help_answer"));
      expect(answer, findsOneWidget);
      expect(columnOf(tester, answer).right, closeTo(area.right, 0.5));

      final notSolved = find.byKey(const Key("need_help_not_solved_button"));
      await tester.ensureVisible(notSolved);
      await tester.pumpAndSettle();
      await tester.tap(notSolved);
      await tester.pumpAndSettle();
      final yivi = find.byKey(const Key("need_help_yivi"));
      expect(yivi, findsOneWidget);
      // The answer moved to the left, who helps on the right; Hulp nodig?
      // is out of sight.
      expect(columnOf(tester, answer).left, closeTo(area.left, 0.5));
      expect(columnOf(tester, yivi).right, closeTo(area.right, 0.5));
      expect(pin.hitTestable(), findsNothing);

      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(yivi, findsNothing);
      expect(columnOf(tester, answer).right, closeTo(area.right, 0.5));

      final solved = find.byKey(const Key("need_help_solved_button"));
      await tester.ensureVisible(solved);
      await tester.pumpAndSettle();
      await tester.tap(solved);
      await tester.pumpAndSettle();
      expect(answer, findsNothing);
      expect(helpPane, findsOneWidget);
      expect(back, findsNothing);
    });

    iosTest("Iets anders: the question, then the organisation search", (
      tester,
    ) async {
      await pump(tester, view: ipadAirSideways, insets: FakeViewPadding.zero);
      await openMore(tester);
      await tester.tap(find.byKey(const Key("open_need_help_button")));
      await tester.pumpAndSettle();
      final other = find.byKey(const Key("need_help_problem_other"));
      await tester.ensureVisible(other);
      await tester.pumpAndSettle();
      await tester.tap(other);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("need_help_ask")), findsOneWidget);
      await tester.tap(find.byKey(const Key("need_help_ask_organisation")));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key("need_help_choose_organisation")),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key("need_help_search_organisation")));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("need_help_search")), findsOneWidget);
      expect(
        container(
          tester,
        ).read(columnStacksProvider.notifier).of(HomeTab.more).pages,
        hasLength(3),
      );
    });

    iosTest("upright phone: Taal is a page of its own, as before", (
      tester,
    ) async {
      final router = await pump(
        tester,
        view: iphone16Pro,
        insets: iphoneUprightInsets,
      );
      router.go("/home/settings");
      await tester.pumpAndSettle();
      await tester.ensureVisible(languageRow);
      await tester.pumpAndSettle();
      await tester.tap(languageRow);
      await tester.pumpAndSettle();
      expect(router.state.uri.toString(), "/home/settings/change_language");
      expect(find.byType(ChangeLanguageScreen), findsOneWidget);
      expect(language, findsNothing);

      // Turned sideways: Instellingen in the pane, Taal beside it.
      size(tester, iphone16ProSideways, iphoneSidewaysInsets);
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(router.state.uri.toString(), "/home");
      expect(container(tester).read(homeTabProvider), HomeTab.more);
      expect(
        container(tester).read(selectedMorePageProvider),
        MorePage.settings,
      );
      expect(settingsPane, findsOneWidget);
      expect(language, findsOneWidget);
      expect(back, findsOneWidget);
    });

    iosTest("a help step opened on its route beside the rail lands in the "
        "More tab's columns", (tester) async {
      final router = await pump(
        tester,
        view: ipadAir,
        insets: FakeViewPadding.zero,
      );
      router.push(
        "/home/need_help/answer",
        extra: const NeedHelpStep(problem: HelpProblems.pin),
      );
      await tester.pumpAndSettle();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(router.state.uri.toString(), "/home");
      expect(container(tester).read(homeTabProvider), HomeTab.more);
      expect(helpPane, findsOneWidget);
      expect(find.byKey(const Key("need_help_answer")), findsOneWidget);
      // The pin row tinted.
      final row = tester.widget<ListRow>(
        find.descendant(
          of: find.byKey(Key("need_help_problem_${HelpProblems.pin.id}")),
          matching: find.byType(ListRow),
        ),
      );
      expect(row.selected, isTrue);
    });

    iosTest("tablet: the More list's rows 10 higher, not Instellingen's", (
      tester,
    ) async {
      await pump(tester, view: ipadAir, insets: FakeViewPadding.zero);
      await openMore(tester);
      expect(
        tester
            .getSize(find.byKey(const Key("open_settings_screen_button")))
            .height,
        ListRow.height + 10,
      );
      expect(
        find.ancestor(of: languageRow, matching: find.byType(TileRoom)),
        findsNothing,
      );
    });

    iosTest("phone sideways: the More list's rows as upright", (tester) async {
      await pump(tester);
      await openMore(tester);
      expect(
        tester
            .getSize(find.byKey(const Key("open_settings_screen_button")))
            .height,
        ListRow.height,
      );
    });
  });

  group("tablet, more air", () {
    iosTest("card details: the issuer row 76, values 15 above and below", (
      tester,
    ) async {
      await pump(tester, view: ipadAir, insets: FakeViewPadding.zero);
      expect(
        tester
            .getSize(find.byKey(const Key("session_requestor_header")))
            .height,
        76,
      );
      final room = find.descendant(
        of: detail,
        matching: find.byType(AttributeRowRoom),
      );
      expect(tester.widget<AttributeRowRoom>(room.first).room, 15);
    });

    iosTest("phone sideways: as before", (tester) async {
      await pump(tester);
      expect(
        tester
            .getSize(find.byKey(const Key("session_requestor_header")))
            .height,
        lessThan(76),
      );
      expect(
        find.descendant(of: detail, matching: find.byType(AttributeRowRoom)),
        findsNothing,
      );
    });
  });
}

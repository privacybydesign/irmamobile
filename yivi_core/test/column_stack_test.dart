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
import "package:yivi_core/src/screens/debug/debug_screen.dart";
import "package:yivi_core/src/screens/debug/session/session_helper_screen.dart";
import "package:yivi_core/src/screens/home/home_screen.dart";
import "package:yivi_core/src/screens/home/pane_handoffs.dart";
import "package:yivi_core/src/screens/home/widgets/home_navigation.dart";
import "package:yivi_core/src/screens/home/widgets/home_tab.dart";
import "package:yivi_core/src/screens/home/widgets/home_tab_top.dart";
import "package:yivi_core/src/screens/more/widgets/tiles.dart";
import "package:yivi_core/src/screens/need_help/help_problem.dart";
import "package:yivi_core/src/screens/need_help/need_help_screen.dart";
import "package:yivi_core/src/screens/session/requestor/requestor_card.dart";
import "package:yivi_core/src/screens/session/requestor/requestor_trust_page.dart";
import "package:yivi_core/src/screens/settings/settings_screen.dart";
import "package:yivi_core/src/widgets/credential_card/card_attribute_list.dart";
import "package:yivi_core/src/widgets/input/search_input.dart";
import "package:yivi_core/src/widgets/layout/column_page.dart";
import "package:yivi_core/src/widgets/layout/column_stack.dart";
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

/// A phone held sideways: beside the rail always two columns, the list
/// leaves as a page opens.
const _phonesSideways = [
  ("phone sideways", iphone16ProSideways, iphoneSidewaysInsets),
  ("large phone sideways", iphone17ProMaxSideways, iphoneSidewaysInsets),
];

/// A tablet: under the capsule the list held at the left, one column at
/// the right.
const _tablets = [
  ("small tablet upright", ipadMini, FakeViewPadding.zero),
  ("tablet upright", ipadAir, FakeViewPadding.zero),
  ("tablet sideways", ipadAirSideways, FakeViewPadding.zero),
  ("13-inch sideways", Size(1376, 1032), FakeViewPadding.zero),
];

void main() {
  late IrmaRepository repo;
  late _Bridge bridge;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel("irma.app/irma_mobile_bridge"),
          (_) async => null,
        );
    // The card's activity: one request it went along with.
    bridge = _Bridge()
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
  // The details kept while a page covers them on a tablet.
  final detailKept = find.byKey(
    const Key("credential_detail_pane_personal"),
    skipOffstage: false,
  );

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

  /// The list's column in the open tab.
  Rect listColumn(WidgetTester tester) => tester.getRect(
    find
        .descendant(
          of: find.byType(ColumnStack),
          matching: find.byKey(const ValueKey("list")),
        )
        .first,
  );

  /// The list's width beside the details in [area].
  double listWidthIn(WidgetTester tester, Rect area) =>
      listColumnWidth(tester.element(find.byType(TwoPane).first), area.width);

  /// The back arrow at the top left of [column], in its bar under the
  /// capsule.
  void expectBackIn(WidgetTester tester, Rect column) {
    expect(back, findsOneWidget);
    final arrow = tester.getRect(back);
    expect(arrow.left - column.left, inInclusiveRange(0, 12));
    expect(
      arrow.top - (column.top + HomeCapsule.zone),
      inInclusiveRange(0, 24),
    );
  }

  Future<void> openIssuer(WidgetTester tester) async {
    await tester.ensureVisible(issuerRow);
    await tester.pumpAndSettle();
    await tester.tap(issuerRow);
    await tester.pumpAndSettle();
  }

  for (final (name, view, insets) in _tablets) {
    iosTest("$name: the list held at the left; the issuer over the whole "
        "right side in the details' place, the back arrow in its own bar; "
        "back to the details", (tester) async {
      await pump(tester, view: view, insets: insets);
      final area = besideRail(tester);
      final listWidth = listWidthIn(tester, area);
      expect(listWidth, view.width > view.height ? 400 : 360);
      // The list at the window's left edge, at its own width.
      expect(area.left, 0);
      final list = listColumn(tester);
      expect(list.left, 0);
      expect(list.width, closeTo(listWidth, 0.5));
      final before = columnOf(tester, detail);
      expect(before.left, closeTo(listWidth, 0.5));
      expect(before.right, closeTo(area.right, 0.5));

      await openIssuer(tester);
      expect(trustPage, findsOneWidget);
      // No page of its own: the root navigator has only home.
      expect(find.byType(RequestorTrustPage), findsOneWidget);
      final page = columnOf(tester, trustPage);
      expect(page.left, closeTo(listWidth, 0.5));
      expect(page.right, closeTo(area.right, 0.5));
      expect(page.width, closeTo(area.width - listWidth, 0.5));
      // The list stays where it was, and can be used.
      expect(listColumn(tester), list);
      expect(
        find.byKey(const Key("wallet_scroll")).hitTestable(),
        findsWidgets,
      );
      // The details kept, out of sight.
      expect(detail, findsNothing);
      expect(detailKept, findsOneWidget);
      // The back arrow at the top left of the page itself.
      expectBackIn(tester, page);
      expect(find.descendant(of: trustPage, matching: back), findsOneWidget);
      // The issuer's row stays tinted.
      expect(
        tester
            .widget<RequestorCard>(
              find.descendant(
                of: detailKept,
                matching: find.byType(RequestorCard, skipOffstage: false),
                skipOffstage: false,
              ),
            )
            .selected,
        isTrue,
      );

      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(trustPage, findsNothing);
      expect(back, findsNothing);
      expect(columnOf(tester, detail), before);
      expect(listColumn(tester), list);
    });
  }

  for (final (name, view, insets) in _phonesSideways) {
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

  iosTest("phone sideways, halfway the slide: the columns move, nothing "
      "fades", (tester) async {
    await pump(tester);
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

  iosTest("tablet, halfway the slide: the page comes in from the right "
      "over the details, the list stays, nothing fades", (tester) async {
    await pump(tester, view: ipadAir, insets: FakeViewPadding.zero);
    final area = besideRail(tester);
    final list = listColumn(tester);
    await tester.ensureVisible(issuerRow);
    await tester.pumpAndSettle();
    final start = columnOf(tester, detail).left;
    expect(start, closeTo(list.right, 0.5));
    final side = area.right - start;
    await tester.tap(issuerRow);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // The details on their way out to the left, the page right behind
    // them; the list where it was.
    final mid = columnOf(tester, detail).left;
    expect(mid, lessThan(start));
    expect(mid, greaterThan(start - side));
    final page = columnOf(tester, trustPage);
    expect(page.left, greaterThan(start));
    expect(page.left, lessThan(area.right));
    expect(page.left, closeTo(mid + side, 0.5));
    expect(page.width, closeTo(side, 0.5));
    expect(listColumn(tester), list);
    expect(
      find.ancestor(of: trustPage, matching: find.byType(FadeTransition)),
      findsNothing,
    );
    await tester.pumpAndSettle();
    expect(columnOf(tester, trustPage).left, closeTo(start, 0.5));
    expect(detail, findsNothing);
    expect(listColumn(tester), list);
  });

  for (final (how, view, close)
      in <(String, Size, Future<void> Function(WidgetTester))>[
        (
          "tablet: the back arrow",
          ipadAirSideways,
          (tester) => tester.tap(back),
        ),
        // On a tablet the details, and the row in them, are out of sight.
        (
          "phone sideways: the issuer's row again",
          iphone16ProSideways,
          (tester) => tester.tap(issuerRow),
        ),
        (
          "tablet: a swipe to the right",
          ipadAirSideways,
          (tester) async {
            await tester.timedDrag(
              find.byType(TwoPane).first,
              const Offset(300, 0),
              const Duration(milliseconds: 200),
            );
          },
        ),
        (
          "tablet: the system's back",
          ipadAirSideways,
          (tester) async {
            await tester.binding.handlePopRoute();
          },
        ),
        (
          "tablet: the Data tab again in the capsule",
          ipadAirSideways,
          (tester) async {
            await tester.tap(find.byKey(const Key("nav_button_data")));
          },
        ),
      ]) {
    iosTest("$how closes the page: the details back beside the list", (
      tester,
    ) async {
      final tablet = view == ipadAirSideways;
      await pump(
        tester,
        view: view,
        insets: tablet ? FakeViewPadding.zero : iphoneSidewaysInsets,
      );
      final area = besideRail(tester);
      final list = listColumn(tester);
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
      expect(root.left, closeTo(list.right, 0.5));
      expect(listColumn(tester), list);
      expect(
        find.byKey(const Key("wallet_scroll")).hitTestable(),
        findsWidgets,
      );
    });
  }

  iosTest("tablet, a short slow swipe to the right: the page stays", (
    tester,
  ) async {
    await pump(tester, view: ipadAirSideways, insets: FakeViewPadding.zero);
    final area = besideRail(tester);
    final listWidth = listWidthIn(tester, area);
    await openIssuer(tester);
    await tester.timedDrag(
      find.byType(TwoPane).first,
      const Offset(60, 0),
      const Duration(milliseconds: 600),
    );
    await tester.pumpAndSettle();
    expect(trustPage, findsOneWidget);
    expect(back, findsOneWidget);
    expect(detail, findsNothing);
    expect(columnOf(tester, trustPage).left, closeTo(listWidth, 0.5));
    expect(columnOf(tester, trustPage).right, closeTo(area.right, 0.5));
    // And it still closes after.
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(trustPage, findsNothing);
  });

  iosTest("tablet: a slow swipe back is measured against the right side's "
      "width", (tester) async {
    await pump(tester, view: ipadAirSideways, insets: FakeViewPadding.zero);
    final side =
        besideRail(tester).width - listWidthIn(tester, besideRail(tester));
    expect(side, 780);
    await openIssuer(tester);
    // 45 % of the right side (more than half of half the window): it
    // stays.
    await tester.timedDrag(
      find.byType(TwoPane).first,
      Offset(side * 0.45, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(trustPage, findsOneWidget);
    // 62 %: past the middle of the right side, it closes.
    await tester.timedDrag(
      find.byType(TwoPane).first,
      Offset(side * 0.62, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(trustPage, findsNothing);
    expect(detail, findsOneWidget);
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

  iosTest("phone sideways: technical details, then the issuer: one page at "
      "a time beside the details", (tester) async {
    await pump(tester);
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

  iosTest("tablet: technical details over the right side, the issuer's "
      "row with the details out of sight; back to the details", (tester) async {
    await pump(tester, view: ipadAir, insets: FakeViewPadding.zero);
    final area = besideRail(tester);
    final listWidth = listWidthIn(tester, area);
    final technical = find.byKey(const Key("credential_detail_technical"));
    await tester.ensureVisible(technical);
    await tester.pumpAndSettle();
    await tester.tap(technical);
    await tester.pumpAndSettle();
    final page = find.byKey(const Key("credential_technical_details_page"));
    expect(page, findsOneWidget);
    final column = columnOf(tester, page);
    expect(column.left, closeTo(listWidth, 0.5));
    expect(column.right, closeTo(area.right, 0.5));
    expect(detail, findsNothing);
    expect(issuerRow.hitTestable(), findsNothing);
    expectBackIn(tester, column);
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(page, findsNothing);
    expect(columnOf(tester, detail).left, closeTo(listWidth, 0.5));
    expect(
      container(
        tester,
      ).read(columnStacksProvider.notifier).of(HomeTab.data).pages,
      isEmpty,
    );
  });

  iosTest("tablet, two pages deep: an entry of the card's activity, then "
      "its party, each over the right side; back twice to the details", (
    tester,
  ) async {
    await pump(tester, view: ipadAirSideways, insets: FakeViewPadding.zero);
    await pumpRealAsync(tester, rounds: 6);
    await tester.pumpAndSettle();
    final area = besideRail(tester);
    final listWidth = listWidthIn(tester, area);
    final list = listColumn(tester);
    List<StackPage> pages() => container(
      tester,
    ).read(columnStacksProvider.notifier).of(HomeTab.data).pages;
    final row = find.byKey(const Key("card_activity_e1"));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    final entry = find.byKey(const Key("activity_detail_pane_e1"));
    expect(entry, findsOneWidget);
    // The entry in the details' place, its row in them still tinted.
    final first = columnOf(tester, entry);
    expect(first.left, closeTo(listWidth, 0.5));
    expect(first.right, closeTo(area.right, 0.5));
    expect(detail, findsNothing);
    expect(
      tester
          .widget<ActivityCard>(
            find.byKey(const Key("card_activity_e1"), skipOffstage: false),
          )
          .selected,
      isTrue,
    );
    expectBackIn(tester, first);

    // The party, from the entry's top: in the entry's place in turn.
    await tester.tap(find.byKey(const Key("activity_hero_party")));
    await tester.pumpAndSettle();
    expect(trustPage, findsOneWidget);
    final second = columnOf(tester, trustPage);
    expect(second.left, closeTo(listWidth, 0.5));
    expect(second.right, closeTo(area.right, 0.5));
    // Only the last page in sight; the details and the entry kept.
    expect(entry, findsNothing);
    expect(
      find.byKey(const Key("activity_detail_pane_e1"), skipOffstage: false),
      findsOneWidget,
    );
    expect(detail, findsNothing);
    expect(detailKept, findsOneWidget);
    expect(listColumn(tester), list);
    expect(pages(), hasLength(2));
    expectBackIn(tester, second);

    // Back: the entry again, with its arrow.
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(trustPage, findsNothing);
    expect(pages(), hasLength(1));
    expect(columnOf(tester, entry), first);
    expectBackIn(tester, first);

    // Back again: the details, no arrow.
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(entry, findsNothing);
    expect(pages(), isEmpty);
    expect(back, findsNothing);
    expect(columnOf(tester, detail).left, closeTo(listWidth, 0.5));
    expect(columnOf(tester, detail).right, closeTo(area.right, 0.5));
    expect(listColumn(tester), list);
  });

  iosTest("tablet: Hulp nodig? from an entry of the card's activity opens "
      "over the right side too, and an answer after it; Opgelost goes back "
      "to the entry", (tester) async {
    await pump(tester, view: ipadAirSideways, insets: FakeViewPadding.zero);
    await pumpRealAsync(tester, rounds: 6);
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.byType(HomeScreen)));
    List<StackPage> pages() => container(
      tester,
    ).read(columnStacksProvider.notifier).of(HomeTab.data).pages;
    final row = find.byKey(const Key("card_activity_e1"));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(pages(), hasLength(1));

    final help = find.byKey(const Key("activity_need_help_button"));
    await Scrollable.ensureVisible(tester.element(help), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(help);
    await tester.pumpAndSettle();
    // A column, not a page of its own.
    expect(router.state.uri.toString(), "/home");
    expect(find.byType(NeedHelpScreen), findsOneWidget);
    expect(pages(), hasLength(2));

    final pin = find.byKey(Key("need_help_problem_${HelpProblems.pin.id}"));
    await Scrollable.ensureVisible(tester.element(pin), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(pin);
    await tester.pumpAndSettle();
    expect(pages(), hasLength(3));

    // Solved: the help closes, the entry is back.
    final solved = find.byKey(const Key("need_help_solved_button"));
    await Scrollable.ensureVisible(tester.element(solved), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(solved);
    await tester.pumpAndSettle();
    expect(pages(), hasLength(1));
    expect(find.byKey(const Key("activity_detail_pane_e1")), findsOneWidget);
  });

  iosTest("phone sideways: Bekijk on an entry opens its cards as the next "
      "column, not over the screen; back to the entry", (tester) async {
    await pump(tester);
    await pumpRealAsync(tester, rounds: 6);
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.byType(HomeScreen)));
    List<StackPage> pages() => container(
      tester,
    ).read(columnStacksProvider.notifier).of(HomeTab.data).pages;
    final row = find.byKey(const Key("card_activity_e1"));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    final entry = find.byKey(const Key("activity_detail_pane_e1"));
    expect(entry, findsOneWidget);
    expect(pages(), hasLength(1));

    final view = find.byKey(const Key("activity_view_cards"));
    await Scrollable.ensureVisible(tester.element(view), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(view);
    await tester.pumpAndSettle();
    final cards = find.byKey(const Key("activity_cards_page"));
    expect(cards, findsOneWidget);
    expect(router.state.uri.toString(), "/home");
    expect(pages(), hasLength(2));
    // Beside the entry, which is still there, and no bar of its own.
    expect(entry, findsOneWidget);
    expect(
      tester.getRect(cards).left,
      greaterThanOrEqualTo(tester.getRect(entry).right - 0.5),
    );
    expect(
      find.descendant(of: cards, matching: find.byType(Scaffold)),
      findsNothing,
    );

    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(cards, findsNothing);
    expect(entry, findsOneWidget);
    expect(pages(), hasLength(1));
  });

  iosTest("Activity on a tablet: the entry's party over the right side, "
      "the log held at the left with the entry's row tinted", (tester) async {
    await pump(tester, view: ipadAir, insets: FakeViewPadding.zero);
    await tester.tap(find.byKey(const Key("nav_button_activity")));
    await pumpRealAsync(tester, rounds: 6);
    await tester.pumpAndSettle();
    final entry = find.byKey(const Key("activity_detail_pane_e1"));
    expect(entry, findsOneWidget);
    final area = besideRail(tester);
    final listWidth = listWidthIn(tester, area);
    final list = listColumn(tester);
    expect(list.left, 0);
    expect(columnOf(tester, entry).left, closeTo(listWidth, 0.5));
    await tester.tap(
      find.descendant(
        of: entry,
        matching: find.byKey(const Key("activity_hero_party")),
      ),
    );
    await tester.pumpAndSettle();
    expect(trustPage, findsOneWidget);
    final page = columnOf(tester, trustPage);
    expect(page.left, closeTo(listWidth, 0.5));
    expect(page.right, closeTo(area.right, 0.5));
    expect(entry, findsNothing);
    expectBackIn(tester, page);
    // The log stays, the entry's row in it tinted.
    expect(listColumn(tester), list);
    final logRow = find.byType(ActivityCard).hitTestable();
    expect(logRow, findsOneWidget);
    expect(tester.widget<ActivityCard>(logRow).selected, isTrue);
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
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(trustPage, findsNothing);
    expect(columnOf(tester, entry).left, closeTo(listWidth, 0.5));
  });

  iosTest("tablet, Activity: the field always under the bar, the filter at "
      "the bar's right, no title; focused it searches, Cancel beside it "
      "and the filter gone", (tester) async {
    await pump(tester, view: ipadAir, insets: FakeViewPadding.zero);
    await tester.tap(find.byKey(const Key("nav_button_activity")));
    await pumpRealAsync(tester, rounds: 6);
    await tester.pumpAndSettle();
    final list = listColumn(tester);
    final field = find.byKey(const Key("activity_search_field"));
    final filter = find.byKey(const Key("activity_filter_button"));
    final cancel = find.byKey(const Key("activity_search_cancel"));
    expect(find.byKey(const Key("column_bar_title")), findsNothing);
    expect(find.byKey(const Key("activity_search_button")), findsNothing);
    expect(field, findsOneWidget);
    expect(cancel, findsNothing);
    // The filter at the right of the bar, under the capsule.
    final button = tester.getRect(filter);
    expect(button.right, closeTo(list.right - 4, 1));
    expect(button.top, greaterThanOrEqualTo(HomeCapsule.zone));
    // The field under it, 16 from the column's sides.
    final box = tester.getRect(
      find.ancestor(of: field, matching: find.byType(SearchInput)).first,
    );
    expect(box.left, closeTo(list.left + 16, 0.5));
    expect(box.right, closeTo(list.right - 16, 0.5));
    expect(box.height, HomeTabSearchField.height);
    expect(box.top, greaterThanOrEqualTo(button.bottom));

    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(cancel, findsOneWidget);
    expect(tester.getRect(cancel).left, greaterThan(box.left));
    expect(filter, findsNothing);
    expect(field, findsOneWidget);
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(cancel, findsNothing);
    expect(filter, findsOneWidget);
    expect(field, findsOneWidget);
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
    final settingsKept = find.byKey(
      const Key("more_pane_settings"),
      skipOffstage: false,
    );
    final helpKept = find.byKey(
      const Key("more_pane_need_help"),
      skipOffstage: false,
    );

    Future<void> openMore(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key("nav_button_more")));
      await tester.pumpAndSettle();
    }

    for (final (name, view, insets) in _tablets) {
      iosTest("$name: Taal over Instellingen at the right, the More list "
          "held; back to Instellingen", (tester) async {
        final router = await pump(tester, view: view, insets: insets);
        final area = besideRail(tester);
        await openMore(tester);
        final listWidth = listWidthIn(tester, area);
        final list = listColumn(tester);
        expect(list.left, 0);
        await tester.ensureVisible(languageRow);
        await tester.pumpAndSettle();
        final before = columnOf(tester, settingsPane);
        await tester.tap(languageRow);
        await tester.pumpAndSettle();
        expect(router.state.uri.toString(), "/home");
        expect(language, findsOneWidget);
        final page = columnOf(tester, language);
        expect(page.left, closeTo(listWidth, 0.5));
        expect(page.right, closeTo(area.right, 0.5));
        expect(settingsPane, findsNothing);
        expect(settingsKept, findsOneWidget);
        // The More list stays.
        expect(listColumn(tester), list);
        expect(
          find.byKey(const Key("open_settings_screen_button")).hitTestable(),
          findsOneWidget,
        );
        expectBackIn(tester, page);

        await tester.tap(back);
        await tester.pumpAndSettle();
        expect(language, findsNothing);
        expect(back, findsNothing);
        expect(columnOf(tester, settingsPane), before);
      });
    }

    for (final (name, view, insets) in _phonesSideways) {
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

    iosTest("phone sideways, developer mode: Debugging in the pane, a page "
        "of it beside it; back to the list", (tester) async {
      bridge.send(
        ClientPreferencesEvent(
          clientPreferences: ClientPreferences(developerMode: true),
        ),
      );
      final router = await pump(tester);
      await openMore(tester);
      final row = find.byKey(const Key("open_debug_button"));
      // Clear of the bar.
      await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      // In the pane, not on a page of its own; no arrow yet.
      expect(router.state.uri.toString(), "/home");
      expect(find.byType(DebugScreen), findsOneWidget);
      expect(back, findsNothing);

      final session = find.text("Start session");
      await Scrollable.ensureVisible(tester.element(session), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(session);
      await tester.pumpAndSettle();
      expect(find.byType(SessionHelperScreen), findsOneWidget);
      final left = tester.getRect(find.byType(DebugScreen));
      final right = tester.getRect(find.byType(SessionHelperScreen));
      expect(right.left, closeTo(left.right, 0.5));
      expect(right.width, closeTo(left.width, 0.5));
      expect(back, findsOneWidget);
      // The page at the right edge keeps clear of the camera's side: its
      // content ends where the screen's inset starts.
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      final inset = tester.view.padding.right / tester.view.devicePixelRatio;
      expect(inset, greaterThan(0));
      for (final field
          in find
              .descendant(
                of: find.byType(SessionHelperScreen),
                matching: find.byType(TextField),
              )
              .evaluate()) {
        expect(
          tester.getRect(find.byWidget(field.widget)).right,
          lessThanOrEqualTo(screen.width - inset),
        );
      }

      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.byType(SessionHelperScreen), findsNothing);
      expect(find.byType(DebugScreen), findsOneWidget);
    });

    iosTest("tablet, Hulp nodig?: an answer, then who helps further, each "
        "over the right side; the arrow goes back one page, Opgelost to "
        "Hulp nodig?", (tester) async {
      await pump(tester, view: ipadAir, insets: FakeViewPadding.zero);
      final area = besideRail(tester);
      await openMore(tester);
      final listWidth = listWidthIn(tester, area);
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
      final first = columnOf(tester, answer);
      expect(first.left, closeTo(listWidth, 0.5));
      expect(first.right, closeTo(area.right, 0.5));
      expect(helpPane, findsNothing);
      expect(helpKept, findsOneWidget);
      expectBackIn(tester, first);

      final notSolved = find.byKey(const Key("need_help_not_solved_button"));
      await tester.ensureVisible(notSolved);
      await tester.pumpAndSettle();
      await tester.tap(notSolved);
      await tester.pumpAndSettle();
      final yivi = find.byKey(const Key("need_help_yivi"));
      expect(yivi, findsOneWidget);
      // Who helps in the answer's place; the answer and Hulp nodig? out
      // of sight, the More list still there.
      final second = columnOf(tester, yivi);
      expect(second.left, closeTo(listWidth, 0.5));
      expect(second.right, closeTo(area.right, 0.5));
      expect(answer, findsNothing);
      expect(pin.hitTestable(), findsNothing);
      expect(
        find.byKey(const Key("open_need_help_button")).hitTestable(),
        findsOneWidget,
      );
      expectBackIn(tester, second);

      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(yivi, findsNothing);
      expect(columnOf(tester, answer), first);
      expectBackIn(tester, first);

      final solved = find.byKey(const Key("need_help_solved_button"));
      await tester.ensureVisible(solved);
      await tester.pumpAndSettle();
      await tester.tap(solved);
      await tester.pumpAndSettle();
      expect(answer, findsNothing);
      expect(helpPane, findsOneWidget);
      expect(columnOf(tester, helpPane).left, closeTo(listWidth, 0.5));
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

    iosTest("tablet: a help step opened on its route lands in the More "
        "tab's columns, over Hulp nodig?", (tester) async {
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
      // The answer over the right side, Hulp nodig? kept under it.
      final answer = find.byKey(const Key("need_help_answer"));
      expect(answer, findsOneWidget);
      final area = besideRail(tester);
      final column = columnOf(tester, answer);
      expect(column.left, closeTo(listWidthIn(tester, area), 0.5));
      expect(column.right, closeTo(area.right, 0.5));
      expect(helpPane, findsNothing);
      expect(helpKept, findsOneWidget);
      expectBackIn(tester, column);
      // The pin row tinted.
      final row = tester.widget<ListRow>(
        find.descendant(
          of: find.byKey(
            Key("need_help_problem_${HelpProblems.pin.id}"),
            skipOffstage: false,
          ),
          matching: find.byType(ListRow, skipOffstage: false),
          skipOffstage: false,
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

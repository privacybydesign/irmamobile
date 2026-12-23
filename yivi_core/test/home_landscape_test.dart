import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/client_preferences.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/event.dart";
import "package:yivi_core/src/providers/credentials_provider.dart";
import "package:yivi_core/src/providers/pane_selection_provider.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/data/card_transition/card_transition.dart";
import "package:yivi_core/src/screens/data/credential_detail/credential_detail_screen.dart";
import "package:yivi_core/src/screens/data/empty_data_pictures.dart";
import "package:yivi_core/src/screens/home/home_screen.dart";
import "package:yivi_core/src/screens/home/pane_handoffs.dart";
import "package:yivi_core/src/screens/home/widgets/empty_tab.dart";
import "package:yivi_core/src/screens/home/widgets/home_navigation.dart";
import "package:yivi_core/src/screens/home/widgets/home_tab.dart";
import "package:yivi_core/src/screens/need_help/need_help_screen.dart";
import "package:yivi_core/src/screens/session/issuance/sheet_card_title.dart";
import "package:yivi_core/src/screens/settings/settings_screen.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";
import "package:yivi_core/src/widgets/credential_card/card_attribute_list.dart";
import "package:yivi_core/src/widgets/input/search_input.dart";
import "package:yivi_core/src/widgets/layout/column_page.dart";

import "helpers/credential_factory.dart";
import "support/devices.dart";
import "support/ids.dart";
import "support/onboarding_v2_harness.dart";
import "support/platform.dart";

class _Bridge extends RecordingBridge {
  void send(Event event) => addEvent(event);
}

class _FixedOrder extends CredentialOrderController {
  _FixedOrder(this.items);

  final List<Credential> items;

  @override
  Future<List<Credential>> build() async => items;

  /// The card with [hash] deleted.
  void drop(String hash) => state = AsyncData([
    for (final c in items)
      if (c.hash != hash) c,
  ]);
}

final _wallet = [
  testCredential(type: pbdfPersonalData, hash: "personal"),
  testCredential(type: "pbdf.gemeente.address", hash: "address"),
  testCredential(type: pbdfEmail, hash: "email"),
];

// An iPhone 17 Pro on its side and upright, and an iPad.

void main() {
  late IrmaRepository repo;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel("irma.app/irma_mobile_bridge"),
          (_) async => null,
        );
    final bridge = _Bridge();
    repo = IrmaRepository(
      client: bridge,
      preferences: await freshPreferences(),
    );
    // What the Go core sends at start-up; Instellingen reads the developer
    // mode from it.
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

  /// [ms] of frames, 60 a second: the floating tab bar's drop is stepped
  /// once a frame.
  Future<void> frames(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  /// The home screen with the routes the panes hand over with, as in
  /// routing.dart.
  Future<GoRouter> pump(
    WidgetTester tester, {
    Size view = iphone16ProSideways,
    FakeViewPadding insets = iphoneSidewaysInsets,
    List<Credential>? wallet,
    bool settles = true,
  }) async {
    final cards = wallet ?? _wallet;
    size(tester, view, insets);
    addTearDown(tester.view.reset);
    // In the test's zone, so their events run while the test pumps.
    final router = await pumpRoutes(
      tester,
      repo: repo,
      initialLocation: "/home",
      // Above the navigator, as in the app: a card opens with its card
      // transition.
      appBuilder: (context, child) =>
          CardTransitions(child: child ?? const SizedBox.shrink()),
      overrides: [
        credentialsProvider.overrideWith(
          (ref) => Stream.value((credentials: cards, problematic: [])),
        ),
        credentialOrderControllerProvider.overrideWith(
          () => _FixedOrder(cards),
        ),
      ],
      routes: [
        ShellRoute(
          builder: (context, state, child) => child,
          routes: [
            GoRoute(
              path: "/home",
              builder: (context, state) => HomeScreen(),
              routes: [
                GoRoute(
                  path: "settings",
                  builder: (context, state) => morePageHandoff(
                    MorePage.settings,
                    const SettingsScreen(),
                  ),
                ),
                GoRoute(
                  path: "need_help",
                  builder: (context, state) => morePageHandoff(
                    MorePage.needHelp,
                    const NeedHelpScreen(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
    await settle(tester);
    if (settles) {
      await tester.pumpAndSettle();
    } else {
      await frames(tester, 1000);
    }
    return router;
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));

  // The cards by hash, and a tap on the strip of a card the next one
  // covers the rest of.
  final types = {for (final c in _wallet) c.hash: c.credentialId};
  Finder tile(String hash) => find.byKey(Key("${types[hash]}_tile"));
  Future<void> tapCard(WidgetTester tester, String hash) async {
    await tester.tapAt(tester.getTopLeft(tile(hash)) + const Offset(60, 20));
    await tester.pumpAndSettle();
  }

  // The top route, pushed ones included.
  String location(GoRouter router) => router.state.uri.toString();

  group("the frame", () {
    iosTest("sideways: the glass rail on the left, Scan loose in the "
        "corner, a line beside them", (tester) async {
      await pump(tester);
      expect(find.byType(HomeRail), findsOneWidget);
      expect(find.byType(HomeTabBar), findsNothing);
      expect(find.byKey(const Key("nav_rail_glass")), findsOneWidget);
      // In the safe area on the notch side; centred in the room above
      // Scan, 12 apart.
      final rail = tester.getRect(find.byType(HomeRail));
      expect(rail, const Rect.fromLTWH(62, 31.5, 75, 236));
      // Scan loose in the bottom-left corner, 16 from the bottom, as wide
      // as the rail.
      final scan = tester.getRect(find.byKey(const Key("nav_button_scanner")));
      expect(scan, const Rect.fromLTWH(62, 402 - 16 - 75, 75, 75));
      // The line 12 to the rail's right, the tab beyond it.
      final line = tester.getRect(find.byKey(const Key("home_rail_line")));
      expect(line, const Rect.fromLTWH(148, 0, 1, 402));
      // The list's narrow bar starts there, its … 4 in.
      final menu = tester.getRect(find.byKey(const Key("wallet_arrange")));
      expect(menu.left, line.right + 4);
      // The grey platter under the open tab, sliding to the one picked.
      final platter = find.byKey(const Key("nav_tab_platter"));
      expect(
        tester.getCenter(platter).dy,
        closeTo(
          tester.getCenter(find.byKey(const Key("nav_button_data"))).dy,
          1,
        ),
      );

      await tester.tap(find.byKey(const Key("nav_button_more")));
      await tester.pumpAndSettle();
      expect(container(tester).read(homeTabProvider), HomeTab.more);
      expect(
        tester.getCenter(platter).dy,
        closeTo(
          tester.getCenter(find.byKey(const Key("nav_button_more"))).dy,
          1,
        ),
      );
    });

    for (final (name, view, listWidth) in [
      ("upright", ipadAir, 320.0),
      ("sideways", ipadAirSideways, 400.0),
      ("13-inch sideways", const Size(1376, 1032), 400.0),
    ]) {
      iosTest("a tablet $name: the glass rail centred, 16 from the edge, "
          "the list $listWidth beside the details", (tester) async {
        await pump(tester, view: view, insets: FakeViewPadding.zero);
        expect(find.byType(HomeTabBar), findsNothing);
        final rail = tester.getRect(find.byType(HomeRail));
        expect(rail, Rect.fromLTWH(16, (view.height - 236) / 2, 75, 236));
        final scan = tester.getRect(
          find.byKey(const Key("nav_button_scanner")),
        );
        expect(scan, Rect.fromLTWH(16, view.height - 16 - 75, 75, 75));
        final line = tester.getRect(find.byKey(const Key("home_rail_line")));
        expect(line.left, 102);
        // The details beside the list.
        final pane = tester.getRect(
          find.byKey(const Key("credential_detail_pane_personal")),
        );
        expect(pane.left, closeTo(103 + listWidth, 1));
        expect(pane.right, view.width);
        // Its content at most 480 wide, in the middle.
        final content = tester.widget<ListView>(
          find.byKey(const Key("credential_detail_pane_personal")),
        );
        final padding = content.padding! as EdgeInsets;
        expect(pane.width - padding.horizontal, lessThanOrEqualTo(480));
        expect(padding.left, padding.right);
      });
    }

    androidTest("sideways on Android: the rail docked to the edge, Scan at "
        "its bottom, no line", (tester) async {
      await pump(tester);
      final rail = tester.getRect(find.byType(HomeRail));
      expect(rail.left, 0);
      // The cutout's inset inside it.
      expect(rail.width, 62 + HomeRail.dockedWidth);
      expect(find.byKey(const Key("nav_rail_glass")), findsNothing);
      expect(find.byKey(const Key("home_rail_line")), findsNothing);
      final menu = tester.getRect(find.byKey(const Key("wallet_arrange")));
      expect(menu.left, rail.right + 4);
      final scan = tester.getRect(find.byKey(const Key("nav_button_scanner")));
      expect(scan.width, HomeScanButton.railSize);
      expect(scan.bottom, 402 - 21 - 16);
      expect(rail.contains(scan.center), isTrue);
    });

    iosTest("upright on iOS: the bar floats, with Scan beside it", (
      tester,
    ) async {
      await pump(tester, view: iphone14, insets: iphoneUprightInsets);
      final bar = tester.getRect(find.byType(HomeTabBar));
      final capsule = tester.getRect(find.byKey(const Key("nav_tab_capsule")));
      final scan = tester.getRect(find.byKey(const Key("nav_button_scanner")));
      expect(bar.left, 21);
      expect(bar.right, iphone14.width - 21);
      expect(bar.bottom, iphone14.height - 21);
      expect(bar.height, HomeTabBar.floatingHeight);
      expect(HomeTabBar.floatingHeight, 62);
      // The capsule holds the tabs; Scan on its own at the right, 10 away.
      expect(capsule.left, 21);
      expect(capsule.height, 62);
      expect(capsule.contains(scan.center), isFalse);
      expect(scan.left, closeTo(capsule.right + 10, 0.5));
      expect(scan.right, closeTo(bar.right, 0.5));
      expect(scan.width, HomeScanButton.barSize);
      expect(scan.height, 62);
      // No line on the bar's edge on iOS.
      expect(find.byKey(const Key("nav_selected_line")), findsNothing);
      expect(HomeNavigation.bottomBarShown.value, isFalse);
    });

    androidTest("upright on Android: the bar docked under the buttons, the "
        "line under the tab picked", (tester) async {
      await pump(tester, view: iphone14, insets: iphoneUprightInsets);
      final bar = tester.getRect(find.byType(HomeTabBar));
      expect(bar.left, 0);
      expect(bar.right, iphone14.width);
      expect(bar.bottom, iphone14.height);
      expect(bar.height, HomeTabBar.dockedHeight + iphoneUprightInsets.bottom);
      // The frosted band behind the system's buttons stays away.
      expect(HomeNavigation.bottomBarShown.value, isTrue);

      final line = find.byKey(const Key("nav_selected_line"));
      double lineX() => tester.getCenter(line).dx;
      expect(
        lineX(),
        closeTo(
          tester.getCenter(find.byKey(const Key("nav_button_data"))).dx,
          1,
        ),
      );
      expect(tester.getTopLeft(line).dy, closeTo(bar.top + 1, 1));
      await tester.tap(find.byKey(const Key("nav_button_activity")));
      // The line slides there (the tab itself keeps loading).
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        lineX(),
        closeTo(
          tester.getCenter(find.byKey(const Key("nav_button_activity"))).dx,
          1,
        ),
      );
    });

    iosTest("upright: the tab bar stays the same bar to and from Data, so "
        "its platter slides there", (tester) async {
      await pump(tester, view: iphone14, insets: iphoneUprightInsets);
      final bar = tester.state(find.byType(HomeTabBar));
      final platter = find.byKey(const Key("nav_tab_platter"));
      double icon(String tab) => tester
          .getCenter(
            find.descendant(
              of: find.byKey(Key("nav_button_$tab")),
              matching: find.byType(TabIcon),
            ),
          )
          .dx;
      expect(tester.getCenter(platter).dx, closeTo(icon("data"), 1));

      await tester.tap(find.byKey(const Key("nav_button_activity")));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.state(find.byType(HomeTabBar)), same(bar));
      // On its way, not there at once.
      final x = tester.getCenter(platter).dx;
      expect(x, greaterThan(icon("data") + 1));
      expect(x, lessThan(icon("activity") - 1));
      await frames(tester, 1000);
      expect(tester.getCenter(platter).dx, closeTo(icon("activity"), 1));

      await tester.tap(find.byKey(const Key("nav_button_data")));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.state(find.byType(HomeTabBar)), same(bar));
      expect(tester.getCenter(platter).dx, greaterThan(icon("data") + 1));
    });

    iosTest("upright: sliding a finger along the tabs picks the one it lets "
        "go on, without haptics, also from above the bar", (tester) async {
      await pump(tester, view: iphone14, insets: iphoneUprightInsets);
      final ticks = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == "HapticFeedback.vibrate") ticks.add(call);
          return null;
        },
      );
      Offset at(String tab) =>
          tester.getCenter(find.byKey(Key("nav_button_$tab")));

      final finger = await tester.startGesture(at("data"));
      await tester.pump();
      for (final tab in ["activity", "notifications", "more"]) {
        await finger.moveTo(at(tab));
        await tester.pump();
      }
      // Nothing changes until the finger lets go.
      expect(container(tester).read(homeTabProvider), HomeTab.data);
      await finger.up();
      await tester.pump();
      expect(container(tester).read(homeTabProvider), HomeTab.more);
      expect(ticks, isEmpty);
      await tester.pump(const Duration(milliseconds: 400));

      // Up over the page the finger still picks the tab below it.
      final again = await tester.startGesture(at("more"));
      await tester.pump();
      await again.moveTo(at("more") - const Offset(0, 160));
      await tester.pump();
      await again.moveTo(at("activity") - const Offset(0, 160));
      await tester.pump();
      expect(ticks, isEmpty);
      await again.up();
      await tester.pump(const Duration(milliseconds: 400));
      expect(container(tester).read(homeTabProvider), HomeTab.activity);
    });

    iosTest("upright on iOS: every tab but Activity has a filled icon, the "
        "open one only its colour", (tester) async {
      await pump(tester, view: iphone14, insets: iphoneUprightInsets);
      Finder glyph(String tab, Type type) => find.descendant(
        of: find.byKey(Key("nav_button_$tab")),
        matching: find.byType(type),
      );
      // Activity keeps its outline clock.
      expect(tester.widget<Icon>(glyph("activity", Icon)).icon, Icons.history);
      expect(tester.widget<Icon>(glyph("data", Icon)).icon, Icons.person);
      expect(
        tester.widget<Icon>(glyph("notifications", Icon)).icon,
        Icons.notifications,
      );
      expect(tester.widget<Icon>(glyph("data", Icon)).size, 28);
      await tester.tap(find.byKey(const Key("nav_button_activity")));
      await tester.pump();
      await frames(tester, 1000);
      expect(tester.widget<Icon>(glyph("activity", Icon)).icon, Icons.history);
      expect(tester.widget<Icon>(glyph("data", Icon)).icon, Icons.person);
    });

    iosTest("upright on iOS: the platter is under the open tab, clear of "
        "the other labels", (tester) async {
      await pump(tester, view: iphone14, insets: iphoneUprightInsets);
      final platter = find.byKey(const Key("nav_tab_platter"));
      Rect part(String tab, Type type) => tester.getRect(
        find.descendant(
          of: find.byKey(Key("nav_button_$tab")),
          matching: find.byType(type),
        ),
      );
      const tabs = ["data", "activity", "notifications", "more"];
      for (final open in tabs) {
        await tester.tap(find.byKey(Key("nav_button_$open")));
        await tester.pump();
        await frames(tester, 1500);
        final rect = tester.getRect(platter);
        expect(rect.height, 52);
        expect(rect.center.dx, closeTo(part(open, TabIcon).center.dx, 1));
        for (final other in tabs.where((t) => t != open)) {
          // (A label's box has 0.5 to spare at either end.)
          expect(
            rect.overlaps(part(other, Text).deflate(1)),
            isFalse,
            reason: other,
          );
        }
      }
      // Data's and More's ends concentric with the capsule's.
      final capsule = tester.getRect(find.byKey(const Key("nav_tab_capsule")));
      expect(tester.getRect(platter).right, closeTo(capsule.right - 5, 0.5));
      // Icon (28) over label (13), in the middle top to bottom.
      for (final tab in tabs) {
        expect(part(tab, TabIcon).top, closeTo(capsule.top + 10.5, 0.5));
        expect(part(tab, Text).bottom, closeTo(capsule.bottom - 10.5, 0.5));
      }
    });

    iosTest("upright on iOS: the drop shows while a finger is down and is "
        "gone once it settled", (tester) async {
      await pump(tester, view: iphone14, insets: iphoneUprightInsets);
      // The bar itself is glass: the page blurred behind it.
      expect(find.byKey(const Key("nav_tab_glass")), findsOneWidget);
      final glass = find.byKey(const Key("nav_tab_drop"));
      expect(glass, findsNothing);
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(const Key("nav_button_data"))),
      );
      await tester.pump();
      await frames(tester, 200);
      expect(glass, findsOneWidget);
      // The capsule swells to 1.04, a touch past it first.
      double swell() => tester
          .widget<Transform>(find.byKey(const Key("nav_tab_capsule")))
          .transform
          .getMaxScaleOnAxis();
      expect(swell(), greaterThan(1.035));
      await frames(tester, 400);
      expect(swell(), closeTo(1.04, 0.002));
      await finger.moveTo(
        tester.getCenter(find.byKey(const Key("nav_button_notifications"))),
      );
      await tester.pump();
      await frames(tester, 200);
      expect(glass, findsOneWidget);
      await finger.up();
      // (Notifications keeps a spinner going: no pumpAndSettle.)
      await frames(tester, 1500);
      expect(glass, findsNothing);
      expect(container(tester).read(homeTabProvider), HomeTab.notifications);
    });

    iosTest("upright on iOS: a finger past More stretches the drop, never "
        "the bar", (tester) async {
      await pump(tester, view: iphone14, insets: iphoneUprightInsets);
      final capsule = find.byKey(const Key("nav_tab_capsule"));
      final rest = tester.getRect(capsule);
      Offset at(String tab) =>
          tester.getCenter(find.byKey(Key("nav_button_$tab")));

      final finger = await tester.startGesture(at("data"));
      await tester.pump();
      await finger.moveTo(at("notifications"));
      await tester.pump();
      await frames(tester, 300);
      expect(tester.getSize(capsule).width, rest.width);
      expect(tester.getRect(capsule).left, rest.left);

      // Over the Scan button, past More: the capsule keeps its size.
      await finger.moveTo(
        tester.getCenter(find.byKey(const Key("nav_button_scanner"))),
      );
      await tester.pump();
      await frames(tester, 300);
      expect(tester.getSize(capsule).width, rest.width);
      expect(tester.getRect(capsule).left, rest.left);
      await finger.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(capsule), rest);
      expect(container(tester).read(homeTabProvider), HomeTab.more);
    });

    iosTest("upright on iOS: a tab tapped far away: the drop glides there "
        "still swollen and shrinks back once it has arrived", (tester) async {
      await pump(tester, view: iphone14, insets: iphoneUprightInsets);
      final platter = find.byKey(const Key("nav_tab_platter"));
      double flat() => tester
          .widget<Opacity>(
            find.ancestor(of: platter, matching: find.byType(Opacity)).first,
          )
          .opacity;
      double icon(String tab) =>
          tester.getCenter(find.byKey(Key("nav_button_$tab"))).dx;
      final from = icon("data");
      final to = icon("more");

      await tester.tap(find.byKey(const Key("nav_button_more")));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      // On its way, swollen: the flat platter has faded out.
      final x = tester.getCenter(platter).dx;
      expect(x, greaterThan(from + 10));
      expect(x, lessThan(to - 10));
      expect(flat(), lessThan(0.3));

      await tester.pumpAndSettle();
      // More's platter keeps 5 in from the capsule's end.
      expect(tester.getCenter(platter).dx, closeTo(to, 3));
      expect(flat(), 1);
      expect(container(tester).read(homeTabProvider), HomeTab.more);
    });

    iosTest("upright on iOS: a finger down lifts the platter where it is; "
        "held, the lens goes to its tab, picked only as it lets go", (
      tester,
    ) async {
      await pump(tester, view: iphone14, insets: iphoneUprightInsets);
      final platter = find.byKey(const Key("nav_tab_platter"));
      double flat() => tester
          .widget<Opacity>(
            find.ancestor(of: platter, matching: find.byType(Opacity)).first,
          )
          .opacity;
      double icon(String tab) => tester
          .getCenter(
            find.descendant(
              of: find.byKey(Key("nav_button_$tab")),
              matching: find.byType(TabIcon),
            ),
          )
          .dx;
      final rest = tester.getRect(platter);

      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(const Key("nav_button_notifications"))),
      );
      await tester.pump();
      await frames(tester, 80);
      // Lifted on Data: clear, larger, still there.
      expect(flat(), lessThan(0.5));
      expect(tester.getCenter(platter).dx, closeTo(icon("data"), 1));
      expect(tester.getSize(platter).height, greaterThan(rest.height + 4));
      // Held: off to Notifications, not picked yet.
      await frames(tester, 1200);
      expect(tester.getCenter(platter).dx, closeTo(icon("notifications"), 2));
      expect(container(tester).read(homeTabProvider), HomeTab.data);
      await finger.up();
      await tester.pump();
      expect(container(tester).read(homeTabProvider), HomeTab.notifications);
      await frames(tester, 1000);
      expect(flat(), 1);
    });

    iosTest("upright on iOS: landing, the lens squishes from its back and "
        "settles into the platter", (tester) async {
      await pump(tester, view: iphone14, insets: iphoneUprightInsets);
      final platter = find.byKey(const Key("nav_tab_platter"));
      double icon(String tab) => tester
          .getCenter(
            find.descendant(
              of: find.byKey(Key("nav_button_$tab")),
              matching: find.byType(TabIcon),
            ),
          )
          .dx;

      final start = tester.getSize(platter).width;
      await tester.tap(find.byKey(const Key("nav_button_more")));
      await tester.pump();
      // Setting off: lifted, its front pulled ahead.
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getSize(platter).width, greaterThan(start + 12));
      // Landing: narrower than it is once settled, and taller.
      var narrowest = double.infinity;
      for (var t = 0; t < 700; t += 16) {
        await tester.pump(const Duration(milliseconds: 16));
        final rect = tester.getRect(platter);
        if ((rect.center.dx - icon("more")).abs() < 8 &&
            rect.width < narrowest) {
          narrowest = rect.width;
        }
      }
      await tester.pumpAndSettle();
      final rest = tester.getRect(platter);
      expect(rest.height, 52);
      expect(narrowest, lessThan(rest.width - 2));
      expect(rest.center.dx, closeTo(icon("more"), 3));
    });

    iosTest("upright on iOS: Scan stays tappable beside the bar", (
      tester,
    ) async {
      await pump(tester, view: iphone14, insets: iphoneUprightInsets);
      final scan = find.byKey(const Key("nav_button_scanner"));
      final hit = tester.hitTestOnBinding(tester.getCenter(scan));
      final button = tester.renderObject(scan);
      expect(hit.path.any((e) => e.target == button), isTrue);
    });

    iosTest("upright on iOS with Reduce motion: no drop, the platter goes "
        "to the tab under the finger at once", (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pump(tester, view: iphone14, insets: iphoneUprightInsets);
      final platter = find.byKey(const Key("nav_tab_platter"));
      double icon(String tab) => tester
          .getCenter(
            find.descendant(
              of: find.byKey(Key("nav_button_$tab")),
              matching: find.byType(TabIcon),
            ),
          )
          .dx;
      final capsule = find.byKey(const Key("nav_tab_capsule"));
      final rest = tester.getRect(capsule);
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(const Key("nav_button_data"))),
      );
      await tester.pump();
      await finger.moveTo(
        tester.getCenter(find.byKey(const Key("nav_button_notifications"))),
      );
      await tester.pump();
      expect(tester.getCenter(platter).dx, closeTo(icon("notifications"), 1));
      expect(find.byKey(const Key("nav_tab_drop")), findsNothing);
      // No swell, no stretch, even past More.
      await finger.moveTo(
        tester.getCenter(find.byKey(const Key("nav_button_scanner"))),
      );
      await tester.pump();
      expect(tester.getRect(capsule), rest);
      await finger.up();
      await tester.pump();
      expect(tester.getCenter(platter).dx, closeTo(icon("more"), 1));
      expect(container(tester).read(homeTabProvider), HomeTab.more);
    });

    iosTest("upright: the tab bar, no rail", (tester) async {
      await pump(tester, view: iphone14, insets: iphoneUprightInsets);
      expect(find.byType(HomeTabBar), findsOneWidget);
      expect(find.byType(HomeRail), findsNothing);
    });
  });

  group("data", () {
    iosTest("the list beside the pane; a tap opens the card in the pane, "
        "and it slides out of the stack", (tester) async {
      final router = await pump(tester);
      // The first card until one is picked.
      expect(
        find.byKey(const Key("credential_detail_pane_personal")),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key("credential_detail_compact_header")),
        findsOneWidget,
      );
      final pane = tester.getRect(
        find.byKey(const Key("credential_detail_pane_personal")),
      );
      // The list: 41.5 % of the room beside the rail and its line (288 of
      // content), with 16 on either side.
      expect(pane.left, closeTo(62 + HomeRail.width + 12 + 288 + 32, 1));
      // The pane reaches the edge; its content keeps clear of the Dynamic
      // Island.
      expect(pane.right, 874);
      final content = tester.widget<ListView>(
        find.byKey(const Key("credential_detail_pane_personal")),
      );
      expect(content.padding, const EdgeInsets.fromLTRB(20, 20, 62, 20 + 21));

      // By the centre: the open card also tilts a little.
      double left(String hash) => tester.getCenter(tile(hash)).dx;
      final rest = left("address");
      expect(left("personal") - rest, closeTo(16, 0.5));

      await tapCard(tester, "address");
      expect(location(router), "/home");
      expect(container(tester).read(selectedCardProvider), "address");
      expect(
        find.byKey(const Key("credential_detail_pane_address")),
        findsOneWidget,
      );
      expect(left("address") - left("personal"), closeTo(16, 0.5));
    });

    iosTest("in the list, the row in the pane is tinted", (tester) async {
      await pump(tester);
      container(tester).read(walletViewProvider.notifier).set(WalletView.list);
      await tester.pumpAndSettle();
      Color? fill(String hash) => tester
          .widget<Material>(
            find
                .ancestor(of: tile(hash), matching: find.byType(Material))
                .first,
          )
          .color;
      Color? chevron(String hash) => tester
          .widget<Icon>(
            find.descendant(
              of: tile(hash),
              matching: find.byIcon(Icons.chevron_right),
            ),
          )
          .color;
      container(tester).read(selectedCardProvider.notifier).select("address");
      await tester.pumpAndSettle();
      expect(fill("address"), isNot(fill("personal")));
      expect(chevron("address"), isNot(chevron("personal")));

      container(tester).read(selectedCardProvider.notifier).select("personal");
      await tester.pumpAndSettle();
      expect(fill("personal"), isNot(fill("address")));
    });

    iosTest("the open card tilts a little to the right", (tester) async {
      await pump(tester);
      final turned = tester
          .widgetList<Transform>(
            find.ancestor(
              of: tile("personal"),
              matching: find.byType(Transform),
            ),
          )
          .map((t) => t.transform.getRotation().entry(1, 0))
          .where((sin) => sin.abs() > 0.001);
      // Clockwise: about 2 degrees.
      expect(turned.single, closeTo(0.035, 0.002));
      final straight = tester
          .widgetList<Transform>(
            find.ancestor(
              of: tile("address"),
              matching: find.byType(Transform),
            ),
          )
          .where((t) => t.transform.getRotation().entry(1, 0).abs() > 0.001);
      expect(straight, isEmpty);
    });

    iosTest("a card that opens out of view comes to the middle", (
      tester,
    ) async {
      await pump(tester);
      final view = tester.getRect(find.byKey(const Key("wallet_scroll")));
      // The last card: its foot is under the bottom edge (45 for the
      // home indicator and the room under the list).
      final was = tester.getRect(tile("email"));
      expect(was.bottom, greaterThan(view.bottom - 45));
      // Picked elsewhere (among the cards of its type in the pane).
      container(tester).read(selectedCardProvider.notifier).select("email");
      await tester.pumpAndSettle();
      final card = tester.getRect(tile("email"));
      expect(card.top, lessThan(was.top));
      // All in view (its tilt reaches a few points further).
      expect(card.bottom, lessThanOrEqualTo(view.bottom - 45 + 6));
      // A card all in view does not move the list.
      final before = tester.getCenter(tile("address")).dy;
      container(tester).read(selectedCardProvider.notifier).select("address");
      await tester.pumpAndSettle();
      expect(tester.getCenter(tile("address")).dy, closeTo(before, 1));
    });

    iosTest("beside a side panel the card in the pane keeps its shape", (
      tester,
    ) async {
      // An iPhone Duo unfolded, held sideways: the control bar at the right.
      await pump(
        tester,
        view: unfoldedSideways,
        insets: unfoldedSidewaysInsets,
      );
      final art = find.descendant(
        of: find.byKey(const Key("credential_detail_pane_personal")),
        matching: find.byType(CredentialCardArt),
      );
      final card = tester.getSize(art.first);
      expect(
        card.width / card.height,
        moreOrLessEquals(CredentialCardArt.aspectRatio, epsilon: 0.01),
      );
    });

    iosTest("the pane shows the picked card; when it is deleted, the "
        "first card", (tester) async {
      await pump(tester);
      await tapCard(tester, "address");
      expect(
        find.byKey(const Key("credential_detail_pane_address")),
        findsOneWidget,
      );
      (container(tester).read(credentialOrderControllerProvider.notifier)
              as _FixedOrder)
          .drop("address");
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key("credential_detail_pane_address")),
        findsNothing,
      );
      expect(
        find.byKey(const Key("credential_detail_pane_personal")),
        findsOneWidget,
      );
    });

    iosTest("the details pane does not rebuild per letter when no field "
        "was found", (tester) async {
      await pump(tester);
      final list = find.descendant(
        of: find.byKey(const Key("credential_detail_pane_personal")),
        matching: find.byType(CardAttributeList),
      );
      final before = tester.widget(list);
      // Held sideways the bar's search button swaps it for the field.
      await tester.tap(find.byKey(const Key("data_search_button")));
      await tester.pumpAndSettle();
      // Every card is called "Test credential": found by its name, not by
      // a field.
      for (final typed in ["t", "te", "tes", "test"]) {
        await tester.enterText(find.byKey(const Key("search_field")), typed);
        await tester.pumpAndSettle();
      }
      expect(
        find.byKey(const Key("credential_detail_pane_personal")),
        findsOneWidget,
      );
      expect(identical(tester.widget(list), before), isTrue);
    });

    iosTest("on a tablet the open card slides out of the stack too", (
      tester,
    ) async {
      await pump(tester, view: ipadAirSideways, insets: FakeViewPadding.zero);
      // By the centre: the open card also tilts a little.
      double left(String hash) => tester.getCenter(tile(hash)).dx;
      expect(left("personal") - left("address"), closeTo(16, 0.5));
    });
  });

  group("the list column", () {
    Finder barTitle(String text) => find.byWidgetPredicate(
      (w) =>
          w is Text && w.key == const Key("column_bar_title") && w.data == text,
    );

    for (final (name, view, insets) in [
      ("phone sideways", iphone16ProSideways, iphoneSidewaysInsets),
      ("tablet upright", ipadAir, FakeViewPadding.zero),
      ("tablet sideways", ipadAirSideways, FakeViewPadding.zero),
    ]) {
      iosTest("$name, Data: a narrow bar with the title, … at its "
          "left, search and + at its right; no count line", (tester) async {
        await pump(tester, view: view, insets: insets);
        expect(barTitle("Data"), findsOneWidget);
        expect(find.byType(SearchInput), findsNothing);
        final title = tester.getRect(find.byKey(const Key("column_bar_title")));
        final line = tester.getRect(find.byKey(const Key("home_rail_line")));
        final pane = tester.getRect(
          find.byKey(const Key("credential_detail_pane_personal")),
        );
        // In the middle of the list column, 8 under the top.
        expect(title.center.dx, closeTo((line.right + pane.left) / 2, 1));
        expect(title.center.dy, closeTo(8 + 22, 1));
        final menu = tester.getRect(find.byKey(const Key("wallet_arrange")));
        final search = tester.getRect(
          find.byKey(const Key("data_search_button")),
        );
        final add = tester.getRect(find.byKey(const Key("data_tab_add_data")));
        expect(menu.right, lessThan(title.left));
        expect(search.left, greaterThan(title.right));
        expect(add.left, greaterThan(search.right - 1));
        expect(find.text("3 cards"), findsNothing);

        // Search swaps the bar for the field, Cancel back.
        await tester.tap(find.byKey(const Key("data_search_button")));
        await tester.pumpAndSettle();
        expect(find.byType(SearchInput), findsOneWidget);
        expect(find.byKey(const Key("column_bar_title")), findsNothing);
        final field = tester.getRect(find.byType(SearchInput));
        expect(field.left, greaterThan(line.right));
        expect(field.right, lessThan(pane.left));
        await tester.tap(find.byKey(const Key("data_search_cancel")));
        await tester.pumpAndSettle();
        expect(barTitle("Data"), findsOneWidget);
      });
    }

    iosTest("phone sideways: the view menu in two columns", (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const Key("wallet_arrange")));
      await tester.pumpAndSettle();
      final stack = tester.getRect(find.byKey(const Key("wallet_view_stack")));
      final byName = tester.getRect(
        find.byKey(const Key("wallet_arrange_name")),
      );
      expect(byName.left, greaterThan(stack.right - 1));
      expect(byName.top, closeTo(stack.top, 1));
      // All of it on the screen.
      expect(byName.right, lessThanOrEqualTo(874 - 16));
    });

    for (final (name, view, insets) in [
      ("phone sideways", iphone16ProSideways, iphoneSidewaysInsets),
      ("tablet upright", ipadAir, FakeViewPadding.zero),
      ("tablet sideways", ipadAirSideways, FakeViewPadding.zero),
    ]) {
      iosTest("$name, Activity, Notifications, More: the title in "
          "the narrow bar", (tester) async {
        await pump(tester, view: view, insets: insets);
        // Nothing in Activity or Notifications yet: the title alone, over
        // the empty tab (whose picture moves on and on).
        for (final (tab, title) in [
          ("activity", "Activity"),
          ("notifications", "Notifications"),
          ("more", "More"),
        ]) {
          await tester.tap(find.byKey(Key("nav_button_$tab")));
          await frames(tester, 600);
          expect(barTitle(title), findsOneWidget);
          expect(find.byType(SearchInput), findsNothing);
        }
        // More: the list under the bar, beside its pane.
        expect(find.byKey(const Key("more_pane_settings")), findsOneWidget);
        expect(
          tester
              .getTopLeft(find.byKey(const Key("open_settings_screen_button")))
              .dy,
          greaterThan(52),
        );
      });
    }

    for (final (name, view, insets) in [
      ("phone sideways", iphone16ProSideways, iphoneSidewaysInsets),
      ("tablet upright", ipadAir, FakeViewPadding.zero),
      ("tablet sideways", ipadAirSideways, FakeViewPadding.zero),
    ]) {
      iosTest("$name, no cards: no panes, the picture and its words in the "
          "middle beside the rail", (tester) async {
        await pump(
          tester,
          view: view,
          insets: insets,
          wallet: const [],
          // The picture moves on and on.
          settles: false,
        );
        expect(barTitle("Data"), findsOneWidget);
        expect(find.byKey(const Key("data_tab_add_data")), findsOneWidget);
        expect(find.byKey(const Key("data_search_button")), findsNothing);
        final line = tester.getRect(find.byKey(const Key("home_rail_line")));
        final words = tester.getRect(find.byType(EmptyTabWords));
        // In the middle of the room beside the rail, clear of the bar.
        final right = view.width - (insets.right > 16 ? insets.right : 16);
        final roomLeft = line.right + 16;
        expect(words.center.dx, closeTo((roomLeft + right) / 2, 2));
        expect(words.top, greaterThan(52));
        // Phone sideways: the words beside the picture.
        final picture = tester.getRect(find.byType(EmptyDataPicture));
        final title = tester.getRect(find.text("No data yet"));
        if (view == iphone16ProSideways) {
          expect(title.left, greaterThan(picture.right));
        } else {
          expect(title.top, greaterThan(picture.bottom));
        }
      });
    }
  });

  group("a pinned bar in every column", () {
    Finder inPane(Finder pane, Finder what) =>
        find.descendant(of: pane, matching: what);

    for (final (name, view, insets) in [
      ("phone sideways", iphone16ProSideways, iphoneSidewaysInsets),
      ("tablet upright", ipadAir, FakeViewPadding.zero),
      ("tablet sideways", ipadAirSideways, FakeViewPadding.zero),
    ]) {
      iosTest("$name, card details: scrolled, the bar gets its edge, then "
          "the small card and its name", (tester) async {
        // Fields enough to scroll on a tablet too.
        await pump(
          tester,
          view: view,
          insets: insets,
          wallet: [
            testCredential(
              type: pbdfPersonalData,
              hash: "personal",
              attributes: [
                for (var i = 0; i < 30; i++)
                  Attribute(
                    claimPath: ["field$i"],
                    displayName: "Field $i",
                    value: AttributeValue(
                      type: AttributeType.string,
                      string: "value $i",
                    ),
                  ),
              ],
            ),
          ],
        );
        final pane = find.byType(ColumnPage);
        expect(pane, findsOneWidget);
        final compact = inPane(
          pane,
          find.byKey(const Key("column_page_compact_title")),
        );
        final band = inPane(pane, find.byKey(const Key("scroll_edge_band")));
        expect(compact, findsNothing);
        expect(band, findsNothing);
        // The bar spans the column, 8 under its top.
        final bar = tester.getRect(
          inPane(pane, find.byKey(const Key("column_page_bar"))),
        );
        final column = tester.getRect(pane);
        expect(bar.left, column.left);
        expect(bar.top, column.top + 8);
        expect(bar.height, 44);

        await tester.drag(
          find.byKey(const Key("credential_detail_pane_personal")),
          const Offset(0, -400),
        );
        await tester.pumpAndSettle();
        expect(band, findsOneWidget);
        expect(compact, findsOneWidget);
        expect(
          tester.getCenter(compact).dx,
          closeTo(column.center.dx - (view == iphone16ProSideways ? 31 : 0), 1),
        );
        expect(
          find.descendant(of: compact, matching: find.byType(SheetCardTitle)),
          findsOneWidget,
        );
      });
    }

    iosTest("tablet: the card's name 28, the card 14 lower", (tester) async {
      await pump(tester, view: ipadAirSideways, insets: FakeViewPadding.zero);
      final content = tester.widget<ListView>(
        find.byKey(const Key("credential_detail_pane_personal")),
      );
      expect((content.padding! as EdgeInsets).top, 24 + 14);
    });

    iosTest("More: Settings in the pane gets its title in the bar once its "
        "own has scrolled under it", (tester) async {
      await pump(tester, view: ipadAir, insets: FakeViewPadding.zero);
      await tester.tap(find.byKey(const Key("nav_button_more")));
      await tester.pumpAndSettle();
      final pane = find.byType(ColumnPage);
      final compact = inPane(
        pane,
        find.byKey(const Key("column_page_compact_title")),
      );
      expect(compact, findsNothing);
      await tester.drag(
        find.byKey(const Key("more_pane_settings")),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: compact, matching: find.text("Settings")),
        findsOneWidget,
      );
    });
  });

  group("turning the phone", () {
    testWidgets(
      "upright to sideways: a card open from the stack moves into the pane",
      (tester) async {
        final router = await pump(
          tester,
          view: iphone14,
          insets: iphoneUprightInsets,
        );
        await tapCard(tester, "address");
        expect(location(router), "/home");
        expect(find.byType(CredentialDetailScreen), findsOneWidget);

        size(tester, iphone16ProSideways, iphoneSidewaysInsets);
        await tester.pump();
        await tester.pump();
        await tester.pumpAndSettle();
        expect(container(tester).read(selectedCardProvider), "address");
        expect(container(tester).read(homeTabProvider), HomeTab.data);
        expect(
          find.byKey(const Key("credential_detail_pane_address")),
          findsOneWidget,
        );
        expect(find.byType(CredentialDetailScreen), findsNothing);
        expect(
          CardTransitionScope.maybeOf(
            tester.element(find.byType(HomeScreen)),
          )?.current.value,
          isNull,
        );

        // Upright again: the list, not the card open again.
        size(tester, iphone14, iphoneUprightInsets);
        await tester.pump();
        await tester.pump();
        await tester.pumpAndSettle();
        expect(find.byType(CredentialDetailScreen), findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    iosTest("sideways to upright: the list, never the picked card's "
        "page", (tester) async {
      final router = await pump(tester);
      await tapCard(tester, "email");
      expect(container(tester).read(selectedCardProvider), "email");

      size(tester, iphone14, iphoneUprightInsets);
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(location(router), "/home");
      expect(find.byType(CredentialDetailScreen), findsNothing);
    });

    iosTest("Instellingen open upright moves into the More pane", (
      tester,
    ) async {
      final router = await pump(
        tester,
        view: iphone14,
        insets: iphoneUprightInsets,
      );
      router.go("/home/settings");
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);

      size(tester, iphone16ProSideways, iphoneSidewaysInsets);
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(location(router), "/home");
      expect(container(tester).read(homeTabProvider), HomeTab.more);
      expect(find.byKey(const Key("more_pane_settings")), findsOneWidget);
    });
  });

  group("more", () {
    iosTest("Instellingen in the pane; Hulp nodig? switches", (tester) async {
      final router = await pump(tester);
      await tester.tap(find.byKey(const Key("nav_button_more")));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("more_pane_settings")), findsOneWidget);

      await tester.tap(find.byKey(const Key("open_need_help_button")));
      await tester.pumpAndSettle();
      expect(location(router), "/home");
      expect(find.byKey(const Key("more_pane_need_help")), findsOneWidget);
    });
  });
}

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_riverpod/misc.dart" show Override;
import "package:flutter_test/flutter_test.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/providers/credentials_provider.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/data/card_transition/card_transition.dart";
import "package:yivi_core/src/screens/data/card_transition/card_transition_layer.dart";
import "package:yivi_core/src/screens/data/credential_detail/credential_detail_screen.dart";
import "package:yivi_core/src/screens/data/data_tab.dart";
import "package:yivi_core/src/widgets/credential_card/attribute_groups/attribute_group.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";

import "helpers/credential_factory.dart";
import "support/card_details_host.dart";
import "support/onboarding_v2_harness.dart";

class _FixedOrder extends CredentialOrderController {
  _FixedOrder(this.items);

  final List<Credential> items;

  @override
  Future<List<Credential>> build() async => items;
}

final _address = testCredential(
  type: "type.address",
  hash: "address",
  name: "Address",
  issuerName: "Gov",
  attributes: [
    stringAttr("Label", "Home"),
    stringAttr("Street", "Oudegracht"),
    stringAttr("City", "Utrecht"),
    stringAttr("Municipality", "Utrecht"),
  ],
);
final _personal = testCredential(
  type: "type.personal",
  hash: "personal",
  name: "Personal data",
  issuerName: "Gov",
  attributes: [
    stringAttr("Label", "Mine"),
    stringAttr("BSN", "999999990"),
    boolAttr("Over 18", true),
  ],
);
final _student = testCredential(
  type: "type.student",
  hash: "student",
  name: "Student card",
  issuerName: "Utrecht University",
  attributes: [stringAttr("Label", "Uni"), stringAttr("Number", "6123456")],
);
final _work = testCredential(
  type: "type.work",
  hash: "work",
  name: "Work address",
  issuerName: "Yivi",
  attributes: [
    stringAttr("Label", "Office"),
    stringAttr("Address", "a@utrecht.nl"),
  ],
);
// The first field is what the row shows under the name (the instance hint),
// so it is one no test searches for.
final _wallet = [_address, _personal, _student, _work];

void main() {
  late IrmaRepository repo;

  setUp(() async {
    repo = IrmaRepository(
      client: RecordingBridge(),
      preferences: await freshPreferences(),
    );
  });
  tearDown(() => repo.close());

  group("searching the data tab", () {
    Future<void> pump(WidgetTester tester, {double height = 1200}) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(390, height);
      addTearDown(tester.view.reset);
      await pumpHome(
        tester,
        repo: repo,
        overrides: [
          credentialsProvider.overrideWith(
            (ref) => Stream.value((credentials: _wallet, problematic: [])),
          ),
          credentialOrderControllerProvider.overrideWith(
            () => _FixedOrder(_wallet),
          ),
        ],
        home: DataTab(),
      );
      await settle(tester);
      await tester.pumpAndSettle();
    }

    Future<void> search(WidgetTester tester, String query) async {
      final field = find.byKey(const Key("search_field"));
      // Under the large title the field is a button that starts the search,
      // with the field to type in up in the bar.
      final typing = find.descendant(
        of: field,
        matching: find.byType(EditableText),
      );
      if (typing.evaluate().isEmpty) {
        await tester.tap(field);
        await tester.pumpAndSettle();
      }
      await tester.enterText(field, query);
      await tester.pumpAndSettle();
    }

    Finder tile(Credential c) => find.byKey(Key("${c.credentialId}_tile"));

    /// The cards shown, top to bottom.
    List<Credential> shown(WidgetTester tester) =>
        _wallet.where((c) => tile(c).evaluate().isNotEmpty).toList()..sort(
          (a, b) => tester
              .getTopLeft(tile(a))
              .dy
              .compareTo(tester.getTopLeft(tile(b)).dy),
        );

    Finder matchLine(Credential c) => find.descendant(
      of: tile(c),
      matching: find.byKey(const Key("search_match_line")),
    );

    String matchText(WidgetTester tester, Credential c) =>
        tester.widget<Text>(matchLine(c)).textSpan!.toPlainText();

    testWidgets("in the stack, results are list rows; Cancel brings the "
        "stack back", (tester) async {
      await pump(tester);
      await pickView(tester, "stack");
      await tester.pumpAndSettle();

      await search(tester, "utrecht");
      // The issuer hit first, then the cards found by a value, in order.
      expect(shown(tester), [_student, _address, _work]);
      expect(find.byKey(const Key("wallet_arrange")), findsNothing);
      expect(find.byKey(const Key("wallet_view_stack")), findsNothing);
      // Rows: one under the other, all as wide.
      expect(
        tester.getSize(tile(_student)).width,
        tester.getSize(tile(_address)).width,
      );

      // Cleared, it is still the search: every card, as a row.
      await search(tester, "");
      expect(find.byKey(const Key("wallet_arrange")), findsNothing);
      expect(shown(tester), hasLength(_wallet.length));

      await tester.tap(find.byKey(const Key("data_search_cancel")));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("wallet_arrange")), findsOneWidget);
      expect(find.byKey(const Key("data_tab_add_data")), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(DataTab)),
      );
      expect(container.read(walletViewProvider), WalletView.stack);
    });

    testWidgets("one menu, behind … in the bar's top left, picks the view "
        "and arranges", (tester) async {
      await pump(tester);
      final bar = tester.getRect(find.byKey(const Key("data_tab_add_data")));
      final menu = tester.getRect(find.byKey(const Key("wallet_arrange")));
      // On the bar's row, at its left; the large title under it.
      expect(menu.center.dy, closeTo(bar.center.dy, 1));
      expect(menu.left, 16);
      expect(
        tester.getTopLeft(find.text("Your data")).dy,
        greaterThan(menu.bottom),
      );
      await pickView(tester, "grid");
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(DataTab)),
      );
      expect(container.read(walletViewProvider), WalletView.grid);

      // The view shown is ticked; Arrange is in the same menu.
      await tester.tap(find.byKey(const Key("wallet_arrange")));
      await tester.pumpAndSettle();
      bool ticked(String view) => find
          .descendant(
            of: find.byKey(Key("wallet_view_$view")),
            matching: find.byIcon(Icons.check),
          )
          .evaluate()
          .isNotEmpty;
      expect(ticked("grid"), isTrue);
      expect(ticked("stack"), isFalse);
      expect(find.byKey(const Key("wallet_arrange_name")), findsOneWidget);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
    });

    testWidgets("the bar: + always, search once the field has gone under it, "
        "and the small title with the large one gone", (tester) async {
      await pump(tester, height: 420);
      await pickView(tester, "list");
      await tester.pumpAndSettle();
      double opacityOf(Finder f) => tester
          .widget<Opacity>(
            find.ancestor(of: f, matching: find.byType(Opacity)).first,
          )
          .opacity;
      final searchButton = find.byKey(const Key("data_search_button"));
      expect(find.byKey(const Key("data_tab_add_data")), findsOneWidget);
      expect(opacityOf(searchButton), 0);
      expect(
        tester
            .widget<Opacity>(find.byKey(const Key("tab_small_title")))
            .opacity,
        0,
      );

      await tester.drag(
        find.byKey(const Key("wallet_scroll")),
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(opacityOf(searchButton), 1);
      expect(
        tester
            .widget<Opacity>(find.byKey(const Key("tab_small_title")))
            .opacity,
        1,
      );

      // The bar's search button starts the search too.
      await tester.tap(searchButton);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("data_search_cancel")), findsOneWidget);
    });

    testWidgets("a tap in the field switches to the search at once, with "
        "Cancel in place of Add", (tester) async {
      await pump(tester);
      await pickView(tester, "stack");
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("data_search_cancel")), findsNothing);

      await tester.tap(find.byKey(const Key("search_field")));
      await tester.pumpAndSettle();
      // Nothing typed yet: every card, as list rows, nothing to arrange.
      expect(find.byKey(const Key("data_search_cancel")), findsOneWidget);
      expect(find.byKey(const Key("data_tab_add_data")), findsNothing);
      expect(find.byKey(const Key("wallet_arrange")), findsNothing);
      expect(shown(tester), hasLength(_wallet.length));
      expect(
        tester.getSize(tile(_student)).width,
        tester.getSize(tile(_address)).width,
      );

      // Putting the keyboard away keeps the search; Cancel ends it.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("data_search_cancel")), findsOneWidget);

      await tester.tap(find.byKey(const Key("data_search_cancel")));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("data_search_cancel")), findsNothing);
      expect(find.byKey(const Key("wallet_arrange")), findsOneWidget);
    });

    testWidgets("a card opened while typing gives the keyboard back on "
        "return; opened after the keyboard went, not", (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1200);
      addTearDown(tester.view.reset);
      await pumpRoutes(
        tester,
        repo: repo,
        initialLocation: "/home",
        // Above the navigator, as in the app: a row opens with its card
        // transition, over the tab.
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
        routes: [
          GoRoute(
            path: "/home",
            builder: (_, _) => Scaffold(
              // As the home screen: the keyboard does not squeeze the tab.
              resizeToAvoidBottomInset: false,
              body: Stack(
                children: [
                  Positioned.fill(child: DataTab()),
                  const Positioned.fill(child: OpenCardLayer()),
                ],
              ),
            ),
          ),
        ],
      );
      await settle(tester);
      await tester.pumpAndSettle();
      bool focused() => tester
          .widget<EditableText>(
            find.descendant(
              of: find.byKey(const Key("search_field")),
              matching: find.byType(EditableText),
            ),
          )
          .focusNode
          .hasFocus;

      Future<void> openAndReturn() async {
        await tester.tap(tile(_address));
        await tester.pumpAndSettle();
        expect(find.byType(CredentialDetailScreen), findsOneWidget);
        tester.view.resetViewInsets();
        await tester.tap(find.byKey(const Key("credential_detail_done")));
        await tester.pumpAndSettle();
        expect(find.byType(CredentialDetailScreen), findsNothing);
      }

      // Typing, the keyboard up: back from the card, it is up again.
      // In by a tap, then typing: the rows make room for the match line.
      await tester.tap(find.byKey(const Key("search_field")));
      await tester.pump();
      await search(tester, "utrecht");
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      await openAndReturn();
      expect(focused(), isTrue);

      // The keyboard put away first: it stays away.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await openAndReturn();
      expect(focused(), isFalse);
    });

    testWidgets("the keyboard's search key opens the one card found; with "
        "more found, or none, it opens nothing", (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1200);
      addTearDown(tester.view.reset);
      await pumpRoutes(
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
        routes: [
          GoRoute(
            path: "/home",
            builder: (_, _) => Scaffold(
              resizeToAvoidBottomInset: false,
              body: Stack(
                children: [
                  Positioned.fill(child: DataTab()),
                  const Positioned.fill(child: OpenCardLayer()),
                ],
              ),
            ),
          ),
        ],
      );
      await settle(tester);
      await tester.pumpAndSettle();

      Future<void> submit() async {
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
      }

      // Several cards found: nothing opens.
      await search(tester, "utrecht");
      expect(shown(tester).length, greaterThan(1));
      await submit();
      expect(find.byType(CredentialDetailScreen), findsNothing);

      // Nothing found: nothing opens.
      await search(tester, "zzzz");
      await submit();
      expect(find.byType(CredentialDetailScreen), findsNothing);

      // One card found: it opens.
      await search(tester, "oudegracht");
      expect(shown(tester), [_address]);
      await submit();
      final details = tester.widget<CredentialDetailScreen>(
        find.byType(CredentialDetailScreen),
      );
      expect(details.hash, _address.hash);
      // On the field it was found by, as a tap on its row.
      expect(details.found, isNotNull);
    });

    testWidgets("the query outlives the tab: built again, the field has "
        "the text and the results stay", (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1200);
      addTearDown(tester.view.reset);
      final shownTab = ValueNotifier(true);
      await pumpHome(
        tester,
        repo: repo,
        overrides: [
          credentialsProvider.overrideWith(
            (ref) => Stream.value((credentials: _wallet, problematic: [])),
          ),
          credentialOrderControllerProvider.overrideWith(
            () => _FixedOrder(_wallet),
          ),
        ],
        home: ValueListenableBuilder(
          valueListenable: shownTab,
          builder: (_, on, _) => on ? DataTab() : const SizedBox(),
        ),
      );
      await settle(tester);
      await tester.pumpAndSettle();
      await search(tester, "utrecht");
      final before = shown(tester);
      expect(before, isNotEmpty);
      expect(before.length, lessThan(_wallet.length));

      shownTab.value = false;
      await tester.pumpAndSettle();
      expect(find.byType(DataTab), findsNothing);
      shownTab.value = true;
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: find.byKey(const Key("search_field")),
                matching: find.byType(EditableText),
              ),
            )
            .controller
            .text,
        "utrecht",
      );
      expect(shown(tester), before);
    });

    testWidgets("a card found by a field says which, with how many more", (
      tester,
    ) async {
      await pump(tester);
      await search(tester, "utrecht");

      // Its issuer already shows why.
      expect(matchLine(_student), findsNothing);
      expect(matchText(tester, _address), "City: Utrecht · 1 more");
      expect(matchText(tester, _work), "Address: a@utrecht.nl");
    });

    testWidgets("a label hit never shows the value", (tester) async {
      await pump(tester);
      await search(tester, "bsn");

      expect(shown(tester), [_personal]);
      expect(matchText(tester, _personal), "Contains BSN");
      expect(find.textContaining("999999990"), findsNothing);
    });

    testWidgets("yes/no values are not searched, their labels are", (
      tester,
    ) async {
      await pump(tester);
      await search(tester, "over");
      expect(matchText(tester, _personal), "Contains Over 18");

      await search(tester, "yes");
      expect(shown(tester), isEmpty);
      expect(
        find.text(
          "Search for a card, who issued it, or a detail such as your town "
          "or BSN.",
        ),
        findsOneWidget,
      );
    });

    testWidgets("not from the middle of a word, and values from 3 letters", (
      tester,
    ) async {
      await pump(tester);
      // Inside "Oudegracht", a value.
      await search(tester, "gracht");
      expect(shown(tester), isEmpty);

      await search(tester, "ut");
      // Only the issuer word "Utrecht": too short for a value.
      expect(shown(tester), [_student]);
    });

    testWidgets("results sit under a count, as rows in one band", (
      tester,
    ) async {
      await pump(tester);
      await search(tester, "utrecht");
      expect(shown(tester), hasLength(3));

      final count = find.byKey(const Key("search_result_count"));
      expect(tester.widget<Text>(count).data, "3 cards");
      expect(
        tester.getBottomLeft(count).dy,
        lessThanOrEqualTo(tester.getTopLeft(tile(shown(tester).first)).dy),
      );

      // Each row ends in a chevron; the lines between them start past the
      // card picture (16 + 88 + 16), and the last row has none.
      for (final c in shown(tester)) {
        expect(
          find.descendant(
            of: tile(c),
            matching: find.byIcon(Icons.chevron_right),
          ),
          findsOneWidget,
        );
      }
      Finder line(Credential c) => find.descendant(
        of: tile(c),
        matching: find.byWidgetPredicate(
          (w) => w is PositionedDirectional && w.height == 1,
        ),
      );
      final rows = shown(tester);
      for (final c in rows.take(rows.length - 1)) {
        expect(line(c), findsOneWidget);
        expect(tester.getTopLeft(line(c)).dx, 120);
        expect(tester.getTopRight(line(c)).dx, 390);
      }
      expect(line(rows.last), findsNothing);

      // Full width: the band runs from edge to edge.
      expect(tester.getTopLeft(tile(rows.first)).dx, 0);
      expect(tester.getTopRight(tile(rows.first)).dx, 390);
    });

    testWidgets("two lines: the hint, or the issuer when only it was found", (
      tester,
    ) async {
      // How often the row's own lines (not the card picture) show s.
      int text(Credential c, String s) => find
          .descendant(
            of: tile(c),
            matching: find.byWidgetPredicate(
              (w) => w is RichText && w.text.toPlainText() == s,
            ),
          )
          .evaluate()
          .where(
            (e) => e.findAncestorWidgetOfExactType<CredentialCardArt>() == null,
          )
          .length;

      await pump(tester);
      await search(tester, "student");
      expect(text(_student, "Uni"), 1);
      expect(text(_student, "Utrecht University"), 0);

      // "ut" finds the student card by its issuer alone: the row says so.
      await search(tester, "ut");
      expect(shown(tester), [_student]);
      expect(text(_student, "Utrecht University"), 1);
      expect(text(_student, "Uni"), 0);
    });

    testWidgets("a screen reader hears why it matched", (tester) async {
      await pump(tester);
      await search(tester, "oudegracht");
      expect(
        tester.getSemantics(tile(_address)).label,
        "Address, Home, Gov, Street: Oudegracht",
      );
    });
  });

  group("a card opened from the search", () {
    final long = testCredential(
      type: "type.long",
      hash: "long",
      name: "Long card",
      attributes: [for (var i = 0; i < 20; i++) stringAttr("Field $i", "v$i")],
    );

    final host = CardDetailsHost();

    Future<void> open(WidgetTester tester, {String? found}) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await pumpHome(
        tester,
        repo: repo,
        overrides: <Override>[
          credentialOrderControllerProvider.overrideWith(
            () => _FixedOrder([long]),
          ),
        ],
        home: host.build(),
      );
      await settle(tester);
      host.open("long", found: found);
      await tester.pumpAndSettle();
    }

    testWidgets("opens on the found field, lit in place: no chip names it", (
      tester,
    ) async {
      await open(tester, found: claimPathKey(["Field 17"]));

      expect(find.byKey(const Key("credential_detail_found")), findsNothing);
      expect(find.textContaining("Found: Field 17"), findsNothing);
      final row = tester.getRect(find.text("v17"));
      expect(row.top, greaterThan(0));
      expect(row.bottom, lessThan(844));
    });

    testWidgets("it scrolls to the found field once the card is open, "
        "under the details' bar", (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await pumpHome(
        tester,
        repo: repo,
        overrides: <Override>[
          credentialOrderControllerProvider.overrideWith(
            () => _FixedOrder([long]),
          ),
        ],
        home: host.build(),
      );
      await settle(tester);
      host.open("long", found: claimPathKey(["Field 17"]));
      await tester.pump();
      final transition = host.current!;
      // How far the details have scrolled (0 before they are built).
      double scrolled() {
        final list = transition.detailsScroll;
        return list.hasClients
            ? list.position.pixels - list.position.minScrollExtent
            : 0;
      }

      // While the card flies to its place, the details stay at the top.
      while (transition.phase == TransitionPhase.opening) {
        expect(scrolled(), 0);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      expect(scrolled(), greaterThan(0));
      expect(find.byKey(const Key("credential_compact_bar")), findsOneWidget);
    });

    testWidgets("without a found field nothing scrolls or shows", (
      tester,
    ) async {
      await open(tester);

      expect(find.byKey(const Key("credential_detail_found")), findsNothing);
      expect(tester.getRect(find.text("v17")).top, greaterThan(844));
    });
  });
}

/// Picks [view] in the data tab's view menu.
Future<void> pickView(WidgetTester tester, String view) async {
  await tester.tap(find.byKey(const Key("wallet_arrange")));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key("wallet_view_$view")));
}

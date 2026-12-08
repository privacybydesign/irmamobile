import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/theme/back_swipe_transitions.dart";
import "package:yivi_core/src/widgets/bars/route_fixed_bar.dart";
import "package:yivi_core/src/widgets/buttons/close_button.dart";
import "package:yivi_core/src/widgets/sheet/sheet.dart";
import "package:yivi_core/src/widgets/sheet/sheet_actions.dart";

import "support/test_app.dart";

late BuildContext _page;

Widget _app() => testApp(
  Builder(
    builder: (context) {
      _page = context;
      return const Scaffold(body: Center(child: Text("page")));
    },
  ),
);

/// A sheet whose list is taller than the sheet.
void _open() => showSheet<void>(
  context: _page,
  builder: (_) => SheetPage.scroll(
    title: SheetTitle("Sheet"),
    child: Column(children: [for (var i = 0; i < 40; i++) Text("row $i")]),
  ),
);

/// A sheet that asks before closing; [answer] is what the question returns.
int _asked = 0;
void _openGuarded({required bool answer}) {
  _asked = 0;
  showSheet<void>(
    context: _page,
    builder: (_) => SheetConfirmDismiss(
      ask: true,
      confirm: () async {
        _asked++;
        return answer;
      },
      child: SheetPage.scroll(
        title: SheetTitle("Sheet"),
        child: Column(children: [for (var i = 0; i < 40; i++) Text("row $i")]),
      ),
    ),
  );
}

bool _gestureStuck(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator)).userGestureInProgress;

void main() {
  group("the way on (SheetAction)", () {
    var tapped = 0;

    /// Opens a page with a way on, a back and a step in a window of [size].
    Future<void> open(
      WidgetTester tester,
      Size size, {
      bool enabled = true,
      bool closable = true,
    }) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      addTearDown(tester.view.reset);
      tapped = 0;
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      showSheet<void>(
        context: _page,
        builder: (_) => SheetPage.scroll(
          title: SheetTitle("Step"),
          exits: SheetExits(
            onBack: () {},
            close: closable ? SheetClose.end : SheetClose.none,
          ),
          action: SheetAction(
            key: const Key("next"),
            label: "Next",
            onTap: enabled ? () => tapped++ : null,
          ),
          child: const Text("content"),
        ),
      );
      await tester.pumpAndSettle();
    }

    Rect title(WidgetTester tester) =>
        tester.getRect(find.byKey(const Key("glass_sheet_title")));

    testWidgets("a phone held upright: at the bottom, with back and close", (
      tester,
    ) async {
      await open(tester, const Size(390, 844));
      final next = tester.getRect(find.byKey(const Key("next")));
      expect(next.top, greaterThan(700));
      expect(next.width, greaterThan(300));
      expect(find.byType(YiviCloseButton), findsOneWidget);
      await tester.tap(find.byKey(const Key("next")));
      expect(tapped, 1);
    });

    testWidgets("a phone held sideways: in the bar, before the close button", (
      tester,
    ) async {
      await open(tester, const Size(874, 402));
      final next = tester.getRect(find.byKey(const Key("next")));
      final close = tester.getRect(find.byType(YiviCloseButton));
      expect(next.center.dy, closeTo(title(tester).center.dy, 2));
      expect(next.height, 36);
      expect(next.right, lessThan(close.left));
      // The title stays in the middle of the sheet.
      final sheet = tester.getRect(find.byKey(const Key("glass_sheet")));
      expect(title(tester).center.dx, closeTo(sheet.center.dx, 1));
      await tester.tap(find.byKey(const Key("next")));
      expect(tapped, 1);
    });

    testWidgets("a tablet: Back as text at the left, the way on at the "
        "right, no close button", (tester) async {
      await open(tester, const Size(820, 1180));
      expect(find.byType(YiviCloseButton), findsNothing);
      expect(find.text("Previous"), findsOneWidget);
      final next = tester.getRect(find.byKey(const Key("next")));
      expect(next.center.dy, closeTo(title(tester).center.dy, 2));
      final sheet = tester.getRect(find.byKey(const Key("glass_sheet")));
      expect(sheet.width, 540);
    });

    testWidgets("a tablet: a drag down on the form sheet closes it", (
      tester,
    ) async {
      await open(tester, const Size(820, 1180));
      final g = await tester.startGesture(
        tester.getCenter(find.byKey(const Key("glass_sheet_title"))),
      );
      for (var i = 0; i < 6; i++) {
        await g.moveBy(const Offset(0, 40));
        await tester.pump();
      }
      await g.up();
      await tester.pumpAndSettle();
      expect(find.text("Step"), findsNothing);
    });

    testWidgets("greyed out: a tap does nothing", (tester) async {
      await open(tester, const Size(874, 402), enabled: false);
      await tester.tap(find.byKey(const Key("next")));
      expect(tapped, 0);
    });

    testWidgets("done (not closable): no close button", (tester) async {
      await open(tester, const Size(390, 844), closable: false);
      expect(find.byType(YiviCloseButton), findsNothing);
    });

    testWidgets("a screen inside the page puts its way on in the bar", (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(874, 402);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      showSheet<void>(
        context: _page,
        builder: (_) => SheetPage.scroll(
          title: SheetTitle("Step"),
          child: Builder(
            builder: (context) {
              SheetActionSlot.maybeOf(context)?.set(
                SheetAction(
                  key: const Key("slotted"),
                  label: "Start",
                  onTap: () => tapped++,
                ),
              );
              return const Text("screen");
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      tapped = 0;
      final start = tester.getRect(find.byKey(const Key("slotted")));
      expect(start.center.dy, closeTo(title(tester).center.dy, 2));
      await tester.tap(find.byKey(const Key("slotted")));
      expect(tapped, 1);
    });
  });

  setUp(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.physicalSize = const Size(400, 800);
    view.devicePixelRatio = 1;
    // A status bar: the sheet starts under it, as on a phone.
    view.padding = const FakeViewPadding(top: 47);
  });
  tearDown(
    () => TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
        .resetPadding(),
  );

  testWidgets("as tall as a native iOS sheet: its top at the top inset", (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    _open();
    await tester.pumpAndSettle();
    final sheet = tester.getRect(find.byType(SheetPage));
    expect(sheet.top, 47);
    expect(sheet.bottom, 800);
  });

  testWidgets("a pull taken back before letting go ends the gesture", (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    _open();
    await tester.pumpAndSettle();

    final g = await tester.startGesture(tester.getCenter(find.text("row 2")));
    await g.moveBy(const Offset(0, 40));
    await tester.pump();
    await g.moveBy(const Offset(0, 40));
    await tester.pump();
    // Back up past where it started: the pull is gone, the list scrolls.
    await g.moveBy(const Offset(0, -200));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();

    expect(_gestureStuck(tester), isFalse);
    expect(find.text("Sheet"), findsOneWidget);
    // Still answers taps: the close button closes it.
    await tester.tap(find.byType(YiviCloseButton));
    await tester.pumpAndSettle();
    expect(find.text("Sheet"), findsNothing);
  });

  testWidgets("a pull let go closes or springs back, and ends the gesture", (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    _open();
    await tester.pumpAndSettle();
    await tester.drag(find.text("row 2"), const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(find.text("Sheet"), findsOneWidget);
    expect(_gestureStuck(tester), isFalse);

    await tester.drag(find.text("row 2"), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(find.text("Sheet"), findsNothing);
    expect(_gestureStuck(tester), isFalse);
  });

  testWidgets("a drag on the header that is cancelled ends the gesture", (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    _open();
    await tester.pumpAndSettle();

    final g = await tester.startGesture(tester.getCenter(find.text("Sheet")));
    await g.moveBy(const Offset(0, 40));
    await tester.pump();
    await g.moveBy(const Offset(0, 40));
    await tester.pump();
    await g.cancel();
    await tester.pumpAndSettle();

    expect(_gestureStuck(tester), isFalse);
    expect(find.text("Sheet"), findsOneWidget);
  });

  testWidgets("screen readers see the sheet's title, close button and rows", (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    _open();
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel("Sheet"), findsOneWidget);
    expect(find.bySemanticsLabel("Close"), findsOneWidget);
    expect(find.bySemanticsLabel("row 2"), findsOneWidget);
    semantics.dispose();
  });

  group("a sheet that asks before closing", () {
    Future<void> open(WidgetTester tester, {required bool answer}) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      _openGuarded(answer: answer);
      await tester.pumpAndSettle();
    }

    // Each way the sheet can be closed, and what it does.
    final ways = <String, Future<void> Function(WidgetTester)>{
      // The sheet is as tall as on iOS: its top edge is at the status
      // bar's bottom (47), so the status bar is outside it.
      "a tap outside it": (tester) => tester.tapAt(const Offset(200, 3)),
      "its close button": (tester) => tester.tap(find.byType(YiviCloseButton)),
      "the system back": (tester) async {
        await tester.binding.handlePopRoute();
      },
    };

    for (final MapEntry(key: way, value: close) in ways.entries) {
      testWidgets("$way asks, and stays open on no", (tester) async {
        await open(tester, answer: false);
        await close(tester);
        await tester.pumpAndSettle();
        expect(_asked, 1);
        expect(find.text("Sheet"), findsOneWidget);
        expect(_gestureStuck(tester), isFalse);
      });

      testWidgets("$way asks, and closes on yes", (tester) async {
        await open(tester, answer: true);
        await close(tester);
        await tester.pumpAndSettle();
        expect(_asked, 1);
        expect(find.text("Sheet"), findsNothing);
        expect(_gestureStuck(tester), isFalse);
      });
    }

    // Something important happens in it: a pull of its list does not move
    // it at all.
    testWidgets("a pull of its list does not move it, and asks nothing", (
      tester,
    ) async {
      await open(tester, answer: false);
      final top = tester.getRect(find.byType(SheetPage)).top;
      final g = await tester.startGesture(tester.getCenter(find.text("row 2")));
      for (var i = 0; i < 6; i++) {
        await g.moveBy(const Offset(0, 60));
        await tester.pump();
        expect(tester.getRect(find.byType(SheetPage)).top, top);
      }
      await g.up();
      await tester.pumpAndSettle();
      expect(_asked, 0);
      expect(find.text("Sheet"), findsOneWidget);
      expect(_gestureStuck(tester), isFalse);
    });

    // A drag on its header is how the pages of adding a card are left (they
    // have no close button): it moves the sheet, and letting go far enough
    // asks; on no the sheet springs back.
    testWidgets("a drag down on its header moves it and asks; no keeps it", (
      tester,
    ) async {
      await open(tester, answer: false);
      final top = tester.getRect(find.byType(SheetPage)).top;
      final g = await tester.startGesture(tester.getCenter(find.text("Sheet")));
      for (var i = 0; i < 8; i++) {
        await g.moveBy(const Offset(0, 60));
        await tester.pump();
      }
      expect(tester.getRect(find.byType(SheetPage)).top, greaterThan(top));
      await g.up();
      await tester.pumpAndSettle();
      expect(_asked, 1);
      expect(find.text("Sheet"), findsOneWidget);
      expect(tester.getRect(find.byType(SheetPage)).top, top);
      expect(_gestureStuck(tester), isFalse);
    });

    testWidgets("a drag down on its header, yes: it closes", (tester) async {
      await open(tester, answer: true);
      final g = await tester.startGesture(tester.getCenter(find.text("Sheet")));
      for (var i = 0; i < 8; i++) {
        await g.moveBy(const Offset(0, 60));
        await tester.pump();
      }
      await g.up();
      await tester.pumpAndSettle();
      expect(_asked, 1);
      expect(find.text("Sheet"), findsNothing);
    });

    testWidgets("asks nothing while ask is false", (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      var asked = 0;
      showSheet<void>(
        context: _page,
        builder: (_) => SheetConfirmDismiss(
          ask: false,
          confirm: () async {
            asked++;
            return false;
          },
          child: SheetPage.scroll(
            title: SheetTitle("Sheet"),
            child: Text("body"),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(YiviCloseButton));
      await tester.pumpAndSettle();
      expect(asked, 0);
      expect(find.text("Sheet"), findsNothing);
    });
    testWidgets("on a tablet, where it is a dialog, it asks too", (
      tester,
    ) async {
      final view =
          TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
      view.physicalSize = const Size(1180, 820);
      addTearDown(() => view.physicalSize = const Size(400, 800));
      await open(tester, answer: false);
      // A form sheet has "Cancel" at the left of its bar, no close button.
      expect(find.byType(YiviCloseButton), findsNothing);
      await tester.tap(find.byKey(const Key("glass_sheet_text_back")));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(_asked, 2);
      expect(find.text("Sheet"), findsOneWidget);
    });
  });

  group("pages in the sheet", () {
    /// A sheet with a second page that [push] adds.
    late StateSetter push;
    var pages = 1;
    void openPages() {
      pages = 1;
      showSheet<void>(
        context: _page,
        builder: (_) => StatefulBuilder(
          builder: (context, setState) {
            push = setState;
            return SheetPages(
              onBack: () => setState(() => pages = 1),
              pages: [
                SheetPage.scroll(
                  key: ValueKey("one"),
                  title: SheetTitle("First"),
                  child: Text("first page"),
                ),
                if (pages > 1)
                  SheetPage.scroll(
                    key: const ValueKey("two"),
                    title: SheetTitle("Second"),
                    exits: SheetExits(onBack: () => setState(() => pages = 1)),
                    child: const Text("second page"),
                  ),
              ],
            );
          },
        ),
      );
    }

    test("a step in a sheet is as long as a page of the app", () {
      expect(
        SheetPages.slideDuration,
        const YiviCupertinoPageTransitionsBuilder().transitionDuration,
      );
      expect(
        SheetPages.slideDuration,
        const YiviCupertinoPageTransitionsBuilder().reverseTransitionDuration,
      );
    });

    testWidgets("a swipe takes a subpage back: it follows the finger, and "
        "let go it goes on to the page under it", (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      openPages();
      await tester.pumpAndSettle();
      push(() => pages = 2);
      await tester.pumpAndSettle();
      final rest = tester.getTopLeft(find.text("second page"));

      final gesture = await tester.startGesture(rest + const Offset(0, 40));
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(const Offset(100, 0));
      await tester.pump();
      // Under the finger, and the page under it shows.
      expect(tester.getTopLeft(find.text("second page")).dx, rest.dx + 100);
      expect(find.text("first page"), findsOneWidget);

      await gesture.moveBy(const Offset(200, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text("second page"), findsNothing);
      expect(find.text("first page"), findsOneWidget);
      expect(pages, 1);
    });

    testWidgets("a short swipe springs the page back; the navigator knows a "
        "finger holds it, and the pages move linearly until it has settled", (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      openPages();
      await tester.pumpAndSettle();
      push(() => pages = 2);
      await tester.pumpAndSettle();
      final rest = tester.getTopLeft(find.text("second page"));
      final navigator = Navigator.of(tester.element(find.text("second page")));
      expect(navigator.userGestureInProgress, isFalse);

      final gesture = await tester.startGesture(rest + const Offset(0, 40));
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      // Heroes follow a page held by a finger only when the navigator knows.
      expect(navigator.userGestureInProgress, isTrue);

      await gesture.up();
      await tester.pump();
      // Let go: the pages take touches again, but still move linearly.
      expect(navigator.userGestureInProgress, isFalse);
      expect(BackSwipe.linear(navigator), isTrue);
      await tester.pumpAndSettle();
      expect(BackSwipe.linear(navigator), isFalse);
      expect(tester.getTopLeft(find.text("second page")), rest);
      expect(pages, 2);
    });

    testWidgets("a hero flies between two pages, also while a finger drags "
        "the page back", (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      late StateSetter set;
      var second = false;
      const logo = Key("logo");
      Widget hero(double size) => Hero(
        tag: "logo",
        // As the party's logo: also while a finger drags the page.
        transitionOnUserGestures: true,
        child: SizedBox.square(key: logo, dimension: size),
      );
      showSheet<void>(
        context: _page,
        builder: (_) => StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return SheetPages(
              onBack: () => setState(() => second = false),
              pages: [
                SheetPage.scroll(
                  key: const ValueKey("one"),
                  title: SheetTitle("First"),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: hero(40),
                  ),
                ),
                if (second)
                  SheetPage.scroll(
                    key: const ValueKey("two"),
                    title: SheetTitle("Second"),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: hero(120),
                    ),
                  ),
              ],
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      final small = tester.getRect(find.byKey(logo));

      set(() => second = true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      // On its way: bigger than where it was, not yet where it goes.
      final flying = tester.getRect(find.byKey(logo).last);
      expect(flying.width, greaterThan(small.width));
      expect(flying.width, lessThan(120));
      await tester.pumpAndSettle();
      final big = tester.getRect(find.byKey(logo));
      expect(big.width, 120);

      // Dragged back halfway, it is on its way back with the finger.
      final gesture = await tester.startGesture(
        tester.getCenter(find.text("Second").last) + const Offset(0, 200),
      );
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(const Offset(150, 0));
      await tester.pump();
      await tester.pump();
      final held = tester.getRect(find.byKey(logo).last);
      expect(held.width, lessThan(120));
      expect(held.width, greaterThan(small.width));

      await gesture.moveBy(const Offset(200, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(second, isFalse);
      expect(tester.getRect(find.byKey(logo)), small);
    });

    testWidgets("a page coming or going under the top one does not move it", (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      late StateSetter set;
      var under = true;
      showSheet<void>(
        context: _page,
        builder: (_) => StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return SheetPages(
              onBack: () {},
              pages: [
                SheetPage.scroll(
                  key: ValueKey("one"),
                  title: SheetTitle("First"),
                  child: Text("first page"),
                ),
                if (under)
                  SheetPage.scroll(
                    key: ValueKey("pin"),
                    title: SheetTitle("PIN"),
                    child: Text("pin page"),
                  ),
                SheetPage.scroll(
                  key: ValueKey("done"),
                  title: SheetTitle("Success"),
                  child: Text("done page"),
                ),
              ],
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      final at = tester.getTopLeft(find.text("done page"));
      // Dropped from under it: "Success" stays put.
      set(() => under = false);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.getTopLeft(find.text("done page")), at);
      }
      // Back under it: still put.
      set(() => under = true);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.getTopLeft(find.text("done page")), at);
      }
    });

    testWidgets("pages keep their state through a slide: pushed, under, back "
        "on top, and with a page dropped from under the top one", (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      final born = <String, int>{};
      late StateSetter set;
      var top = 1;
      var pin = false;
      Widget page(String name, {VoidCallback? onBack}) => SheetPage.scroll(
        key: ValueKey(name),
        title: SheetTitle(name),
        exits: SheetExits(onBack: onBack),
        child: _Born(name: name, born: born),
      );
      showSheet<void>(
        context: _page,
        builder: (_) => StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return SheetPages(
              onBack: () => setState(() => top = 1),
              // The root dims under the flow, as the Change sheet's does.
              rootShift: 0.3,
              pages: [
                page("root"),
                if (pin) page("pin"),
                if (top > 1) page("done", onBack: () {}),
              ],
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(born, {"root": 1});

      // A page slides in over the root, which dims under it, and back.
      set(() => pin = true);
      await tester.pumpAndSettle();
      expect(born, {"root": 1, "pin": 1});
      set(() => pin = false);
      await tester.pumpAndSettle();
      expect(born, {"root": 1, "pin": 1});

      // The PIN, then "Success" over it; the PIN page goes from under it,
      // as after a PIN. "Success" is built once (its card drops in once).
      set(() => pin = true);
      await tester.pumpAndSettle();
      set(() => top = 2);
      await tester.pumpAndSettle();
      set(() => pin = false);
      await tester.pumpAndSettle();
      expect(born["done"], 1);
    });

    testWidgets("a page with screens of its own keeps the back swipe after a "
        "page went over it and came back", (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      late StateSetter set;
      var over = false;
      var backs = 0;
      final swiper = <_InnerSwiper>[];
      showSheet<void>(
        context: _page,
        builder: (_) => StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return SheetPages(
              onBack: () => backs++,
              pages: [
                SheetPage.scroll(
                  key: const ValueKey("root"),
                  title: SheetTitle("root"),
                  child: const Text("root"),
                ),
                SheetPage.fill(
                  key: const ValueKey("steps"),
                  title: SheetTitle("steps"),
                  exits: SheetExits(onBack: () => backs++),
                  child: _InnerSwipePage(registered: swiper.add),
                ),
                if (over)
                  SheetPage.scroll(
                    key: const ValueKey("over"),
                    title: SheetTitle("over"),
                    exits: SheetExits(onBack: () {}),
                    child: const Text("over"),
                  ),
              ],
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      set(() => over = true);
      await tester.pumpAndSettle();
      set(() => over = false);
      await tester.pumpAndSettle();

      final steps = find.byType(_InnerSwipePage);
      await tester.dragFrom(
        tester.getTopLeft(steps) + const Offset(8, 200),
        const Offset(200, 0),
      );
      await tester.pumpAndSettle();
      expect(swiper.last.starts, 1);
      expect(backs, 0);
    });

    testWidgets("a new page is a route of its own, named by its title", (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      openPages();
      await tester.pumpAndSettle();
      push(() => pages = 2);
      await tester.pumpAndSettle();
      final title = tester.getSemantics(find.text("Second"));
      expect(title.flagsCollection.namesRoute, isTrue);
      expect(title.flagsCollection.isHeader, isTrue);
      var node = title.parent;
      while (node != null && !node.flagsCollection.scopesRoute) {
        node = node.parent;
      }
      expect(node, isNotNull, reason: "the page scopes a route");
      semantics.dispose();
    });

    testWidgets("the titles hand over in the bar; the buttons stay", (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      openPages();
      await tester.pumpAndSettle();
      final close = find.byType(YiviCloseButton);
      final closeAtRest = tester.getRect(close.last);
      push(() => pages = 2);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final titleMid = tester.getCenter(find.text("Second")).dx;
      final opacityMid = tester
          .widgetList<Opacity>(
            find.ancestor(
              of: find.text("Second"),
              matching: find.byType(Opacity),
            ),
          )
          .fold(1.0, (o, w) => o * w.opacity);
      expect(tester.getRect(close.last), closeAtRest);
      await tester.pumpAndSettle();
      // It came in from the right, as iOS 18's: 150 pt at the start, and
      // as visible as that place says.
      final shift = titleMid - tester.getCenter(find.text("Second")).dx;
      expect(shift, inExclusiveRange(0, 150));
      final q = 1 - shift / 150;
      expect(opacityMid, closeTo(BarProgress.arrivingTitleOpacity(q), 0.02));
      expect(tester.getRect(close.last), closeAtRest);
    });

    testWidgets("a button only one bar fades; the titles hand over", (
      tester,
    ) async {
      late StateSetter setPages;
      var two = false;
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      showSheet<void>(
        context: _page,
        builder: (_) => StatefulBuilder(
          builder: (context, setState) {
            setPages = setState;
            return SheetPages(
              onBack: () => setState(() => two = false),
              pages: [
                // A field in the title's place, no back button.
                SheetPage.scroll(
                  key: ValueKey("one"),
                  title: SheetTitle("First", widget: Text("field")),
                  child: Text("first page"),
                ),
                if (two)
                  SheetPage.scroll(
                    key: const ValueKey("two"),
                    title: SheetTitle("Second"),
                    exits: SheetExits(
                      onBack: () => setState(() => two = false),
                    ),
                    child: const Text("second page"),
                  ),
              ],
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      /// How visible [finder] is: its fades multiplied.
      double shown(Finder finder) =>
          tester
              .widgetList<FadeTransition>(
                find.ancestor(
                  of: finder,
                  matching: find.byType(FadeTransition),
                ),
              )
              .fold(1.0, (o, f) => o * f.opacity.value) *
          tester
              .widgetList<Opacity>(
                find.ancestor(of: finder, matching: find.byType(Opacity)),
              )
              .fold(1.0, (o, f) => o * f.opacity) *
          tester
              .renderObjectList<RenderBarButton>(
                find.ancestor(
                  of: finder,
                  matching: find.byType(BarButtonPaint),
                ),
              )
              .fold(1.0, (o, r) => o * r.shown.opacity);
      final back = find.byKey(const Key("irma_app_bar_leading"));

      setPages(() => two = true);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      // Early: the old title is still mostly there, the new one and the
      // back button not yet.
      expect(shown(find.text("field")), greaterThan(0.5));
      expect(shown(find.text("Second")), lessThan(0.1));
      expect(shown(back), lessThan(0.1));

      await tester.pump(const Duration(milliseconds: 150));
      // Later: the old title is gone; the new one and the back button come.
      expect(shown(find.text("field")), 0);
      expect(shown(find.text("Second")), greaterThan(0));
      expect(shown(back), greaterThan(0));

      await tester.pumpAndSettle();
      expect(shown(back), 1);
    });

    testWidgets("the band of a scrolled bar goes with its page as the next "
        "slides in, instead of going at the end", (tester) async {
      late StateSetter setPages;
      var two = false;
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      showSheet<void>(
        context: _page,
        builder: (_) => StatefulBuilder(
          builder: (context, setState) {
            setPages = setState;
            return SheetPages(
              onBack: () => setState(() => two = false),
              pages: [
                SheetPage.scroll(
                  key: const ValueKey("one"),
                  title: SheetTitle("First"),
                  child: Column(
                    children: [for (var i = 0; i < 60; i++) Text("row $i")],
                  ),
                ),
                if (two)
                  SheetPage.scroll(
                    key: const ValueKey("two"),
                    title: SheetTitle("Second"),
                    exits: SheetExits(
                      onBack: () => setState(() => two = false),
                    ),
                    child: const Text("second page"),
                  ),
              ],
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.text("row 10"), const Offset(0, -300));
      await tester.pumpAndSettle();

      final band = find.byKey(const Key("scroll_edge_band"));
      expect(band, findsOneWidget);
      final start = tester.getTopLeft(band).dx;

      setPages(() => two = true);
      await tester.pump();
      var last = start;
      var between = false;
      for (var i = 0; i < 40 && band.evaluate().isNotEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (band.evaluate().isEmpty) break;
        final x = tester.getTopLeft(band).dx;
        expect(x, lessThanOrEqualTo(last), reason: "frame $i");
        if (x < start - 20 && x > start - 300) between = true;
        last = x;
      }
      expect(between, isTrue, reason: "it should slide, not switch");
      await tester.pumpAndSettle();
      // Under the second page's bar, nothing is under it: no band.
      expect(band, findsNothing);
    });

    group("pages with buttons", () {
      late StateSetter setPages;
      var two = false;

      /// Two pages; the second has a button when [secondButton].
      Future<void> open(WidgetTester tester, {bool secondButton = true}) async {
        two = false;
        await tester.pumpWidget(_app());
        await tester.pumpAndSettle();
        showSheet<void>(
          context: _page,
          builder: (_) => StatefulBuilder(
            builder: (context, setState) {
              setPages = setState;
              return SheetPages(
                onBack: () => setState(() => two = false),
                pages: [
                  SheetPage.scroll(
                    key: ValueKey("one"),
                    title: SheetTitle("First"),
                    bottom: SizedBox(
                      key: Key("first_button"),
                      height: 52,
                      child: Text("Next"),
                    ),
                    child: Text("first page"),
                  ),
                  if (two)
                    SheetPage.scroll(
                      key: const ValueKey("two"),
                      title: SheetTitle("Second"),
                      exits: SheetExits(
                        onBack: () => setState(() => two = false),
                      ),
                      bottom: secondButton
                          ? const SizedBox(
                              key: Key("second_button"),
                              height: 52,
                              child: Text("Add"),
                            )
                          : null,
                      child: const Text("second page"),
                    ),
                ],
              );
            },
          ),
        );
        await tester.pumpAndSettle();
      }

      double shown(WidgetTester tester, Finder finder) => tester
          .widgetList<FadeTransition>(
            find.ancestor(of: finder, matching: find.byType(FadeTransition)),
          )
          .fold(1.0, (o, f) => o * f.opacity.value);

      testWidgets("the new content slides in over the old; the button stays", (
        tester,
      ) async {
        await open(tester);
        final button = tester.getRect(find.byKey(const Key("first_button")));
        final first = tester.getTopLeft(find.text("first page"));

        setPages(() => two = true);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        // Mid-slide: the new button already where the old one was, the old
        // one hidden; the old content on its way out to the left, the new
        // coming in from the right, not over it.
        expect(tester.getRect(find.byKey(const Key("second_button"))), button);
        expect(
          tester
              .widget<Visibility>(
                find
                    .ancestor(
                      of: find.byKey(const Key("first_button")),
                      matching: find.byType(Visibility),
                    )
                    .first,
              )
              .visible,
          isFalse,
        );
        // The old content moves at most 30% of the width left; the new one
        // comes in from the right over it.
        final out = tester.getRect(find.text("first page"));
        final into = tester.getRect(find.text("second page"));
        expect(out.left, lessThan(first.dx));
        expect(first.dx - out.left, lessThanOrEqualTo(0.3 * 400 + 0.01));
        expect(into.left, greaterThan(out.left));

        await tester.pumpAndSettle();
        expect(tester.getRect(find.byKey(const Key("second_button"))), button);
        expect(tester.getTopLeft(find.text("second page")).dx, first.dx);
      });

      testWidgets("no fill or shadow behind the page coming in", (
        tester,
      ) async {
        await open(tester);
        setPages(() => two = true);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        expect(
          find.ancestor(
            of: find.text("second page"),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).boxShadow != null,
            ),
          ),
          findsNothing,
        );
        await tester.pumpAndSettle();
      });

      testWidgets("a button only one page has fades in place", (tester) async {
        await open(tester, secondButton: false);
        final button = tester.getRect(find.byKey(const Key("first_button")));

        setPages(() => two = true);
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        final old = find.byKey(const Key("first_button"));
        expect(tester.getRect(old), button);
        expect(shown(tester, old), inExclusiveRange(0, 1));
        await tester.pumpAndSettle();
      });
    });

    testWidgets("with reduced motion the page fades in instead of sliding", (
      tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(400, 800),
            disableAnimations: true,
          ),
          child: _app(),
        ),
      );
      await tester.pumpAndSettle();
      openPages();
      await tester.pumpAndSettle();
      push(() => pages = 2);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final page = find.text("second page");
      // Not moved sideways: where it ends up, only not fully opaque yet.
      final x = tester.getTopLeft(page).dx;
      final opacity = tester.widget<FadeTransition>(
        find.ancestor(of: page, matching: find.byType(FadeTransition)).first,
      );
      expect(opacity.opacity.value, lessThan(1));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(page).dx, x);
    });
  });

  group("pages stay alive", () {
    late StateSetter push;
    var pages = 1;
    var builds = 0;

    void openPages() {
      pages = 1;
      builds = 0;
      showSheet<void>(
        context: _page,
        builder: (_) => StatefulBuilder(
          builder: (context, setState) {
            push = setState;
            return SheetPages(
              onBack: () => setState(() => pages = 1),
              pages: [
                SheetPage.scroll(
                  key: const ValueKey("list"),
                  title: SheetTitle("List"),
                  child: Column(
                    children: [
                      const _Counted(),
                      Builder(
                        builder: (context) {
                          // Depends on where its page is, as the progress
                          // bar does.
                          SheetPages.maybeOf(context)?.isTop;
                          builds++;
                          return Column(
                            children: [
                              for (var i = 0; i < 60; i++) Text("row $i"),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
                if (pages > 1)
                  SheetPage.scroll(
                    key: const ValueKey("next"),
                    title: SheetTitle("Next"),
                    exits: SheetExits(onBack: () => setState(() => pages = 1)),
                    child: const Text("next page"),
                  ),
              ],
            );
          },
        ),
      );
    }

    testWidgets("a page under another keeps its state and its scroll", (
      tester,
    ) async {
      _Counted.inits = 0;
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      openPages();
      await tester.pumpAndSettle();
      expect(_Counted.inits, 1);
      final list = find
          .descendant(
            of: find.byType(SheetScrollView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.drag(list, const Offset(0, -300));
      await tester.pumpAndSettle();
      final offset = tester.state<ScrollableState>(list).position.pixels;
      expect(offset, greaterThan(0));

      push(() => pages = 2);
      await tester.pumpAndSettle();
      push(() => pages = 1);
      await tester.pumpAndSettle();

      // The same State: not built anew, still scrolled.
      expect(_Counted.inits, 1);
      expect(
        tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: find.byType(SheetScrollView),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position
            .pixels,
        offset,
      );
    });

    testWidgets("right after a swipe back, a drag down scrolls the page "
        "under it up; it does not pull the sheet away", (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      openPages();
      await tester.pumpAndSettle();
      Finder list() => find
          .descendant(
            of: find.byType(SheetScrollView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.drag(list(), const Offset(0, -300));
      await tester.pumpAndSettle();
      final scrolled = tester.state<ScrollableState>(list()).position.pixels;
      expect(scrolled, greaterThan(0));
      push(() => pages = 2);
      await tester.pumpAndSettle();

      final next = tester.getCenter(find.text("next page"));
      final swipe = await tester.startGesture(next);
      await swipe.moveBy(const Offset(40, 0));
      await swipe.moveBy(const Offset(300, 0));
      await swipe.up();
      // Two frames on: the page is still sliding out.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.text("next page"), findsOneWidget);

      final scroll = await tester.startGesture(const Offset(200, 500));
      for (var i = 0; i < 10; i++) {
        await scroll.moveBy(const Offset(0, 15));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await scroll.up();
      await tester.pumpAndSettle();

      expect(find.text("row 0"), findsOneWidget);
      expect(
        tester.state<ScrollableState>(list()).position.pixels,
        lessThan(scrolled),
      );
      expect(find.text("next page"), findsNothing);
      // The sheet is still open, all the way up.
      expect(find.byType(SheetScrollView), findsWidgets);
      for (final navigator in tester.stateList<NavigatorState>(
        find.byType(Navigator),
      )) {
        expect(navigator.userGestureInProgress, isFalse);
      }
    });

    testWidgets("a slide does not rebuild the pages' bodies", (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      openPages();
      await tester.pumpAndSettle();
      final before = builds;
      push(() => pages = 2);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      // At most a rebuild or two when the slide starts or ends, not one per
      // frame.
      expect(builds - before, lessThan(4));
    });
  });

  group("the keyboard", () {
    void openWithField() => showSheet<void>(
      context: _page,
      builder: (_) => SheetPage.scroll(
        title: SheetTitle("Sheet"),
        bottom: const SizedBox(
          key: Key("sheet_buttons"),
          height: 52,
          width: double.infinity,
        ),
        child: Column(
          children: [
            const TextField(key: Key("field")),
            for (var i = 0; i < 30; i++) Text("row $i"),
          ],
        ),
      ),
    );

    testWidgets("the sheet keeps its size and place; its buttons ride up", (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      openWithField();
      await tester.pumpAndSettle();
      final sheet = find.byKey(const Key("glass_sheet"));
      final before = tester.getRect(sheet);

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();

      expect(tester.getRect(sheet), before);
      expect(
        tester.getRect(find.byKey(const Key("sheet_buttons"))).bottom,
        lessThanOrEqualTo(800 - 300),
      );
      // The rows still scroll, above the keyboard.
      expect(find.byType(Scrollable), findsWidgets);
    });

    testWidgets("a page underneath can't hold or take focus", (tester) async {
      late StateSetter push;
      var pages = 1;
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      showSheet<void>(
        context: _page,
        builder: (_) => StatefulBuilder(
          builder: (context, setState) {
            push = setState;
            return SheetPages(
              onBack: () => setState(() => pages = 1),
              pages: [
                SheetPage.scroll(
                  key: ValueKey("code"),
                  title: SheetTitle("Code"),
                  child: TextField(key: Key("code_field"), autofocus: true),
                ),
                if (pages > 1)
                  SheetPage.scroll(
                    key: ValueKey("next"),
                    title: SheetTitle("Next"),
                    child: Text("no fields here"),
                  ),
              ],
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      bool fieldFocused() => tester
          .widget<EditableText>(find.byType(EditableText, skipOffstage: false))
          .focusNode
          .hasFocus;
      expect(fieldFocused(), isTrue);

      push(() => pages = 2);
      await tester.pumpAndSettle();
      expect(fieldFocused(), isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
    });
  });
}

/// Counts how often its State is created.
class _Counted extends StatefulWidget {
  const _Counted();

  static var inits = 0;

  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    _Counted.inits++;
  }

  @override
  Widget build(BuildContext context) => const SizedBox(height: 1);
}

/// Counts how often its state is made, by [name]: a page whose state is
/// made again has been rebuilt from scratch.
class _Born extends StatefulWidget {
  final String name;
  final Map<String, int> born;

  const _Born({required this.name, required this.born});

  @override
  State<_Born> createState() => _BornState();
}

class _BornState extends State<_Born> {
  @override
  void initState() {
    super.initState();
    widget.born[widget.name] = (widget.born[widget.name] ?? 0) + 1;
  }

  @override
  Widget build(BuildContext context) => Text("${widget.name} page");
}

/// A page with screens of its own: takes the back swipe while it is on top.
class _InnerSwipePage extends StatefulWidget {
  final ValueChanged<_InnerSwiper> registered;

  const _InnerSwipePage({required this.registered});

  @override
  State<_InnerSwipePage> createState() => _InnerSwiper();
}

class _InnerSwiper extends State<_InnerSwipePage> implements SheetInnerSwipe {
  var starts = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // As the document step does.
    SheetPages.maybeOf(context)?.setInnerSwipe(this);
    widget.registered(this);
  }

  @override
  bool get enabled => true;

  @override
  void start() => starts++;

  @override
  void update(double delta) {}

  @override
  void end(double velocity) {}

  @override
  Widget build(BuildContext context) =>
      const ColoredBox(color: Color(0xFFEEEEEE), child: SizedBox.expand());
}

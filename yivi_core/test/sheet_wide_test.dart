import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/widgets/buttons/close_button.dart";
import "package:yivi_core/src/widgets/sheet/sheet.dart";
import "package:yivi_core/src/widgets/sheet/sheet_actions.dart";

import "support/devices.dart";
import "support/test_app.dart";

/// Sheets on wide screens: how wide and where a stand-alone sheet and a
/// flow's sheet are on a phone held sideways, and how tall they are on a
/// tablet.
late BuildContext _page;

Widget _app() => testApp(
  Builder(
    builder: (context) {
      _page = context;
      return const Scaffold(body: Center(child: Text("page")));
    },
  ),
);

Future<void> _open(
  WidgetTester tester,
  Size size,
  WidgetBuilder builder, {
  bool standalone = false,
  bool compactOnTablet = false,
  FakeViewPadding? insets,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  if (insets != null) {
    tester.view
      ..padding = insets
      ..viewPadding = insets;
  }
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app());
  await tester.pumpAndSettle();
  showSheet<void>(
    context: _page,
    builder: builder,
    standalone: standalone,
    compactOnTablet: compactOnTablet,
  );
  await tester.pumpAndSettle();
}

/// A sheet as the QR scanner's: one filling page, no way on or back.
Widget _filling(BuildContext _) => SheetPage.fill(
  title: SheetTitle("Scan"),
  child: const ColoredBox(color: Color(0xFF000000)),
);

Rect _sheet(WidgetTester tester) =>
    tester.getRect(find.byKey(const Key("sheet_surface")).last);

/// A page with a way on, without a way back.
Widget _withAction(BuildContext _) => SheetPage.scroll(
  title: SheetTitle("Filter"),
  action: SheetAction(key: const Key("go"), label: "Show", onTap: () {}),
  child: const SizedBox(height: 200, child: Text("content")),
);

/// A short page.
Widget _short(BuildContext _) => SheetPage.scroll(
  title: SheetTitle("Short"),
  child: const SizedBox(height: 120, child: Text("content")),
);

void main() {
  group("a phone held sideways", () {
    testWidgets("a flow's sheet spans the safe area, the screen beside it", (
      tester,
    ) async {
      await _open(
        tester,
        iphone16ProSideways,
        _withAction,
        insets: iphoneSidewaysInsets,
      );
      final sheet = _sheet(tester);
      expect(sheet.left, 62);
      expect(sheet.right, iphone16ProSideways.width - 62);
      expect(sheet.top, 10);
      // The page beside the sheet is still drawn.
      expect(find.text("page"), findsOneWidget);
    });

    testWidgets("a stand-alone sheet is 650 wide in the middle, the cross "
        "at the left of the way on", (tester) async {
      await _open(
        tester,
        iphone16ProSideways,
        _withAction,
        standalone: true,
        insets: iphoneSidewaysInsets,
      );
      final sheet = _sheet(tester);
      expect(sheet.width, 650);
      expect(sheet.center.dx, iphone16ProSideways.width / 2);
      expect(sheet.top, 10);
      expect(find.text("page"), findsOneWidget);
      final go = tester.getRect(find.byKey(const Key("go")));
      final close = tester.getRect(find.byType(YiviCloseButton));
      expect(close.right, lessThan(sheet.center.dx));
      expect(go.left, greaterThan(sheet.center.dx));
    });

    testWidgets("a large iPhone: 650 too, a flow's sheet the safe area", (
      tester,
    ) async {
      await _open(
        tester,
        iphone17ProMaxSideways,
        _short,
        standalone: true,
        insets: iphoneSidewaysInsets,
      );
      expect(_sheet(tester).width, 650);
      await _open(
        tester,
        iphone17ProMaxSideways,
        _short,
        insets: iphoneSidewaysInsets,
      );
      expect(_sheet(tester).width, iphone17ProMaxSideways.width - 124);
    });
  });

  testWidgets("a phone held upright: stand-alone or not, the same sheet", (
    tester,
  ) async {
    await _open(tester, iphone14, _withAction, insets: iphoneUprightInsets);
    final flow = _sheet(tester);
    // Fully up, the page under it is not drawn.
    expect(find.text("page"), findsNothing);
    await _open(
      tester,
      iphone14,
      _withAction,
      standalone: true,
      insets: iphoneUprightInsets,
    );
    expect(_sheet(tester), flow);
    expect(flow.width, iphone14.width);
  });

  for (final (name, size) in [
    ("upright", ipadAir),
    ("sideways", ipadAirSideways),
  ]) {
    group("a tablet held $name", () {
      testWidgets("a stand-alone sheet is as tall as its content, in the "
          "middle", (tester) async {
        await _open(tester, size, _short, standalone: true);
        final sheet = _sheet(tester);
        expect(sheet.width, 572);
        expect(sheet.height, lessThan(300));
        expect(sheet.center.dy, closeTo(size.height / 2, 1));
      });

      testWidgets("a flow's sheet keeps its height: it grows to a taller "
          "page, and stays there", (tester) async {
        late StateSetter setPages;
        var tall = false;
        Widget fitting(String key, double height) => KeyedSubtree(
          key: ValueKey(key),
          child: SheetPage.scroll(
            title: SheetTitle(key),
            exits: SheetExits(
              onBack: key == "tall" ? () => setPages(() => tall = false) : null,
            ),
            fit: true,
            child: SizedBox(height: height, child: Text(key)),
          ),
        );
        await _open(
          tester,
          size,
          (_) => StatefulBuilder(
            builder: (context, setState) {
              setPages = setState;
              return SheetPages(
                onBack: () => setState(() => tall = false),
                pages: [fitting("low", 120), if (tall) fitting("tall", 260)],
              );
            },
          ),
        );
        final low = _sheet(tester).height;
        expect(low, lessThan(300));
        setPages(() => tall = true);
        await tester.pumpAndSettle();
        final taller = _sheet(tester).height;
        expect(taller, greaterThan(low + 100));
        setPages(() => tall = false);
        await tester.pumpAndSettle();
        expect(_sheet(tester).height, taller);
      });

      testWidgets("the QR scanner keeps its size of before, its cross at "
          "the top right", (tester) async {
        await _open(tester, size, _filling, compactOnTablet: true);
        final sheet = _sheet(tester);
        expect(sheet.width, 540);
        expect(
          sheet.height,
          size.height * 0.85 < 720 ? size.height * 0.85 : 720,
        );
        final close = tester.getRect(find.byType(YiviCloseButton));
        expect(close.right, closeTo(sheet.right - 16, 1));
        expect(find.text("Cancel"), findsNothing);
      });
    });
  }
}

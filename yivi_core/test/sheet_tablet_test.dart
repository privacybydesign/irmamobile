import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/widgets/bars/app_bar.dart";
import "package:yivi_core/src/widgets/buttons/close_button.dart";
import "package:yivi_core/src/widgets/sheet/sheet.dart";
import "package:yivi_core/src/widgets/sheet/sheet_actions.dart";
import "package:yivi_core/src/widgets/surfaces/list_row.dart";

import "support/devices.dart";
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

/// Opens [builder] in a sheet, in a window of [size].
Future<void> _open(
  WidgetTester tester,
  Size size,
  WidgetBuilder builder,
) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app());
  await tester.pumpAndSettle();
  showSheet<void>(context: _page, builder: builder);
  await tester.pumpAndSettle();
}

SheetPage _step({
  bool back = true,
  bool typing = false,
  bool action = true,
  SheetClose close = SheetClose.end,
}) => SheetPage.scroll(
  title: SheetTitle("Step"),
  exits: SheetExits(onBack: back ? () {} : null, close: close),
  typing: typing,
  action: action
      ? SheetAction(key: const Key("next"), label: "Next", onTap: () {})
      : null,
  child: const Column(
    children: [
      ListRow(key: Key("row"), title: "A row"),
      SizedBox(height: 900),
    ],
  ),
);

Rect _rect(WidgetTester tester, Finder finder) => tester.getRect(finder);
Rect _sheet(WidgetTester tester) =>
    _rect(tester, find.byKey(const Key("glass_sheet")));
Rect _title(WidgetTester tester) =>
    _rect(tester, find.byKey(const Key("glass_sheet_title")));

void main() {
  for (final (name, size) in [
    ("tablet upright", ipadAir),
    ("tablet sideways", ipadAirSideways),
  ]) {
    group(name, () {
      testWidgets("572 wide, in the middle, as tall as a flow's sheet", (
        tester,
      ) async {
        await _open(tester, size, (_) => _step());
        final sheet = _sheet(tester);
        expect(sheet.width, 572);
        expect(sheet.center.dx, size.width / 2);
        expect(sheet.height, size.height >= 846 ? 792 : size.height - 54);
        expect(sheet.center.dy, closeTo(size.height / 2, 1));
      });

      testWidgets("the way on full width at the bottom; the phone's arrow "
          "left, the cross right", (tester) async {
        await _open(tester, size, (_) => _step());
        final sheet = _sheet(tester);
        final next = _rect(tester, find.byKey(const Key("next")));
        expect(next.width, 572 - 64);
        expect(next.left, sheet.left + 32);
        expect(sheet.bottom - next.bottom, 28);
        final back = _rect(tester, find.byType(YiviBackButton));
        final close = _rect(tester, find.byType(YiviCloseButton));
        expect(back.left, sheet.left + 14);
        expect(close.right, sheet.right - 14);
        // The bar is 64 high, its buttons in its middle.
        expect(back.top, sheet.top + 10);
        expect(back.center.dy, closeTo(_title(tester).center.dy, 1));
        expect(find.text("Previous"), findsNothing);
        expect(find.text("Cancel"), findsNothing);
      });

      testWidgets("rows 16 taller, the content 32 from the sides", (
        tester,
      ) async {
        await _open(tester, size, (_) => _step());
        final row = _rect(tester, find.byKey(const Key("row")));
        expect(row.height, ListRow.height + 16);
      });

      testWidgets("where you type, the way on stays in the bar, with no "
          "cross next to it", (tester) async {
        await _open(tester, size, (_) => _step(typing: true));
        final sheet = _sheet(tester);
        final next = _rect(tester, find.byKey(const Key("next")));
        expect(next.center.dy, closeTo(_title(tester).center.dy, 2));
        expect(next.right, sheet.right - 24);
        expect(find.byType(YiviBackButton), findsOneWidget);
        expect(find.byType(YiviCloseButton), findsNothing);
      });

      testWidgets("the way on in the bar without a way back: the cross goes "
          "left", (tester) async {
        await _open(tester, size, (_) => _step(back: false, typing: true));
        final sheet = _sheet(tester);
        final close = _rect(tester, find.byType(YiviCloseButton));
        expect(close.left, sheet.left + 14);
        final next = _rect(tester, find.byKey(const Key("next")));
        expect(next.right, sheet.right - 24);
      });

      testWidgets("without a way on: the cross at the right", (tester) async {
        await _open(tester, size, (_) => _step(back: false, action: false));
        final sheet = _sheet(tester);
        final close = _rect(tester, find.byType(YiviCloseButton));
        expect(close.right, sheet.right - 14);
        expect(find.byType(YiviBackButton), findsNothing);
      });
    });
  }

  testWidgets("a phone held upright: as before (the way on at the bottom, "
      "rows 60, 16 from the sides)", (tester) async {
    await _open(tester, iphone14, (_) => _step(typing: true));
    final next = _rect(tester, find.byKey(const Key("next")));
    expect(next.left, 16);
    expect(next.width, iphone14.width - 32);
    expect(_rect(tester, find.byKey(const Key("row"))).height, ListRow.height);
    expect(find.byType(YiviCloseButton), findsOneWidget);
    expect(find.byType(YiviBackButton), findsOneWidget);
  });
}

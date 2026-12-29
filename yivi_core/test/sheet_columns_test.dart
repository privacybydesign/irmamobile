import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/util/adaptive_layout.dart";
import "package:yivi_core/src/widgets/sheet/sheet.dart";

import "support/devices.dart";
import "support/pump_translated.dart";
import "support/test_app.dart";

void main() {
  /// Opens a sheet in a window of [size]; returns the sheet's width and
  /// whether its content uses two columns.
  Future<(double, bool)> open(WidgetTester tester, Size size) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    late BuildContext page;
    double? width;
    bool? columns;
    await pumpTranslated(
      tester,
      testApp(
        Builder(
          builder: (context) {
            page = context;
            return const Scaffold(body: SizedBox.shrink());
          },
        ),
      ),
    );
    showSheet<void>(
      context: page,
      // The sheet's content, built inside the sheet.
      builder: (_) => Builder(
        builder: (context) {
          width = SheetWidthScope.of(context);
          columns = useSheetColumns(context);
          return const SizedBox.expand();
        },
      ),
    );
    await tester.pumpAndSettle();
    return (width!, columns!);
  }

  testWidgets("a phone held upright: one column", (tester) async {
    expect((await open(tester, iphone16Pro)).$2, isFalse);
  });

  testWidgets("an unfolded phone held upright: a 572 sheet, one column", (
    tester,
  ) async {
    final (width, columns) = await open(tester, const Size(867, 1232));
    expect(width, 572);
    expect(columns, isFalse);
  });

  testWidgets("the smallest phone held sideways: two columns", (tester) async {
    expect((await open(tester, const Size(667, 375))).$2, isTrue);
  });

  testWidgets("an 11-inch iPad held upright: a 572 sheet, one column", (
    tester,
  ) async {
    final (width, columns) = await open(tester, ipadAir);
    expect(width, 572);
    expect(columns, isFalse);
  });

  testWidgets("a 13-inch iPad held upright: 572, one column", (tester) async {
    final (width, columns) = await open(tester, ipadPro12);
    expect(width, 572);
    expect(columns, isFalse);
  });

  testWidgets("a tablet held sideways: 572, one column", (tester) async {
    final (width, columns) = await open(tester, const Size(1232, 867));
    expect(width, 572);
    expect(columns, isFalse);
  });

  /// A sheet with something that remembers (the step a flow is at), in a
  /// window of [size] that is then turned.
  Future<void> turnKeepsState(WidgetTester tester, Size size) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    late BuildContext page;
    await pumpTranslated(
      tester,
      testApp(
        Builder(
          builder: (context) {
            page = context;
            return const Scaffold(body: SizedBox.shrink());
          },
        ),
      ),
    );
    var made = 0;
    showSheet<void>(
      context: page,
      builder: (_) => _Remembers(onInit: () => made++),
    );
    await tester.pumpAndSettle();
    expect(made, 1);

    tester.view.physicalSize = size.flipped;
    await tester.pumpAndSettle();
    tester.view.physicalSize = size;
    await tester.pumpAndSettle();
    expect(made, 1, reason: "the sheet's content was built anew");
  }

  testWidgets("turning the phone keeps what is in the sheet", (tester) async {
    await turnKeepsState(tester, iphone16Pro);
  });

  testWidgets("turning the tablet keeps what is in the sheet", (tester) async {
    await turnKeepsState(tester, const Size(820, 1180));
  });
}

class _Remembers extends StatefulWidget {
  final VoidCallback onInit;

  const _Remembers({required this.onInit});

  @override
  State<_Remembers> createState() => _RemembersState();
}

class _RemembersState extends State<_Remembers> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

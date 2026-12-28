import "dart:ui" show Tristate;

import "package:flutter/semantics.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/widgets/buttons/pill_buttons.dart";
import "package:yivi_core/src/widgets/surfaces/list_row.dart";

import "support/test_app.dart";

// A button a screen reader can name but not press is no button: TalkBack,
// Switch Access, Voice Control and a keyboard press the node's tap action,
// not a place on the screen. The app's shared buttons and rows give their
// node a name, a role and that action.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<int> pump(
    WidgetTester tester,
    Widget Function(VoidCallback) of,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      testApp(Scaffold(body: Center(child: of(() => taps++)))),
    );
    await tester.pumpAndSettle();
    return taps;
  }

  /// The node named [label]: a button (or a link) of its own, pressed by its
  /// action.
  void expectPressable(
    WidgetTester tester,
    String label,
    int Function() taps, {
    bool link = false,
  }) {
    final node = tester.getSemantics(find.bySemanticsLabel(label).first);
    final data = node.getSemanticsData();
    expect(data.label, label, reason: "a node of its own, not merged");
    expect(
      link ? data.flagsCollection.isLink : data.flagsCollection.isButton,
      isTrue,
      reason: "$label says what it is",
    );
    expect(
      data.hasAction(SemanticsAction.tap),
      isTrue,
      reason: "$label can be pressed without a touch",
    );
    final before = taps();
    tester.semantics.tap(find.semantics.byLabel(label).first);
    expect(taps(), before + 1, reason: "the action does what a tap does");
  }

  final buttons = <String, Widget Function(VoidCallback)>{
    "pill": (tap) => PillButton(label: "Go on", onPressed: tap),
    "primary pill": (tap) => PrimaryPillButton(label: "Go on", onPressed: tap),
    "text link": (tap) => TextLink(label: "Go on", onPressed: tap),
    "icon button": (tap) =>
        YiviIconButton(icon: Icons.close, label: "Go on", onTap: tap),
  };

  for (final MapEntry(key: name, value: of) in buttons.entries) {
    testWidgets("a $name is a button with a tap action", (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await pump(tester, (_) => of(() => taps++));
      expectPressable(tester, "Go on", () => taps);
      handle.dispose();
    });
  }

  testWidgets("a button that cannot be pressed has no action, and says so", (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      (_) => const PillButton(label: "Go on", onPressed: null),
    );
    final data = tester
        .getSemantics(find.bySemanticsLabel("Go on"))
        .getSemanticsData();
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    expect(data.hasAction(SemanticsAction.tap), isFalse);
    handle.dispose();
  });

  testWidgets("a row that opens something is a button with a tap action", (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pump(tester, (_) => ListRow(title: "Settings", onTap: () => taps++));
    expectPressable(tester, "Settings", () => taps);
    final data = tester
        .getSemantics(find.bySemanticsLabel("Settings"))
        .getSemanticsData();
    expect(
      data.flagsCollection.isSelected,
      Tristate.none,
      reason: "not a thing that is picked or not",
    );
    handle.dispose();
  });

  testWidgets("a row that opens a website is a link", (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pump(
      tester,
      (_) => ListRow(title: "Website", link: true, onTap: () => taps++),
    );
    expectPressable(tester, "Website", () => taps, link: true);
    handle.dispose();
  });

  testWidgets("a row that only shows something is plain text", (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, (_) => const ListRow(title: "Checked by"));
    final data = tester
        .getSemantics(find.bySemanticsLabel("Checked by"))
        .getSemanticsData();
    expect(data.flagsCollection.isButton, isFalse);
    expect(data.flagsCollection.isEnabled, Tristate.none);
    expect(data.hasAction(SemanticsAction.tap), isFalse);
    handle.dispose();
  });
}

import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_change_page.dart";
import "package:yivi_core/src/screens/session/disclosure/link_text.dart";
import "package:yivi_core/src/screens/session/disclosure/signed_message.dart";

import "support/test_app.dart";

/// The blue link rows of a request share one look: the text, 8, a chevron
/// of 18.
void main() {
  Future<void> pumpAt(WidgetTester tester, double width, Widget child) =>
      pumpTestApp(
        tester,
        Center(
          child: SizedBox(width: width, child: child),
        ),
        size: const Size(1200, 800),
      );

  void expectLook(WidgetTester tester, Finder row) {
    final link = find.descendant(of: row, matching: find.byType(LinkText));
    final text = find.descendant(of: link, matching: find.byType(Text));
    final chevron = find.descendant(
      of: link,
      matching: find.byIcon(Icons.chevron_right_rounded),
    );
    expect(tester.widget<Text>(text).style!.fontSize, 15);
    expect(tester.getSize(chevron), const Size(18, 18));
    expect(
      tester.getRect(chevron).left - tester.getRect(text).right,
      closeTo(8, 0.1),
    );
    expect(tester.getSize(row).height, 44);
  }

  testWidgets("a link on the change page", (tester) async {
    await pumpAt(
      tester,
      400,
      ChangeLinkRow(label: "Pick another card", onTap: () {}),
    );
    expectLook(tester, find.byType(ChangeLinkRow));
  });

  testWidgets("read the whole message", (tester) async {
    var taps = 0;
    await pumpAt(
      tester,
      400,
      SingleChildScrollView(
        child: SignedMessage(
          message: "A long message to sign. " * 40,
          clamp: SignedMessage.shareClamp,
          onReadAll: () => taps++,
        ),
      ),
    );
    final row = find.byKey(const Key("signed_message_read_all"));
    expectLook(tester, row);
    await tester.tap(row);
    expect(taps, 1);
  });

  testWidgets("a long text wraps", (tester) async {
    await pumpAt(
      tester,
      200,
      LinkText("You can share one more thing if you want to " * 2),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(LinkText)).height, greaterThan(44));
  });
}

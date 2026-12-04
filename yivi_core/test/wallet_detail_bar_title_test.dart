import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/screens/data/card_transition/card_transition.dart";
import "package:yivi_core/src/screens/data/wallet/wallet_detail_scaffold.dart";

import "support/card_details_host.dart";
import "support/test_app.dart";

/// A card's details show the card and its name in the bar once the card has
/// scrolled away: centred on the screen, as in the add data details, and
/// clear of the close button however long the name is.
void main() {
  Future<void> openWith(WidgetTester tester, Widget title) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    final host = CardDetailsHost();
    await tester.pumpWidget(testApp(host.build()));
    await tester.pumpAndSettle();
    host.open(
      "detail",
      details: (context, transition) => WalletDetailScaffold(
        transition: transition,
        closeKey: const Key("detail_close"),
        titleBuilder: (context, opacity) => title,
        builder: (context, physics) => ListView(
          controller: transition.detailsScroll,
          physics: physics,
          children: [
            Align(
              child: SizedBox(
                key: transition.cardKey,
                width: transition.snapshot.target.width,
                height: transition.snapshot.target.height,
              ),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(host.current!.phase, TransitionPhase.open);
  }

  testWidgets("a short title sits on the screen's centre line", (tester) async {
    await openWith(tester, const Text("Card", key: Key("title")));
    final title = tester.getRect(find.byKey(const Key("title")));
    expect(title.center.dx, moreOrLessEquals(200, epsilon: 0.5));
    final close = tester.getRect(find.byKey(const Key("detail_close")));
    expect(title.center.dy, moreOrLessEquals(close.center.dy, epsilon: 0.5));
  });

  testWidgets("a long title stays centred and clear of the close button", (
    tester,
  ) async {
    await openWith(
      tester,
      const Text(
        "A very long card name that would run under the button",
        key: Key("title"),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
    final title = tester.getRect(find.byKey(const Key("title")));
    final close = tester.getRect(find.byKey(const Key("detail_close")));
    expect(title.center.dx, moreOrLessEquals(200, epsilon: 0.5));
    expect(title.right, lessThanOrEqualTo(close.left));
  });
}

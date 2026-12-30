import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/screens/data/card_transition/card_transition.dart";
import "package:yivi_core/src/screens/data/wallet/wallet_detail_scaffold.dart";

import "support/card_details_host.dart";
import "support/test_app.dart";

/// A card's details scrolled down until the list has dropped the card, then
/// swiped back: the card goes back from where the swiped page has it, aside
/// and a little smaller, not from where it would be unswiped (it landed in
/// the stack shifted by the swipe, then jumped into place).
void main() {
  testWidgets("swiped back with the card scrolled away, the card goes back "
      "from where the swiped page draws it", (tester) async {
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
        builder: (context, physics) => ListView(
          controller: transition.detailsScroll,
          physics: physics,
          children: [
            // The card, where the details draw it when open.
            Align(
              child: SizedBox(
                key: transition.cardKey,
                width: transition.snapshot.target.width,
                height: transition.snapshot.target.height,
              ),
            ),
            for (var i = 0; i < 40; i++)
              SizedBox(height: 120, child: Text("row $i")),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final transition = host.current!;
    expect(transition.phase, TransitionPhase.open);
    final target = transition.snapshot.target;

    // Far enough down that the list has dropped the card.
    transition.detailsScroll.jumpTo(2000);
    await tester.pumpAndSettle();
    expect(transition.cardKey.currentContext, isNull);

    // Swiped to the right past half, and let go.
    final swipe = await tester.startGesture(const Offset(100, 400));
    for (var i = 0; i < 13; i++) {
      await swipe.moveBy(const Offset(20, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await swipe.up();
    await tester.pump();
    expect(transition.phase, TransitionPhase.closing);

    // Aside with the page (swiped ~240 to the right), and smaller.
    final drawn = transition.detailsCard;
    expect(drawn.left - target.left, greaterThan(150));
    expect(drawn.width, lessThan(target.width));

    await tester.pumpAndSettle();
    expect(host.current, isNull);
  });

  testWidgets("let go before half way the card stays open, past it or flung a "
      "screen width a second it closes", (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    final host = CardDetailsHost();
    await tester.pumpWidget(testApp(host.build()));
    await tester.pumpAndSettle();

    /// Whether the card is still open after a swipe of [dx] at [speed]
    /// points a second.
    Future<bool> staysOpen(double dx, double speed) async {
      if (host.current == null) {
        host.open(
          "detail",
          details: (context, transition) => WalletDetailScaffold(
            transition: transition,
            closeKey: const Key("detail_close"),
            builder: (context, physics) =>
                ListView(physics: physics, children: const [Text("row")]),
          ),
        );
        await tester.pumpAndSettle();
      }
      await tester.timedDragFrom(
        const Offset(50, 400),
        Offset(dx, 0),
        Duration(milliseconds: (dx / speed * 1000).round()),
      );
      await tester.pumpAndSettle();
      return host.current != null;
    }

    expect(await staysOpen(180, 200), isTrue);
    expect(await staysOpen(260, 200), isFalse);
    expect(await staysOpen(100, 350), isTrue);
    expect(await staysOpen(100, 450), isFalse);
  });
}

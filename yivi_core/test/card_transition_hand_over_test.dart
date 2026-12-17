import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/screens/data/card_transition/card_origin.dart";
import "package:yivi_core/src/screens/data/card_transition/card_transition.dart";
import "package:yivi_core/src/screens/data/card_transition/card_transition_layer.dart";
import "package:yivi_core/src/screens/data/card_transition/choreography.dart";

import "support/pump_translated.dart";
import "support/test_app.dart";

void main() {
  final transitions = GlobalKey<CardTransitionsState>();
  final details = ScrollController();

  /// The home screen with the open-card layer, a card opening from the
  /// middle of the screen to the top of long details.
  Future<CardTransition> open(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 844);
    addTearDown(tester.view.reset);
    await pumpTranslated(
      tester,
      testApp(
        CardTransitions(
          key: transitions,
          child: const Stack(
            children: [
              SizedBox.expand(),
              Positioned.fill(child: OpenCardLayer()),
            ],
          ),
        ),
      ),
    );
    transitions.currentState!.open(
      snapshot: const TransitionSnapshot(
        origin: CardOrigin.stack,
        hash: "picked",
        picked: 0,
        cards: [Rect.fromLTWH(16, 400, 368, 232)],
        target: Rect.fromLTWH(16, 80, 368, 232),
        screenHeight: 844,
      ),
      details: (context, t) => ListView(
        controller: details,
        // The list bounces at its top, as on iOS.
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.only(top: 80),
        children: [
          Center(child: SizedBox(key: t.cardKey, width: 368, height: 232)),
          for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text("$i")),
        ],
      ),
    );
    await tester.pump();
    await tester.pump();
    return transitions.currentState!.current.value!;
  }

  testWidgets("pushed up as it opens, nearly there: open at once, and the "
      "finger scrolls the details", (tester) async {
    final t = await open(tester);
    await tester.pump(const Duration(milliseconds: 220));
    expect(t.phase, TransitionPhase.opening);
    final gesture = await tester.startGesture(const Offset(200, 600));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(t.phase, TransitionPhase.open);
    expect(details.offset, greaterThan(100));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(t.phase, TransitionPhase.open);
  });

  testWidgets("pushed up right after the tap, still far: the card is held", (
    tester,
  ) async {
    final t = await open(tester);
    await tester.pump(const Duration(milliseconds: 30));
    final gesture = await tester.startGesture(const Offset(200, 600));
    await gesture.moveBy(const Offset(0, -20));
    await tester.pump(const Duration(milliseconds: 16));
    expect(t.held, isTrue);
    expect(details.offset, 0);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets("closed while the details bounce back from their top: the card "
      "is drawn from where the details have it, every frame", (tester) async {
    final t = await open(tester);
    await tester.pumpAndSettle();
    expect(t.phase, TransitionPhase.open);
    // Scrolled a little, then dragged down past the top: the list stretches.
    details.jumpTo(40);
    await tester.pump();
    final gesture = await tester.startGesture(const Offset(200, 600));
    for (var i = 0; i < 12; i++) {
      await gesture.moveBy(const Offset(0, 15));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(details.offset, lessThan(-20));
    await gesture.up();
    await tester.pump();
    t.close();

    Rect card() => tester.getRect(find.byKey(t.cardKey));
    final first = card();
    var last = first;
    var frames = 0;
    while (transitions.currentState!.current.value != null && frames < 200) {
      await tester.pump(const Duration(milliseconds: 16));
      if (transitions.currentState!.current.value == null) break;
      final now = card();
      expect(t.detailsCard.top, moreOrLessEquals(now.top, epsilon: 0.01));
      expect(t.detailsCard.left, moreOrLessEquals(now.left, epsilon: 0.01));
      last = now;
      frames++;
    }
    // The list did go on bouncing back under the closing card.
    expect(frames, greaterThan(5));
    expect(first.top - last.top, greaterThan(20));
  });
}

import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/screens/session/layout/session_layout.dart";

/// A request's page on a tablet: its one white card ([SessionCard]).
final sessionCard = find.byKey(const Key("session_card"));

/// The room for content in [card]: 24 in from each side.
Rect sessionCardContent(Rect card) =>
    Rect.fromLTRB(card.left + 24, card.top, card.right - 24, card.bottom);

/// A request's page on a tablet of [size]: one card, [SessionCard.width]
/// wide in the middle of the window and within it, and no flow bar; with
/// [button], the button in the card, as wide as the card less 24 each
/// side, at its foot. Returns the card's rect.
Rect expectSessionCard(WidgetTester tester, Size size, {Finder? button}) {
  expect(sessionCard, findsOneWidget);
  final card = tester.getRect(sessionCard);
  expect(card.width, closeTo(SessionCard.width, 0.5));
  expect(card.center.dx, closeTo(size.width / 2, 0.5));
  expect(card.top, greaterThanOrEqualTo(0));
  expect(card.bottom, lessThanOrEqualTo(size.height));
  expect(find.byKey(const Key("flow_bar")), findsNothing);
  if (button != null) {
    expect(find.descendant(of: sessionCard, matching: button), findsOneWidget);
    final b = tester.getRect(button);
    expect(b.left, closeTo(card.left + 24, 0.5));
    expect(b.right, closeTo(card.right - 24, 0.5));
    expect(b.top, greaterThan(card.top));
    expect(b.bottom, lessThanOrEqualTo(card.bottom - 24 + 0.5));
  }
  return card;
}

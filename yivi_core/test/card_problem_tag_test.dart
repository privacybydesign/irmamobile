import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";

import "helpers/credential_factory.dart";
import "support/test_app.dart";

void main() {
  testWidgets("a card that is revoked or expired says so in a tag; one that "
      "works has none", (tester) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    Credential card({bool revoked = false, int days = 300}) => testCredential(
      type: "pbdf.pbdf.email",
      hash: "h",
      revoked: revoked,
      expiryDate: now + days * 86400,
    );
    late BuildContext context;
    await tester.pumpWidget(
      testApp(
        Builder(
          builder: (c) {
            context = c;
            return CredentialCardArt(
              credential: card(revoked: true),
              width: 320,
              problem: cardProblemOf(c, card(revoked: true)),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(cardProblemOf(context, card()), isNull);
    expect(cardProblemOf(context, card(days: -2)), "Expired");
    expect(cardProblemOf(context, card(revoked: true, days: -2)), "Revoked");
    expect(
      find.descendant(
        of: find.byKey(const Key("card_problem_tag")),
        matching: find.text("Revoked"),
      ),
      findsOneWidget,
    );
  });
}

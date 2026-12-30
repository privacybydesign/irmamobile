import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/log_entry.dart";
import "package:yivi_core/src/screens/session/disclosure/card_spots.dart";

/// A card just added: the wallet knows it by one hash, the request by its
/// instance's.
final _added = Credential(
  credentialId: "irma-demo.sidn-pbdf.email",
  hash: "wallet-hash",
  name: "E-mailadres",
  issuer: TrustedParty(
    id: "issuer",
    name: "Issuer",
    url: null,
    parent: null,
    verified: true,
  ),
  credentialInstanceIds: {CredentialFormat.sdjwtvc: "instance-hash"},
  batchInstanceCountsRemaining: const {},
  attributes: const [],
  revoked: false,
  revocationSupported: false,
  issueUrl: null,
);

void main() {
  test("a card's places: by its wallet hash and by each instance", () {
    final spots = CardSpots();
    expect(spots.ofCard(SpotPage.change, _added), [
      spots.of(SpotPage.change, "wallet-hash"),
      spots.of(SpotPage.change, "instance-hash"),
    ]);
  });

  testWidgets("an added card lands where the page draws it: by its instance", (
    tester,
  ) async {
    final spots = CardSpots();
    final overlay = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          key: overlay,
          children: [
            Positioned(
              left: 20,
              top: 100,
              width: 58,
              height: 37,
              // The page knows the card by its instance's hash.
              child: KeyedSubtree(
                key: spots.of(SpotPage.change, "instance-hash"),
                child: const SizedBox.expand(),
              ),
            ),
          ],
        ),
      ),
    );
    final box = overlay.currentContext!.findRenderObject()! as RenderBox;
    final to = CardSpots.settledBoxOfAny(spots.ofCard(SpotPage.change, _added));
    expect(to(box), const Rect.fromLTWH(20, 100, 58, 37));
    // A page that does not draw it: nowhere yet.
    expect(
      CardSpots.settledBoxOfAny(spots.ofCard(SpotPage.add, _added))(box),
      isNull,
    );
  });
}

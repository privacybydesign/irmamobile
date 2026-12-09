import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../theme/yivi_space.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/credential_card/card_attribute_list.dart";
import "../../../widgets/credential_card/card_tile.dart";

/// A card that comes into the app: its picture, name and [subtitle], and
/// every value it holds under it, the [mismatched] ones in red. No chip:
/// what a request asks for is not marked on it. The card a requestor gives
/// in return on the share screen.
///
/// The values are the whole card, as on its detail screen, not a share:
/// groups fold and a driving licence's categories collapse to the ones held.
/// A card without values has no values row.
class ReceivedCardTile extends StatelessWidget {
  final Credential card;
  final String subtitle;

  /// Claim paths ([claimPathKey]) whose value the request cannot use.
  final Set<String> mismatched;

  /// Beside a [mismatched] value: what is asked ("Gevraagd: Woonplaats
  /// Rijnstad").
  final String? mismatchedTag;

  /// On the tile's head, to see when it has scrolled away.
  final Key? headKey;

  const ReceivedCardTile({
    super.key,
    required this.card,
    required this.subtitle,
    this.mismatched = const {},
    this.mismatchedTag,
    this.headKey,
  });

  @override
  Widget build(BuildContext context) {
    return CardTile(
      art: CredentialCardArt(credential: card, width: CardTile.miniWidth),
      title: card.name,
      subtitle: subtitle,
      headKey: headKey,
      bottomPadding: card.attributes.isEmpty ? YiviSpace.x12 : 0,
      body: [
        if (card.attributes.isNotEmpty)
          CardAttributeList(
            card.attributes,
            credentialId: card.credentialId,
            namespaced: card.isMdoc,
            showDividers: true,
            mismatched: mismatched,
            mismatchedTag: mismatchedTag,
          ),
      ],
    );
  }
}

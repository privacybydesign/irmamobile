import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../theme/yivi_space.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/credential_card/card_attribute_list.dart";
import "../../../widgets/credential_card/card_tile.dart";

/// A card that comes into the app: its picture, name and [subtitle], and
/// every value it holds under it. No chip:
/// what a request asks for is not marked on it. The card a requestor gives
/// in return on the share screen.
///
/// The values are the whole card, as on its detail screen, not a share:
/// groups fold and a driving licence's categories collapse to the ones held.
/// A card without values has no values row.
class ReceivedCardTile extends StatelessWidget {
  final Credential card;
  final String subtitle;

  const ReceivedCardTile({
    super.key,
    required this.card,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return CardTile(
      art: CredentialCardArt(credential: card, width: CardTile.miniWidth),
      title: card.name,
      subtitle: subtitle,
      bottomPadding: card.attributes.isEmpty ? YiviSpace.x12 : 0,
      body: [
        if (card.attributes.isNotEmpty)
          CardAttributeList(
            card.attributes,
            credentialId: card.credentialId,
            namespaced: card.isMdoc,
          ),
      ],
    );
  }
}

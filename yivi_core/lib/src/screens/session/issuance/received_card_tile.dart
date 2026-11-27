import "package:collection/collection.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../util/date_formatter.dart";
import "../../../util/i18n.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/credential_card/card_attribute_list.dart";
import "../../../widgets/credential_card/card_tile.dart";
import "../disclosure/disclosure_words.dart";
import "../models/issuance_view_model.dart";

/// A card that comes into the app: its picture, name and [subtitle], and
/// every value it holds under it, the [mismatched] ones in red. No chip:
/// what a request asks for is not marked on it. The question whether to add an offer,
/// the success after it, and the card a requestor gives in return on the
/// share screen.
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

/// "Valid until {date}" for [card], or null when it does not expire.
String? receivedValidUntil(BuildContext context, Credential card) {
  final expiry = card.expiryDate ?? 0;
  if (expiry <= 0) return null;
  return context.tr("wallet.detail.valid_until", {
    "date": printableDate(
      DateTime.fromMillisecondsSinceEpoch(expiry * 1000),
      context.lang,
    ),
  });
}

/// What comes in the app with [offer]: a tile per card, 12 apart, with how
/// long it is valid (or who gives it) under its name. [firstHeadKey]: on the
/// first tile's head.
List<Widget> receivedCardTiles(
  BuildContext context,
  IssuanceOfferState offer, {
  Key? firstHeadKey,
}) => [
  for (final (i, o) in offer.perCard.indexed)
    Padding(
      padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
      child: ReceivedCardTile(
        key: Key("issuance_card_$i"),
        headKey: i == 0 ? firstHeadKey : null,
        card: o.card,
        subtitle: receivedValidUntil(context, o.card) ?? o.card.issuer.name,
        mismatched: o.mismatchedPaths,
        mismatchedTag: switch (offer.mismatches.firstWhereOrNull(
          (m) => m.credentialId == o.card.credentialId,
        )) {
          final m? => askedText(context, m.asked),
          null => null,
        },
      ),
    ),
];

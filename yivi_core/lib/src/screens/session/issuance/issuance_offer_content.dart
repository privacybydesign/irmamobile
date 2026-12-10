import "dart:math" as math;

import "package:collection/collection.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../theme/yivi_corners.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/date_formatter.dart";
import "../../../util/i18n.dart";
import "../../../widgets/credential_card/attribute_groups/attribute_value_formatting.dart";
import "../../../widgets/credential_card/attribute_list/pinned_path.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/credential_card/card_attribute_list.dart";
import "../../../widgets/credential_card/received_check.dart";
import "../../../widgets/surfaces/surface_card.dart";
import "../../../widgets/text/section_header.dart";
import "../../add_data/add_data_details_content.dart";
import "../../embedded_issuance_flows/documents/nfc_credentials.dart";
import "../disclosure/disclosure_words.dart";
import "../models/issuance_view_model.dart";
import "../result/card_pile.dart";
import "document_issuance_permission.dart";
import "issuer_source_line.dart";

/// The question whether to add an [offer], as step 1 shows a card: top to
/// bottom, the offered card large and centred with its real values (several
/// cards as a [CardPile], the first in front; a document read from its chip
/// with the green check on its corner); the title "{kaartje} toevoegen" or
/// "{n} kaartjes toevoegen"; where the cards come from
/// ([IssuerSourceLine]); then the values. One card: "Dit komt in je app"
/// with its values in one white block; several: per card its picture and
/// name in capitals above its block. A card that expires has "Geldig tot"
/// as its last row; a document shows its data as the document flow does
/// ([DocumentIssuanceData]). Inside a request, a value the request cannot
/// use is red with what is asked beside it.
///
/// In the two columns of a page held sideways, [part] picks the left
/// column (the card, the title, where it comes from) or the right (the
/// values).
class IssuanceOfferContent extends StatelessWidget {
  final IssuanceOfferState offer;
  final AddDataDetailsPart part;

  /// On the title, the page's heading: the bar shows its title once this
  /// has scrolled under it.
  final Key? titleKey;

  /// Opens the issuer's page, from the line saying where the cards come
  /// from.
  final VoidCallback? onIssuer;

  /// The issuer's logo is a hero into the issuer's page.
  final Object? issuerLogoHeroTag;

  /// Above the values: that a card does not count for the request.
  final Widget? note;

  /// Under the values ("Niet toevoegen").
  final Widget? after;

  const IssuanceOfferContent({
    super.key,
    required this.offer,
    this.part = AddDataDetailsPart.all,
    this.titleKey,
    this.onIssuer,
    this.issuerLogoHeroTag,
    this.note,
    this.after,
  });

  /// The width of a card in a pile, at most.
  static const double pileCardWidth = 290;

  /// The width of a card's picture above its values, with several cards.
  static const double headPictureWidth = 36;

  /// Whether [cards] are documents read from their chip.
  static bool isDocument(List<Credential> cards) =>
      cards.isNotEmpty &&
      cards.every((c) => credentialRequiresNfc(c.credentialId));

  @override
  Widget build(BuildContext context) {
    final children = switch (part) {
      AddDataDetailsPart.all => [..._start(context), ..._end(context)],
      AddDataDetailsPart.start => _start(context),
      AddDataDetailsPart.end => _end(context),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  List<Widget> _start(BuildContext context) {
    final palette = YiviPalette.of(context);
    final cards = offer.cards;
    if (cards.isEmpty) return const [];
    final document = isDocument(cards);
    final issuer = offer.issuer;
    final hero = Padding(
      padding: const EdgeInsets.only(top: YiviSpace.x4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (cards.length > 1) {
            // The first card in front: the pile tucks each card under the
            // one before.
            return CardPile(
              cards: cards.reversed.toList(),
              cardWidth: math.min(pileCardWidth, constraints.maxWidth - 72),
            );
          }
          final art = CredentialCardArt(
            key: const Key("issuance_hero"),
            credential: cards.first,
            width: math.min(
              AddDataDetailsContent.heroWidth,
              constraints.maxWidth,
            ),
          );
          return Center(
            child: !document
                ? art
                // Read from the chip: the check the last step just showed.
                : Stack(
                    clipBehavior: Clip.none,
                    children: [
                      art,
                      const Positioned(
                        right: -13,
                        top: -13,
                        child: ReceivedCheck(
                          key: Key("issuance_read_check"),
                          size: 40,
                        ),
                      ),
                    ],
                  ),
          );
        },
      ),
    );
    final title = Padding(
      padding: const EdgeInsets.fromLTRB(4, YiviSpace.x24, 4, 0),
      child: Semantics(
        header: true,
        child: KeyedSubtree(
          key: const Key("issuance_title"),
          child: Text(
            cards.length > 1
                ? context.tr("issuance.title_add_many", {
                    "count": "${cards.length}",
                  })
                : context.tr("data.add.details.title_add", {
                    "name": cards.first.name,
                  }),
            key: titleKey,
            textAlign: TextAlign.center,
            style: palette
                .display(24, weight: FontWeight.w700)
                .copyWith(height: 30 / 24, color: palette.text),
          ),
        ),
      ),
    );
    final source = document
        ? IssuerSourceLine.document(
            documentCredentialId: cards.first.credentialId,
          )
        : issuer == null
        ? null
        : IssuerSourceLine.issuer(
            issuer: issuer,
            onTap: onIssuer,
            logoHeroTag: issuerLogoHeroTag,
          );
    return [
      hero,
      title,
      if (source != null)
        Padding(
          padding: const EdgeInsets.only(top: YiviSpace.x8),
          child: source,
        ),
    ];
  }

  List<Widget> _end(BuildContext context) {
    final cards = offer.cards;
    if (cards.isEmpty) return const [];
    final many = cards.length > 1;
    final document = isDocument(cards);
    // At the top of the right column held sideways.
    final top = part == AddDataDetailsPart.end ? 0.0 : YiviSpace.x24;
    final blocks = [
      for (final o in offer.perCard) _values(context, o, document: document),
    ];
    final note = this.note;
    final after = this.after;
    return [
      if (!many && blocks.first != null) YouGetLabel(top: top),
      if (note != null)
        Padding(
          padding: EdgeInsets.only(
            top: many || blocks.first == null ? top : 0,
            bottom: YiviSpace.x12,
          ),
          child: note,
        ),
      for (final (i, o) in offer.perCard.indexed)
        if (many)
          KeyedSubtree(
            key: Key("issuance_card_$i"),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _CardHead(
                  card: o.card,
                  top: i == 0 && note == null ? top : YiviSpace.x24,
                ),
                ?blocks[i],
              ],
            ),
          )
        else if (blocks[i] case final block?)
          KeyedSubtree(key: Key("issuance_card_$i"), child: block),
      if (after != null)
        Padding(
          padding: const EdgeInsets.only(top: YiviSpace.x8),
          child: after,
        ),
    ];
  }

  /// The values of [o] in one white block; null for a card without values
  /// that does not expire.
  Widget? _values(
    BuildContext context,
    OfferedCard o, {
    required bool document,
  }) {
    final card = o.card;
    if (document) return DocumentIssuanceData(credential: card);
    final until = _validUntil(context, card);
    if (card.attributes.isEmpty && until == null) return null;
    final colors = AttributeColors.of(context);
    // As Details on a card's own page: the rows keep their own room above
    // and below.
    return PinnedPathFrame(
      radius: YiviCorners.cardRadius,
      child: SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (card.attributes.isNotEmpty)
              CardAttributeList(
                card.attributes,
                credentialId: card.credentialId,
                namespaced: card.isMdoc,
                mismatched: o.mismatchedPaths,
                mismatchedTag: switch (offer.mismatches.firstWhereOrNull(
                  (m) => m.credentialId == card.credentialId,
                )) {
                  final m? => askedText(context, m.asked),
                  null => null,
                },
              ),
            if (until != null) ...[
              MergeSemantics(
                key: const Key("issuance_valid_until"),
                child: Padding(
                  // As a row of the list above it.
                  padding: const EdgeInsets.symmetric(vertical: YiviSpace.x8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: YiviSpace.x2,
                    children: [
                      Text(
                        context.tr("credential.valid_until"),
                        style: attributeLabelStyle(context),
                      ),
                      Text(
                        until,
                        style: attributeValueStyle(context, colors.value),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// The date [card] is valid until, or null when it does not expire.
  static String? _validUntil(BuildContext context, Credential card) {
    final expiry = card.expiryDate ?? 0;
    if (expiry <= 0) return null;
    return printableDate(
      DateTime.fromMillisecondsSinceEpoch(expiry * 1000),
      context.lang,
    );
  }
}

/// "This goes in your app", above the values of an offer of one card.
class YouGetLabel extends StatelessWidget {
  final double top;

  const YouGetLabel({super.key, this.top = YiviSpace.x24});

  @override
  Widget build(BuildContext context) =>
      SectionHeader(context.tr("data.add.details.you_get"), top: top);
}

/// Above a card's values when several cards are offered: its picture
/// (36 wide) and its name, as a section heading.
class _CardHead extends StatelessWidget {
  final Credential card;
  final double top;

  const _CardHead({required this.card, required this.top});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(4, top, 4, YiviSpace.x8),
      child: Row(
        spacing: 10,
        children: [
          ExcludeSemantics(
            child: CredentialCardArt(
              credential: card,
              width: IssuanceOfferContent.headPictureWidth,
            ),
          ),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(card.name, style: palette.sectionHeader),
            ),
          ),
        ],
      ),
    );
  }
}

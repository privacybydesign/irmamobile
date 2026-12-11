import "package:collection/collection.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../theme/yivi_corners.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/date_formatter.dart";
import "../../../util/i18n.dart";
import "../../../widgets/credential_card/attribute_list/pinned_path.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/credential_card/card_attribute_list.dart";
import "../../../widgets/credential_card/card_fan.dart";
import "../../../widgets/credential_card/received_check.dart";
import "../../../widgets/surfaces/surface_card.dart";
import "../../../widgets/text/section_header.dart";
import "../../add_data/add_data_details_content.dart";
import "../../embedded_issuance_flows/documents/nfc_credentials.dart";
import "../disclosure/disclosure_words.dart";
import "../disclosure/more_cue.dart";
import "../models/issuance_view_model.dart";
import "../requestor/party_hero.dart";
import "../requestor/requestor_card.dart";
import "document_issuance_permission.dart";
import "issuer_source_line.dart";

/// The question whether to add an [offer]: top to bottom, the offered
/// cards fanned out with their real values and the issuer's logo on their
/// corner ([CardFan], the first card in front; a document read from its
/// chip with the green check on its corner instead); the grey sentence
/// "{n} kaartjes toevoegen van", the issuer's name and the line that says
/// who vouches for it ([PartyHeroText]); then "Dit komt in je app" and one
/// white block per card: its picture and name with "Geldig tot" under it, a
/// hairline, its values. A document shows its data as the document flow
/// does ([DocumentIssuanceData]) under the title "{kaartje} toevoegen".
/// Inside a request, a value the request cannot use is red with what is
/// asked beside it.
///
/// In the two columns of a page held sideways, [part] picks the left
/// column (the cards, the sentence, the issuer) or the right (the values).
class IssuanceOfferContent extends StatelessWidget {
  final IssuanceOfferState offer;
  final AddDataDetailsPart part;

  /// On the title, the page's heading: the bar shows its title once this
  /// has scrolled under it.
  final Key? titleKey;

  /// Opens the issuer's page, from the line saying where the cards come
  /// from.
  final VoidCallback? onIssuer;

  /// Above the values: that a card does not count for the request.
  final Widget? note;

  /// Under the values ("Niet toevoegen").
  final Widget? after;

  /// One key per offered card, on its picture in the fan: where it flies
  /// from into the success page ([CardFan.cardKeys]).
  final List<GlobalKey>? fanKeys;

  /// The cards fan out as the page is first shown ([CardFan.arrive]).
  final bool arrive;

  const IssuanceOfferContent({
    super.key,
    required this.offer,
    this.part = AddDataDetailsPart.all,
    this.titleKey,
    this.onIssuer,
    this.note,
    this.after,
    this.fanKeys,
    this.arrive = false,
  });

  /// The width of a card's picture above its values.
  static const double headPictureWidth = 56;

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
    // Who gives the cards, on their corner; a document is read from its
    // chip, which the check says.
    final fan = CardFan(
      key: const Key("issuance_hero"),
      cards: cards,
      cardKeys: fanKeys,
      arrive: arrive,
      ring: palette.background,
      logo: document || issuer == null
          ? null
          : requestorAvatar(issuer, size: CardFan.logoSize),
    );
    final hero = Padding(
      padding: const EdgeInsets.only(
        top: YiviSpace.x4,
        bottom: CardFan.badgeBelow,
      ),
      child: Center(
        child: !document
            ? fan
            // Read from the chip: the check the last step just showed.
            : Stack(
                clipBehavior: Clip.none,
                children: [
                  fan,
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
      ),
    );
    if (!document && issuer != null) {
      return [
        hero,
        const SizedBox(height: YiviSpace.x16),
        KeyedSubtree(
          key: const Key("issuance_title"),
          child: PartyHeroText(
            requestor: issuer,
            sentence: cards.length > 1
                ? context.tr("issuance.hero.add_many", {
                    "count": "${cards.length}",
                  })
                : context.tr("issuance.hero.add_one"),
            onInfo: onIssuer,
            headingKey: titleKey,
            lineKey: const Key("issuance_source"),
          ),
        ),
      ];
    }
    final title = Padding(
      padding: const EdgeInsets.fromLTRB(4, YiviSpace.x12, 4, 0),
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
    return [
      hero,
      title,
      if (document)
        Padding(
          padding: const EdgeInsets.only(top: YiviSpace.x8),
          child: IssuerSourceLine.document(
            documentCredentialId: cards.first.credentialId,
          ),
        ),
    ];
  }

  List<Widget> _end(BuildContext context) {
    final cards = offer.cards;
    if (cards.isEmpty) return const [];
    final document = isDocument(cards);
    // At the top of the right column held sideways; 14 under the line's
    // room to touch otherwise, as drawn.
    final top = part == AddDataDetailsPart.end ? 0.0 : 14.0;
    final note = this.note;
    final after = this.after;
    return [
      YouGetLabel(top: top),
      if (note != null)
        Padding(
          padding: const EdgeInsets.only(bottom: YiviSpace.x12),
          child: note,
        ),
      for (final (i, o) in offer.perCard.indexed)
        Padding(
          key: Key("issuance_card_$i"),
          padding: EdgeInsets.only(top: i == 0 ? 0 : YiviSpace.x12),
          // Its values count for the "more below" pill of the page.
          child: MoreCueRows(child: _block(context, o, document: document)),
        ),
      if (after != null)
        Padding(
          padding: const EdgeInsets.only(top: YiviSpace.x8),
          child: after,
        ),
    ];
  }

  /// One white block for [o]: the card's picture, name and how long it is
  /// valid, a hairline, and its values. A document: its data as the
  /// document flow shows it.
  Widget _block(BuildContext context, OfferedCard o, {required bool document}) {
    final card = o.card;
    if (document) return DocumentIssuanceData(credential: card);
    final palette = YiviPalette.of(context);
    final until = _validUntil(context, card);
    // As Details on a card's own page: the rows keep their own room above
    // and below.
    return PinnedPathFrame(
      radius: YiviCorners.cardRadius,
      child: SurfaceCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _CardHead(card: card, until: until),
            if (card.attributes.isNotEmpty) ...[
              Divider(height: 1, thickness: 1, color: palette.divider),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  YiviSpace.x16,
                  2,
                  YiviSpace.x16,
                  0,
                ),
                child: CardAttributeList(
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

/// At the top of a card's block: its picture (56 wide), its name, and
/// under the name how long it is valid ([until]; nothing for a card that
/// does not expire).
class _CardHead extends StatelessWidget {
  final Credential card;
  final String? until;

  const _CardHead({required this.card, required this.until});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final until = this.until;
    return Padding(
      padding: const EdgeInsets.fromLTRB(YiviSpace.x16, 14, YiviSpace.x16, 10),
      child: Row(
        spacing: YiviSpace.x12,
        children: [
          ExcludeSemantics(
            child: CredentialCardArt(
              credential: card,
              width: IssuanceOfferContent.headPictureWidth,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    card.name,
                    style: palette
                        .display(16, weight: FontWeight.w600)
                        .copyWith(height: 21 / 16, color: palette.text),
                  ),
                ),
                if (until != null)
                  Text(
                    context.tr("wallet.detail.valid_until", {"date": until}),
                    key: const Key("issuance_valid_until"),
                    style: palette
                        .body(13)
                        .copyWith(
                          height: 18 / 13,
                          color: palette.secondaryText,
                        ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

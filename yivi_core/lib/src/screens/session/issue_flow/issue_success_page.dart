part of "issue_flow_pages.dart";

/// "Success": the added [cards], with the host's words and its way on.
class _IssueSuccessPage extends StatelessWidget {
  final IssueSheetFlow flow;
  final List<Credential> cards;

  const _IssueSuccessPage({required this.flow, required this.cards});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final host = flow.host;
    final keys = flow.keys;
    final offer = cards.isEmpty ? null : host.successOffer?.call(cards);
    if (offer != null) {
      return _SuccessOfferPage(card: cards.first, offer: offer);
    }
    final action = host.successAction(cards);
    final link = host.successLink?.call(cards);
    final linkText = link == null
        ? null
        : TextLink(key: link.key, label: link.label, onPressed: link.onTap);
    final sideways = useSheetColumns(context);
    final linkButton = linkText == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: YiviSpace.x8),
            // Under the words they go with: centred upright, at the start
            // of the column sideways.
            child: sideways
                ? Align(
                    alignment: AlignmentDirectional.centerStart,
                    // Its words flush with the text above (the link pads
                    // its tap area by 8).
                    child: Transform.translate(
                      offset: Offset(
                        Directionality.of(context) == TextDirection.rtl
                            ? 8
                            : -8,
                        0,
                      ),
                      child: linkText,
                    ),
                  )
                : Center(child: linkText),
          );
    // "Success" is the page's heading; the bar names it only once that has
    // scrolled away. The way on is the way out.
    final received = Center(
      child: SizedBox(
        // The card at about four fifths of the page's width (the success
        // picture is the card minus 48 of room for its check).
        width: IssuanceReceived.heroWidth,
        child: IssuanceReceived(
          cards: cards,
          cardKeys: keys.added(cards),
          // Straight from the offer, upright: its cards fly into the pile.
          flyIn: !flow.now.pinShown && !sideways,
        ),
      ),
    );
    final headingKey = keys.title("done_${cards.map((c) => c.hash).join("+")}");
    final heading = PageHeading(
      context.tr("issuance.success_feedback.header"),
      textKey: headingKey,
    );
    final text = Text(
      host.successText(cards),
      key: const Key("sheet_added_text"),
      style: palette.lead,
    );
    final title = SheetTitle(
      context.tr("issuance.success_feedback.header"),
      reveal: SheetTitleReveal.under(headingKey),
    );
    // A phone held sideways: "Success", the words and the way on at the
    // left; the card with its check at the right.
    if (sideways) {
      return SheetPage.split(
        title: title,
        exits: SheetExits(close: SheetClose.none),
        action: action,
        child: SheetSplit(
          start: [heading, text, ?linkButton],
          end: Column(
            key: const Key("sheet_added_values"),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [if (cards.isNotEmpty) received],
          ),
        ),
      );
    }
    return SheetPage.scroll(
      title: title,
      exits: SheetExits(close: SheetClose.none),
      padding: EdgeInsets.symmetric(horizontal: SheetMetrics.of(context).side),
      action: action,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: YiviSpace.x16,
        children: [
          if (cards.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 90), child: received),
          DefaultTextStyle.merge(
            textAlign: TextAlign.center,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: YiviSpace.x16,
              children: [
                Center(child: heading),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: YiviSpace.x24,
                  ),
                  child: text,
                ),
              ],
            ),
          ),
          ?linkButton,
        ],
      ),
    );
  }
}

/// "Success" that leads on ([IssueSheetHost.successOffer]): the added
/// [card] as one row at the top ("Address added"), then a shield, the
/// offer's title, its text and why. Its buttons: the quiet way out at the
/// left, the way on at the right, as on every step. Where the way on is in
/// the bar (a phone held sideways, never a button at the bottom there) the
/// quiet way out is a link under the reasons.
class _SuccessOfferPage extends StatelessWidget {
  final Credential card;
  final IssueSuccessOffer offer;

  const _SuccessOfferPage({required this.card, required this.offer});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final action = offer.action;
    final inBar = Sheet.actionInBar(context);
    final buttons = SheetActionRow(
      primaryKey: action.key,
      primaryLabel: action.label,
      onPrimary: action.enabled ? action.onTap : null,
      primaryLeading: action.busy ? const Spinner.onButton() : null,
      secondaryKey: offer.later.key,
      secondaryLabel: offer.later.label,
      onSecondary: offer.later.enabled ? offer.later.onTap : null,
    );
    return SheetPage.scroll(
      key: const Key("sheet_success_offer"),
      title: SheetTitle(context.tr("issuance.success_feedback.header")),
      exits: SheetExits(close: SheetClose.none),
      padding: EdgeInsets.symmetric(horizontal: SheetMetrics.of(context).side),
      action: inBar ? action : null,
      bottom: inBar ? null : buttons,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: YiviSpace.x8),
          SurfaceCard(
            key: const Key("sheet_success_offer_added"),
            padding: const EdgeInsets.fromLTRB(
              YiviSpace.x12,
              YiviSpace.x12,
              YiviSpace.x16,
              YiviSpace.x12,
            ),
            child: Row(
              spacing: YiviSpace.x16,
              children: [
                ExcludeSemantics(
                  child: SizedBox(
                    width: 98,
                    height: 66,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: 0,
                          top: 8,
                          child: Transform.rotate(
                            angle: IssuanceReceived.tilt,
                            child: CredentialCardArt(
                              credential: card,
                              width: 88,
                              hintText: ownCardHint(card),
                            ),
                          ),
                        ),
                        const Positioned(
                          right: 0,
                          top: 0,
                          child: ReceivedCheck(size: 26),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr("secure.added", {"name": card.name}),
                        style: palette
                            .body(16, weight: FontWeight.w600)
                            .copyWith(color: palette.successTextInk),
                      ),
                      Text(
                        context.tr("secure.added_text"),
                        style: palette.rowSubtitle.copyWith(
                          color: palette.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: YiviSpace.x32),
          Center(
            child: ExcludeSemantics(
              child: IconSquare(
                icon: Icons.shield_outlined,
                fill: palette.infoSurface,
                ink: palette.link,
                size: 84,
                iconSize: 42,
                radius: 42,
              ),
            ),
          ),
          const SizedBox(height: YiviSpace.x16),
          PageHeading(
            offer.title,
            textKey: const Key("sheet_success_offer_title"),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: YiviSpace.x8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x8),
            child: Text(
              offer.text,
              textAlign: TextAlign.center,
              style: palette.lead,
            ),
          ),
          const SizedBox(height: YiviSpace.x24),
          InsetGroup(
            dividerIndent: 50,
            children: [
              for (final (icon, text) in offer.reasons)
                MergeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: YiviSpace.x16,
                      vertical: YiviSpace.x12,
                    ),
                    child: Row(
                      spacing: YiviSpace.x12,
                      children: [
                        Icon(icon, size: 22, color: palette.link),
                        Expanded(child: Text(text, style: palette.paragraph)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: YiviSpace.x16),
          if (inBar) ...[
            Center(
              child: TextLink(
                key: offer.later.key,
                label: offer.later.label,
                onPressed: offer.later.enabled ? offer.later.onTap : null,
              ),
            ),
            const SizedBox(height: YiviSpace.x16),
          ],
        ],
      ),
    );
  }
}

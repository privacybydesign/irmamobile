part of "issue_flow_pages.dart";

/// Step 1: what the card is, as on the add-data page. It stays under the
/// pages of step 2, which go back to it.
class _IssueDetailsPage extends StatelessWidget {
  final IssueSheetFlow flow;
  final CredentialDescriptor d;
  final Faq? faq;

  /// Where this card stands in a way of several ("Kaartje 1 van 2"), shown
  /// at the top; null for a card on its own.
  final CardOfSet? cardOfSet;

  /// The sheet opened on these details: they are its first page, with its
  /// close button as the way out instead of back.
  final bool openedOnCard;

  const _IssueDetailsPage({
    required this.flow,
    required this.d,
    required this.faq,
    required this.openedOnCard,
    this.cardOfSet,
  });

  @override
  Widget build(BuildContext context) {
    final keys = flow.keys;
    final headingKey = keys.title("details_${d.credentialId}");
    // One way on: dragging the sheet down and back are the way out.
    final action = SheetAction(
      key: const Key("sheet_go_button"),
      label: context.tr("data.add.details.get_button"),
      onTap: () => flow.add(d),
    );
    final howIntro = flow.howIntroOf(context, d);
    // Add data's e-mail card while nothing is linked: adding it also secures
    // the app (its "Success" offers that), and the page says so. Not when
    // it is added for a request: then that "Success" doesn't.
    final mayOffer = flow.host.request == null && isEmailCard(d.credentialId);
    Widget part(AddDataDetailsPart part) => AddDataDetailsContent(
      credential: d,
      securesApp: mayOffer,
      faq: faq,
      titleKey: headingKey,
      howIntro: howIntro,
      part: part,
      onIssuer: flow.controller.openDetailsIssuer,
      issuerLogoHeroTag: keys.issuerLogo("details"),
      onInfo: flow.controller.openDetailsInfo,
    );
    // "Add {name}" names the page; the card's name is its heading, and the
    // bar shows the card only once that has scrolled under it.
    final title = SheetTitle(
      context.tr("data.add.details.title_add", {"name": d.name}),
      widget: _cardTitle(d),
      centred: true,
      reveal: SheetTitleReveal.under(headingKey),
    );
    // The sheet's first page has no back: its close button is the way out,
    // where back is on the pages after it. Otherwise left by back or by
    // dragging its header down.
    final exits = SheetExits(
      onBack: openedOnCard ? null : flow.leave,
      close: openedOnCard ? SheetClose.start : SheetClose.none,
    );
    // Inside a request, a claim it allows several values of: which.
    final requestor = flow.host.request?.requestor.name;
    final choices = [
      if (requestor != null)
        for (final a in d.attributes)
          if (allowedValues(a).length > 1) a,
    ];
    final oneOf = choices.isEmpty
        ? null
        : _AllowedValuesSection(requestor: requestor!, attributes: choices);
    // A way of several cards: which one this is ("Kaartje 1 van 2").
    final set = cardOfSet;
    final palette = YiviPalette.of(context);
    final setLine = set == null
        ? null
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x4),
            child: Text(
              cardOfSetText(context, set),
              key: const Key("add_details_card_of_set"),
              style: palette
                  .body(14, weight: FontWeight.w600)
                  .copyWith(color: palette.secondaryText),
            ),
          );
    // A phone held sideways: the card, its name and the intro at the left,
    // what you get at the right; the way on is in the bar.
    if (useSheetColumns(context)) {
      return SheetPage.split(
        title: title,
        exits: exits,
        action: action,
        bottomInBar: true,
        child: SheetSplit(
          start: [
            if (setLine != null) ...[
              setLine,
              const SizedBox(height: YiviSpace.x12),
            ],
            part(AddDataDetailsPart.start),
          ],
          end: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: YiviSpace.x12,
            children: [part(AddDataDetailsPart.end), ?oneOf],
          ),
        ),
      );
    }
    return SheetPage.scroll(
      title: title,
      exits: exits,
      padding: EdgeInsets.symmetric(horizontal: SheetMetrics.of(context).side),
      action: action,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: YiviSpace.x16,
        children: [?setLine, part(AddDataDetailsPart.all), ?oneOf],
      ),
    );
  }
}

/// A page behind step 1 ("Wat kan ik ermee", "Hoe werkt het"): its
/// heading and the store's words in white blocks; back to the details.
class _IssueDetailsInfoPage extends StatelessWidget {
  final IssueSheetFlow flow;
  final CredentialDescriptor d;
  final DetailsInfoKind kind;
  final Faq? faq;

  const _IssueDetailsInfoPage({
    required this.flow,
    required this.d,
    required this.kind,
    required this.faq,
  });

  @override
  Widget build(BuildContext context) {
    final howIntro = flow.howIntroOf(context, d);
    final info = DetailsInfo.of(faq, howIntro: howIntro);
    final title = DetailsInfo.titleOf(context, kind);
    final heading = flow.keys.title("details_info_${d.credentialId}");
    return SheetPage.scroll(
      key: Key("details_info_page_${kind.name}"),
      // The card in the bar from the start.
      title: SheetTitle(title, widget: _cardTitle(d), centred: true),
      exits: SheetExits(onBack: flow.controller.closeDetailsInfo),
      padding: EdgeInsets.fromLTRB(
        SheetMetrics.of(context).side,
        0,
        SheetMetrics.of(context).side,
        YiviSpace.x24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              YiviSpace.x4,
              YiviSpace.x4,
              YiviSpace.x4,
              18,
            ),
            child: PageHeading(title, textKey: heading),
          ),
          DetailsInfoContent(info: info, kind: kind),
        ],
      ),
    );
  }
}

/// "{requestor} vraagt een van deze" (2.12): per claim the request allows
/// several values of, its name above the full list.
class _AllowedValuesSection extends StatelessWidget {
  final String requestor;
  final List<Attribute> attributes;

  const _AllowedValuesSection({
    required this.requestor,
    required this.attributes,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Column(
      key: const Key("add_details_one_of"),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 32 under the part above: its column keeps 16 (12 held sideways).
        SectionHeader(
          context.tr("share.addstep.asked_section", {"requestor": requestor}),
          top: YiviSpace.x16,
        ),
        SurfaceCard(
          padding: const EdgeInsets.all(YiviSpace.x16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: YiviSpace.x12,
            children: [
              for (final a in attributes)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.effectiveDisplayName,
                      style: attributeLabelStyle(context),
                    ),
                    Text(
                      joinOr(context, [
                        for (final v in allowedValues(a))
                          localizedAttributeText(context, v) ?? "",
                      ]),
                      style: attributeValueStyle(context, palette.text),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

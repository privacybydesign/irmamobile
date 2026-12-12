import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../models/credential_store.dart";
import "../../providers/email_linking_provider.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/i18n.dart";
import "../../widgets/credential_card/add_plus_badge.dart";
import "../../widgets/credential_card/credential_type_thumbnail.dart";
import "../../widgets/flight/flight.dart";
import "../../widgets/surfaces/inset_group.dart";
import "../../widgets/surfaces/list_row.dart";
import "../../widgets/text/section_header.dart";
import "../session/requestor/requestor_card.dart";
import "add_data_row.dart";
import "card_fields_preview.dart";
import "details_info.dart";

/// Which part of the details to show: all of it, or (in the two columns of a
/// sheet held sideways, [SheetSplit]) the left column (the card and the
/// title) or the right (what comes in the app, the issuer and the rows).
enum AddDataDetailsPart { all, start, end }

/// Step 1 of adding a card: what you get. Top to bottom: the card as it
/// will be in the app, large and centred, with an empty dashed slot where
/// each value will be ([CredentialTypeCard]); the title "{kaartje}
/// toevoegen" centred under it; "Dit komt in je app" with the names of its
/// fields; "Uitgever" with the issuer's card (it opens the issuer's page);
/// then two rows to the pages behind it ("Wat kan ik ermee?", "Hoe werkt
/// het?"), each only when its page has something to say.
class AddDataDetailsContent extends StatelessWidget {
  final CredentialDescriptor credential;
  final Faq? faq;

  /// The card at the top: where a card lifted from the share screen lands
  /// ([FlightSpot]).
  final GlobalKey? heroKey;

  /// The title, the page's heading: the bar shows its title once this has
  /// scrolled under it.
  final GlobalKey? titleKey;

  /// What happens when adding it, for Yivi's own ways (an e-mail code, a
  /// document scan): the first paragraph of "Hoe werkt het".
  final String? howIntro;
  final AddDataDetailsPart part;

  /// Opens the issuer's page (the card is the button); null: it is not.
  final VoidCallback? onIssuer;

  /// The issuer's logo is a hero into the issuer's page
  /// ([RequestorLogo.heroTag]).
  final Object? issuerLogoHeroTag;

  /// Opens the page behind a row; no rows when null.
  final void Function(DetailsInfoKind kind)? onInfo;

  /// The e-mail card in Add data: under the title, "Also secures your app"
  /// while no address is linked.
  final bool securesApp;

  const AddDataDetailsContent({
    super.key,
    required this.credential,
    this.faq,
    this.heroKey,
    this.titleKey,
    this.howIntro,
    this.part = AddDataDetailsPart.all,
    this.onIssuer,
    this.issuerLogoHeroTag,
    this.onInfo,
    this.securesApp = false,
  });

  /// The card's width at the top, at most; less when the page is narrower.
  static const double heroWidth = 312;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final faq = this.faq;
    final info = DetailsInfo.of(faq, howIntro: howIntro);
    final content = (faq?.content ?? "").replaceAll("\\n", "\n\n").trim();
    final names = [
      for (final a in credential.attributes) a.effectiveDisplayName,
    ].where((n) => n.isNotEmpty).toList();

    // The plus on its corner, as on a card to add on the share screen.
    final hero = Padding(
      padding: const EdgeInsets.only(top: YiviSpace.x4),
      child: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              FlightSpot.maybe(
                heroKey,
                CredentialTypeCard(
                  key: const Key("add_data_details_hero"),
                  descriptor: credential,
                  width: constraints.maxWidth < heroWidth
                      ? constraints.maxWidth
                      : heroWidth,
                ),
              ),
              const Positioned(
                right: -AddPlusBadge.overhang,
                bottom: -AddPlusBadge.overhang,
                child: ExcludeSemantics(child: AddPlusBadge()),
              ),
            ],
          ),
        ),
      ),
    );
    final title = Padding(
      padding: const EdgeInsets.fromLTRB(
        YiviSpace.x4,
        YiviSpace.x24,
        YiviSpace.x4,
        0,
      ),
      child: Semantics(
        header: true,
        child: Text(
          context.tr("data.add.details.title_add", {"name": credential.name}),
          key: titleKey ?? const Key("add_data_details_name"),
          textAlign: TextAlign.center,
          style: palette.titleStep,
        ),
      ),
    );
    final secures = !securesApp
        ? null
        : Consumer(
            builder: (context, ref, _) => !ref.watch(emailLinkAvailableProvider)
                ? const SizedBox.shrink()
                : const Padding(
                    padding: EdgeInsets.fromLTRB(
                      YiviSpace.x4,
                      YiviSpace.x8,
                      YiviSpace.x4,
                      0,
                    ),
                    child: Align(
                      alignment: Alignment.center,
                      child: SecuresAppChip(),
                    ),
                  ),
          );
    final issuer = [
      _Label(context.tr("data.add.details.issuer")),
      KeyedSubtree(
        key: const Key("add_data_details_issuer"),
        child: RequestorCard.compact(
          requestor: credential.issuer,
          onInfo: onIssuer,
          logoHeroTag: issuerLogoHeroTag,
        ),
      ),
    ];
    final youGet = [
      // Under the title (as close as before), or at the top of the right
      // column held sideways.
      _Label(
        context.tr("data.add.details.you_get"),
        top: part == AddDataDetailsPart.end ? 0 : YiviSpace.x24,
      ),
      CardFieldNames(
        names: names,
        text: names.isEmpty && content.isNotEmpty
            ? DetailsMarkdown(content)
            : null,
      ),
    ];
    final open = onInfo;
    final kinds = [
      if (open != null)
        for (final k in DetailsInfoKind.values)
          if (info.has(k)) k,
    ];
    final rows = kinds.isEmpty
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: YiviSpace.x24),
            child: InsetGroup(
              key: const Key("add_data_details_rows"),
              children: [
                for (final k in kinds)
                  ListRow(
                    key: Key("add_data_details_${k.name}"),
                    title: DetailsInfo.titleOf(context, k),
                    dense: true,
                    link: true,
                    onTap: () => open!(k),
                  ),
              ],
            ),
          );

    final children = switch (part) {
      AddDataDetailsPart.all => [
        hero,
        title,
        ?secures,
        ...youGet,
        ...issuer,
        ?rows,
      ],
      AddDataDetailsPart.start => [hero, title, ?secures],
      AddDataDetailsPart.end => [...youGet, ...issuer, ?rows],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

/// The section heading above a block.
class _Label extends StatelessWidget {
  final String text;
  final double top;

  const _Label(this.text, {this.top = YiviSpace.x32});

  @override
  Widget build(BuildContext context) => SectionHeader(text, top: top);
}

import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/log_entry.dart";
import "../../../models/session_state.dart";
import "../../../theme/yivi_corners.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../../widgets/credential_card/attribute_groups/attribute_value_formatting.dart";
import "../../../widgets/credential_card/attribute_list/pinned_path.dart";
import "../../../widgets/credential_card/card_attribute_list.dart";

/// The values of [card] as the disclosure screens show them: the app's
/// attribute list without a card around it, the name above each value. A
/// card shared without values is one row: its name above "Alleen dat je dit
/// kaartje hebt". A value [requestor] keeps gets a marker.
class DisclosureValueList extends StatelessWidget {
  final String name;
  final String credentialId;
  final List<Attribute> attributes;

  /// An mdoc's values are in namespaces.
  final bool namespaced;
  final String requestor;

  /// Whether nested values fold (the overview and the change page); never in
  /// a sheet, where cards are compared.
  final bool foldable;

  DisclosureValueList({
    super.key,
    required SelectableCredentialInstance card,
    required this.requestor,
    this.foldable = false,
  }) : name = card.name,
       credentialId = card.credentialId,
       attributes = card.attributes,
       namespaced = card.format == CredentialFormat.msoMdoc;

  /// The values of a card as the log kept them, for a past request's
  /// details: the same rows as when they were shared.
  DisclosureValueList.logged({
    super.key,
    required LogCredential card,
    required this.requestor,
    this.foldable = false,
  }) : name = card.name,
       credentialId = card.credentialId,
       attributes = card.attributes,
       namespaced = card.formats.contains(CredentialFormat.msoMdoc);

  @override
  Widget build(BuildContext context) {
    if (attributes.isEmpty) {
      final palette = YiviPalette.of(context);
      return AttributeRowMark(
        child: Padding(
          // As a row of the list.
          padding: const EdgeInsets.symmetric(vertical: YiviSpace.x8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: YiviSpace.x2,
            children: [
              Text(name, style: attributeLabelStyle(context)),
              Text(
                context.tr("share.values.bare"),
                style: attributeValueStyle(context, palette.text),
              ),
            ],
          ),
        ),
      );
    }
    return CardAttributeList(
      attributes,
      credentialId: credentialId,
      namespaced: namespaced,
      disclosure: true,
      foldable: foldable,
      ageDisplay: AgeDisplay.collapsed,
      keptLabel: context.tr("share.keep.marker_label", {
        "requestor": requestor,
      }),
    );
  }
}

/// The white card the values are listed in (the share screen's, and a past
/// request's in its activity): the surface colour, 12 round. Its lists pin
/// their path under the page's bar ([PinnedPathFrame]).
class DisclosureValueCard extends StatelessWidget {
  final List<Widget> children;
  const DisclosureValueCard({super.key, required this.children});

  static const _radius = YiviCorners.cardRadius;

  @override
  Widget build(BuildContext context) => PinnedPathFrame(
    radius: _radius,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: YiviPalette.of(context).surface,
        borderRadius: _radius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

/// Where another card's values start, in a list of the values of several
/// cards: a hairline from edge to edge of the white card, 8 above and below.
/// Never between the values of one card.
class CardValuesLine extends StatelessWidget {
  const CardValuesLine({super.key});

  static const lineKey = Key("card_values_line");

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: YiviSpace.x8),
    child: Container(
      key: lineKey,
      height: 1,
      color: YiviPalette.of(context).divider,
    ),
  );
}

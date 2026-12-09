import "package:collection/collection.dart";
import "package:material_ui/material_ui.dart";

import "../../models/credential.dart";
import "../../search/credential_field_search.dart";
import "../../theme/theme.dart";
import "../../theme/yivi_motion.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/i18n.dart";
import "../surfaces/base64_image.dart";
import "../surfaces/row_highlight.dart";
import "../surfaces/status_chip.dart";
import "../text/search_mark.dart";
import "../text/translated_text.dart";
import "attribute_groups/attribute_group.dart";
import "attribute_groups/attribute_value_formatting.dart";
import "attribute_list/attribute_tree.dart";
import "attribute_list/value_tag.dart";
import "attribute_photo.dart";
import "models/credential_card_layout.dart";

part "attribute_list/attribute_nested.dart";
part "attribute_list/attribute_rows.dart";

/// How `overNN` age attributes are listed.
enum AgeDisplay {
  /// One row per attribute, like any other.
  perAttribute,

  /// One row with the highest age that is true and the lowest that is false,
  /// and a link that expands it into one chip per age.
  collapsed,
}

/// Marks one row of values (a name above its value) in a [CardAttributeList],
/// so a page can count the rows it shows, as the share overview counts the
/// ones still below the screen. Draws [child] as it is.
class AttributeRowMark extends StatelessWidget {
  final Widget child;

  const AttributeRowMark({super.key, required this.child});

  @override
  Widget build(BuildContext context) => child;
}

class CardAttributeList extends StatelessWidget {
  final List<Attribute> attributes;
  final List<Attribute>? compareTo;

  /// When true, each leaf/primarray row draws a 1px horizontal divider at
  /// its bottom (suppressed on the last row of any parent group).
  final bool showDividers;

  /// Credential type id; selects the attribute group renderers.
  final String? credentialId;

  /// Overrides the registry lookup for [credentialId] (tests).
  final List<AttributeGroupRenderer>? renderers;

  /// The attributes are being shared (a disclosure), not the whole credential.
  final bool disclosure;

  /// Whether nested objects and items fold. By default only a credential's
  /// own values do: not when they are shared ([disclosure]) or compared.
  final bool? foldable;

  /// A value the requestor keeps (its [Attribute.intentToRetain]) gets a
  /// marker, with this as what a screen reader says of it. Null: no markers.
  final String? keptLabel;
  final AgeDisplay ageDisplay;
  final CredentialCardLayout layout;

  /// Claim paths (see [claimPathKey]) whose value does not match what is
  /// needed: they are shown in the error colour.
  final Set<String> mismatched;

  /// Claim paths whose value is exactly what is asked for: shown in the
  /// success colour.
  final Set<String> matched;

  /// A tag beside a [matched] value ("✓ Exactly what they ask"), and beside
  /// a [mismatched] one ("Asked: …").
  final String? matchedTag;
  final String? mismatchedTag;

  /// A single value whose label is this (the card's name, "Email address"
  /// on the card "Email address") is shown without its label.
  final String? hideLabel;

  /// The field a search found the card by (a claim path key): its row is lit,
  /// with the searched text ([foundQuery]) marked, and carries [foundKey] so
  /// the screen can bring it into view.
  final String? found;
  final String foundQuery;
  final GlobalKey? foundKey;
  // The claim paths start with an mso_mdoc namespace: who defined the data
  // element, not a part of the credential, so it never gets a level.
  final bool namespaced;

  /// The rows as an iOS inset-grouped list (Settings, Contacts): at least
  /// 44 high, a label over its value about 60 (8 above and below), 2
  /// between a label and its value.
  /// The card around the list then has no padding of its own above and
  /// below. Off: the tighter rows of the share and add screens.
  final bool grouped;

  const CardAttributeList(
    this.attributes, {
    this.compareTo,
    this.showDividers = false,
    this.credentialId,
    this.renderers,
    this.disclosure = false,
    this.foldable,
    this.keptLabel,
    this.ageDisplay = AgeDisplay.perAttribute,
    this.layout = CredentialCardLayout.standard,
    this.mismatched = const {},
    this.matched = const {},
    this.matchedTag,
    this.mismatchedTag,
    this.hideLabel,
    this.found,
    this.foundQuery = "",
    this.foundKey,
    this.namespaced = false,
    this.grouped = false,
  });

  @override
  Widget build(BuildContext context) {
    final nodes = buildAttributeTree(
      attributes,
      credentialId: credentialId,
      renderers: renderers,
      compareTo: compareTo,
      mismatched: mismatched,
      matched: matched,
      found: found == null
          ? null
          : (claimKey: found!, key: foundKey, query: foundQuery),
      namespaced: namespaced,
      collapseAges: ageDisplay == AgeDisplay.collapsed,
    );
    final ctx = _Ctx(
      foldable: foldable ?? (!disclosure && compareTo == null),
      showDividers: showDividers,
      disclosure: disclosure,
      layout: layout,
      matchedTag: matchedTag,
      mismatchedTag: mismatchedTag,
      hideLabel: attributes.length == 1 ? hideLabel : null,
      keptLabel: keptLabel,
      grouped: grouped,
    );
    return _NestedList(nodes: nodes, ctx: ctx);
  }
}

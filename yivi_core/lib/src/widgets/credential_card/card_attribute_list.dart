import "package:collection/collection.dart";
import "package:material_ui/material_ui.dart";

import "../../models/credential.dart";
import "../../search/credential_field_search.dart";
import "../../theme/yivi_motion.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/i18n.dart";
import "../surfaces/base64_image.dart";
import "../surfaces/row_highlight.dart";
import "../text/search_mark.dart";
import "../text/translated_text.dart";
import "attribute_groups/attribute_group.dart";
import "attribute_groups/attribute_value_formatting.dart";
import "attribute_list/attribute_tree.dart";
import "attribute_list/pinned_path.dart";
import "attribute_list/show_more_link.dart";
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

/// The room above and below each row of values of the [CardAttributeList]s
/// under it, in place of the 8 of a phone ([_FlatRow]): more on the list
/// pages of a tablet.
class AttributeRowRoom extends InheritedWidget {
  final double room;

  const AttributeRowRoom({super.key, required this.room, required super.child});

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AttributeRowRoom>()?.room ??
      _FlatRow._padding;

  @override
  bool updateShouldNotify(AttributeRowRoom old) => old.room != room;
}

class CardAttributeList extends StatelessWidget {
  final List<Attribute> attributes;
  final List<Attribute>? compareTo;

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

  /// The field a search found the card by (a claim path key): its row is lit,
  /// with the searched text ([foundQuery]) marked, and carries [foundKey] so
  /// the screen can bring it into view.
  final String? found;
  final String foundQuery;
  final GlobalKey? foundKey;
  // The claim paths start with an mso_mdoc namespace: who defined the data
  // element, not a part of the credential, so it never gets a level.
  final bool namespaced;

  const CardAttributeList(
    this.attributes, {
    this.compareTo,
    this.credentialId,
    this.renderers,
    this.disclosure = false,
    this.foldable,
    this.keptLabel,
    this.ageDisplay = AgeDisplay.collapsed,
    this.layout = CredentialCardLayout.standard,
    this.mismatched = const {},
    this.matched = const {},
    this.matchedTag,
    this.mismatchedTag,
    this.found,
    this.foundQuery = "",
    this.foundKey,
    this.namespaced = false,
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
      disclosure: disclosure,
      layout: layout,
      matchedTag: matchedTag,
      mismatchedTag: mismatchedTag,
      keptLabel: keptLabel,
    );
    return _NestedList(nodes: nodes, ctx: ctx);
  }
}

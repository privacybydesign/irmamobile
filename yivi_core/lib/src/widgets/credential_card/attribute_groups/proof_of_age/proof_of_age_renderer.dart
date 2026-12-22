import "package:flutter_i18n/flutter_i18n.dart";
import "package:material_ui/material_ui.dart";

import "../../../../models/schemaless/schemaless_events.dart" as schemaless;
import "../../../../theme/theme.dart";
import "../../../translated_text.dart";
import "../attribute_group.dart";
import "../attribute_value_formatting.dart";

/// Draws the `age_over_NN` attributes of a proof of age as one row with the
/// highest age reached, or the lowest one not reached when none is.
class ProofOfAgeRenderer implements AttributeGroupRenderer {
  const ProofOfAgeRenderer();

  static final _ageOver = RegExp(r"^age_over_(\d+)$");

  @override
  AttributeGroup? claim(
    List<schemaless.Attribute> available, {
    List<schemaless.Attribute>? compareTo,
    bool disclosure = false,
  }) {
    // Comparing against another credential needs every age on its own row, and
    // sharing has to show each age that is shared.
    if (compareTo != null || disclosure) return null;

    final claimed = <schemaless.Attribute>[];
    final reached = <int>[];
    final notReached = <int>[];
    for (final attribute in available) {
      final age = _ageOf(attribute);
      final over = attribute.value?.boolValue;
      if (age == null || over == null) continue;
      claimed.add(attribute);
      (over ? reached : notReached).add(age);
    }
    if (claimed.isEmpty) return null;

    final (key, age) = reached.isNotEmpty
        ? ("credential.age.over", reached.reduce((a, b) => a > b ? a : b))
        : (
            "credential.age.not_over",
            notReached.reduce((a, b) => a < b ? a : b),
          );

    return AttributeGroup(
      claimed: claimed,
      placement: const AttributeGroupPlacement.top(),
      build: (context) {
        final theme = IrmaTheme.of(context);
        return Column(
          mainAxisSize: .min,
          crossAxisAlignment: .start,
          children: [
            TranslatedText(
              "credential.age.label",
              style: attributeLabelStyle(theme),
            ),
            Text(
              FlutterI18n.translate(
                context,
                key,
                translationParams: {"age": "$age"},
              ),
              style: attributeValueStyle(theme, theme.dark),
            ),
          ],
        );
      },
    );
  }

  static int? _ageOf(schemaless.Attribute attribute) {
    final claim = attribute.claimPath.lastOrNull;
    if (claim is! String) return null;
    final age = _ageOver.firstMatch(claim)?.group(1);
    return age == null ? null : int.parse(age);
  }
}

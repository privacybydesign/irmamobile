import "package:flutter/foundation.dart";
import "package:flutter_i18n/flutter_i18n.dart";
import "package:intl/intl.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../theme/theme.dart";
import "../../../theme/yivi_palette.dart";
import "../../../util/i18n.dart";
import "../../surfaces/base64_image.dart";
import "../models/credential_card_layout.dart";

// Text styles and value formatting shared by the attribute list and by
// attribute group renderers, so a group can match the look of ordinary rows.
// Renderers are free not to use them.

/// The colour of a value checked against what was asked: green when it
/// [matches], red when not, the plain value colour when it was not checked
/// (null).
Color comparedValueColor(BuildContext context, bool? matches) =>
    switch (matches) {
      null => AttributeColors.of(context).value,
      true => YiviPalette.of(context).successTextInk,
      false => YiviPalette.of(context).danger,
    };

/// Text colours for attribute rows, which follow the app's brightness so the
/// list stays readable in dark mode.
class AttributeColors {
  final Color value;
  final Color label;
  final Color eyebrow;
  final Color muted;
  final Color divider;

  const AttributeColors._({
    required this.value,
    required this.label,
    required this.eyebrow,
    required this.muted,
    required this.divider,
  });

  static AttributeColors of(BuildContext context) {
    if (YiviPalette.of(context).isDark) {
      return AttributeColors._(
        value: YiviPalette.dark.text,
        label: const Color(0xFFB4B4BC),
        eyebrow: const Color(0xFF9A9AA3),
        muted: const Color(0xFF85858E),
        divider: const Color(0x24FFFFFF),
      );
    }
    return AttributeColors._(
      value: YiviPalette.of(context).text,
      label: YiviPalette.of(context).heading,
      eyebrow: YiviPalette.of(context).secondaryText,
      muted: YiviPalette.of(context).faint,
      divider: YiviPalette.of(context).divider,
    );
  }
}

TextStyle attributeLabelStyle(
  BuildContext context, {
  CredentialCardLayout layout = CredentialCardLayout.standard,
}) => TextStyle(
  fontFamily: YiviTheme.of(context).secondaryFontFamily,
  fontSize: 14,
  height: layout == .document ? CredentialCardLayout.smallLineHeight : null,
  fontWeight: FontWeight.w400,
  color: AttributeColors.of(context).label,
);

TextStyle attributeValueStyle(
  BuildContext context,
  Color color, {
  CredentialCardLayout layout = CredentialCardLayout.standard,
}) => TextStyle(
  fontFamily: YiviTheme.of(context).primaryFontFamily,
  fontSize: 16,
  height: layout == .document ? CredentialCardLayout.bodyLineHeight : null,
  fontWeight: layout == .document ? FontWeight.w700 : FontWeight.w600,
  color: color,
);

String _formatAttributeBool(BuildContext context, bool? value) {
  if (value == null) return "";
  return context.tr(value ? "credential.boolean_yes" : "credential.boolean_no");
}

/// Formats any non-image attribute value as text, by type and display hint.
/// Image values have no text form and come out as their raw string, if any.
String formatAttributeValue(BuildContext context, AttributeValue value) =>
    switch (value.type) {
      AttributeType.string => _formatAttributeString(context, value),
      AttributeType.integer => value.intValue?.toString() ?? "",
      AttributeType.boolean => _formatAttributeBool(context, value.boolValue),
      AttributeType.image || AttributeType.base64Image => value.string ?? "",
    };

/// Whether two values hold the same data, whatever their type. A boolean or
/// integer keeps its data outside [AttributeValue.string], so
/// comparing strings alone would call every pair of them equal.
bool attributeValuesEqual(AttributeValue? a, AttributeValue? b) =>
    _comparable(a) == _comparable(b);

Object? _comparable(AttributeValue? v) =>
    v?.string ?? v?.boolValue ?? v?.intValue ?? v?.base64Image ?? v?.imagePath;

/// Formats a string attribute value. A value with a "currency:<code>" display
/// hint is shown as an amount in that currency for the app's locale (e.g.
/// "€ 12,50"); anything else, including values from irmago versions that don't
/// send display hints, is shown as the raw string.
String _formatAttributeString(BuildContext context, AttributeValue value) {
  final raw = value.string ?? "";
  final hint = value.displayHint;
  if (hint == null || !hint.startsWith(_currencyHintPrefix)) return raw;
  final currency = hint.substring(_currencyHintPrefix.length);
  final locale = FlutterI18n.currentLocale(context)?.toLanguageTag();
  return formatCurrencyAmount(raw, currency, locale) ?? raw;
}

const _currencyHintPrefix = "currency:";
// At most 12 integer digits keep the amount exact in a double, with up to
// three decimals.
final _currencyAmount = RegExp(r"^-?[0-9]{1,12}(\.[0-9]+)?$");
final _currencyCode = RegExp(r"^[A-Z]{3}$");

/// Formats a plain decimal [amount] (e.g. "12.50") in the given ISO 4217
/// [currency] for [locale], or returns null when either can't be formatted
/// or formatting would round or lose digits of the amount.
String? formatCurrencyAmount(String amount, String currency, String? locale) {
  if (!_currencyAmount.hasMatch(amount) || !_currencyCode.hasMatch(currency)) {
    return null;
  }
  try {
    final format = NumberFormat.simpleCurrency(locale: locale, name: currency);
    final fractionDigits = amount.split(".").elementAtOrNull(1)?.length ?? 0;
    if (fractionDigits > (format.decimalDigits ?? 2)) return null;
    return format.format(num.parse(amount));
  } on Object {
    return null;
  }
}

/// Decodes an image attribute value, or returns null when it holds no usable
/// image. Issuers sometimes fill an empty image attribute with a placeholder
/// such as " "; decoding that throws during build and greys out the whole card.
Uint8List? decodeAttributeImage(AttributeValue? value) {
  final raw = value?.imagePath ?? value?.base64Image ?? "";
  final Uint8List bytes;
  try {
    // Cached, so a rebuilt row hands its photo the same bytes.
    bytes = decodeBase64Cached(raw.trim());
  } on FormatException {
    return null;
  }
  return bytes.isEmpty ? null : bytes;
}

import "dart:math";

import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../util/i18n.dart";

/// Parses the CSS colours issuers put in their metadata: `#rgb`, `#rgba`,
/// `#rrggbb`, `#rrggbbaa`, `rgb()`/`rgba()` and a few names. Returns null for
/// anything else, so callers fall back to the Yivi colours.
Color? parseCssColor(String? input) {
  if (input == null) return null;
  final s = input.trim().toLowerCase();
  if (s.isEmpty) return null;

  const named = {
    "white": Color(0xFFFFFFFF),
    "black": Color(0xFF000000),
    "transparent": Color(0x00000000),
  };
  if (named.containsKey(s)) return named[s];

  if (s.startsWith("#")) {
    var hex = s.substring(1);
    if (hex.length == 3 || hex.length == 4) {
      hex = hex.split("").map((c) => "$c$c").join();
    }
    if (hex.length == 6) hex = "${hex}ff";
    if (hex.length != 8) return null;
    final value = int.tryParse(hex, radix: 16);
    if (value == null) return null;
    // CSS puts alpha last, Flutter first.
    return Color(((value & 0xFF) << 24) | (value >> 8));
  }

  final fn = RegExp(r"^rgba?\(([^)]*)\)$").firstMatch(s);
  if (fn != null) {
    final parts = fn
        .group(1)!
        .split(RegExp(r"[\s,/]+"))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length < 3) return null;
    int channel(String p) {
      if (p.endsWith("%")) {
        return ((double.tryParse(p.substring(0, p.length - 1)) ?? 0) * 2.55)
            .round()
            .clamp(0, 255);
      }
      return (double.tryParse(p) ?? 0).round().clamp(0, 255);
    }

    var alpha = 255;
    if (parts.length >= 4) {
      final a = parts[3];
      alpha = a.endsWith("%")
          ? ((double.tryParse(a.substring(0, a.length - 1)) ?? 100) * 2.55)
                .round()
                .clamp(0, 255)
          : ((double.tryParse(a) ?? 1) * 255).round().clamp(0, 255);
    }
    return Color.fromARGB(
      alpha,
      channel(parts[0]),
      channel(parts[1]),
      channel(parts[2]),
    );
  }
  return null;
}

/// The colour at the top of an SVG card, the part of it that shows in the
/// stack: the fill of its first shape outside `<defs>`, or the first stop
/// of the gradient that fill names. Null when there is none to read (an
/// image, a pattern). Remembered per template.
Color? svgTopColor(String svg) => _topColors.putIfAbsent(svg, () {
  final body = svg.replaceAll(RegExp(r"<defs\b.*?</defs>", dotAll: true), "");
  final fill = RegExp(
    r"""<(?:rect|path)\b[^>]*?\bfill=["']([^"']+)["']""",
  ).firstMatch(body)?.group(1)?.trim();
  if (fill == null) return null;
  final ref = RegExp(r"^url\(#([^)]+)\)$").firstMatch(fill);
  if (ref == null) return parseCssColor(fill);
  final id = RegExp.escape(ref.group(1)!);
  final gradient = RegExp(
    """<(linear|radial)Gradient\\b[^>]*\\bid=["']$id["'][^>]*>(.*?)</\\1Gradient>""",
    dotAll: true,
  ).firstMatch(svg);
  final stop = gradient == null
      ? null
      : RegExp(
          r"""stop-color=["']([^"']+)["']""",
        ).firstMatch(gradient.group(2)!);
  return parseCssColor(stop?.group(1));
});

final _topColors = <String, Color?>{};

/// The shape of the template [svg] as width / height: from its `viewBox`,
/// or else its `width` and `height`. Null when it gives neither (or only
/// percentages). Remembered per template.
double? svgAspectRatio(String svg) => _aspectRatios.putIfAbsent(svg, () {
  final root = RegExp(r"<svg\b[^>]*>").firstMatch(svg)?.group(0);
  if (root == null) return null;
  String? attribute(String name) => RegExp(
    """\\s$name\\s*=\\s*["']([^"']*)["']""",
  ).firstMatch(root)?.group(1);
  double? ratio(double? width, double? height) =>
      width != null && height != null && width > 0 && height > 0
      ? width / height
      : null;
  final box = attribute(
    "viewBox",
  )?.trim().split(RegExp(r"[\s,]+")).map(double.tryParse).toList();
  if (box != null && box.length == 4) {
    final fromBox = ratio(box[2], box[3]);
    if (fromBox != null) return fromBox;
  }
  double? length(String? value) => value == null
      ? null
      : double.tryParse(value.trim().replaceFirst(RegExp(r"px$"), ""));
  return ratio(length(attribute("width")), length(attribute("height")));
});

final _aspectRatios = <String, double?>{};

/// A bank card (ID-1) as the app draws it.
const double bankCardWidth = 358;
const double bankCardHeight = 226;
const double bankCardRatio = bankCardWidth / bankCardHeight;

/// The shape (width / height) of the card drawn from the issuer template
/// [svg]: its own, between a bank card on its side and three times as wide
/// as tall. A template about as wide as a bank card (within a twentieth
/// cut off each side) or of an unknown shape is a bank card.
double svgCardRatio(String svg) {
  final ratio = svgAspectRatio(svg);
  if (ratio == null || (ratio >= 1.45 && ratio <= 1.75)) return bankCardRatio;
  return ratio.clamp(1 / bankCardRatio, 3.0);
}

/// The colours of the Yivi card ([yiviCardColors]): its gradient from [top]
/// to [bottom], and its [text] and [accent].
typedef YiviCardColors = ({Color top, Color bottom, Color text, Color accent});

/// The colours of the Yivi card, the card a credential gets when it has no
/// design of its own: a deep gradient in the hue of the issuer's logo (grey
/// when the logo has none), white text and a pale accent for the name, labels and
/// issuer. The same in light and dark mode, like the built-in cards.
///
/// [background] is the issuer's own card colour (SD-JWT VC `simple`
/// rendering), which takes the place of the logo's hue; a light one gets
/// dark text.
YiviCardColors yiviCardColors(Color? tint, {Color? background}) {
  if (background != null) {
    final hsl = HSLColor.fromColor(background);
    final light = background.computeLuminance() > 0.45;
    Color darker(double by) =>
        hsl.withLightness((hsl.lightness - by).clamp(0.0, 1.0)).toColor();
    final text = light ? const Color(0xFF1C1C1E) : Colors.white;
    return (
      top: background,
      bottom: darker(0.06),
      text: text,
      accent: text.withValues(alpha: 0.72),
    );
  }
  final hsl = tint == null ? null : HSLColor.fromColor(tint);
  final hue = hsl?.hue ?? 220;
  final saturation = hsl == null ? 0.08 : hsl.saturation.clamp(0.35, 0.62);
  Color shade(double s, double l) =>
      HSLColor.fromAHSL(1, hue, s.clamp(0.0, 1.0), l).toColor();
  return (
    top: shade(saturation, 0.37),
    bottom: shade(saturation, 0.28),
    text: Colors.white,
    accent: shade(min(saturation, 0.5) * 0.6, 0.84),
  );
}

/// Picks the issuer template that suits the card best: landscape first (the
/// card is landscape), then a colour scheme matching the app, then the
/// contrast the platform asks for. Returns null when there is none.
SvgCardTemplate? pickSvgTemplate(
  List<SvgCardTemplate> templates, {
  required Brightness brightness,
  required bool highContrast,
}) {
  if (templates.isEmpty) return null;
  final scheme = brightness == Brightness.dark
      ? CardColorScheme.dark
      : CardColorScheme.light;
  int score(SvgCardTemplate t) {
    var s = 0;
    if (t.orientation == CardOrientation.landscape) s += 8;
    if (t.orientation == CardOrientation.portrait) s -= 8;
    if (t.colorScheme == scheme) s += 4;
    if (t.colorScheme != null && t.colorScheme != scheme) s -= 2;
    if ((t.contrast == CardContrast.high) == highContrast) s += 1;
    return s;
  }

  final sorted = [...templates]..sort((a, b) => score(b) - score(a));
  return sorted.first;
}

final _placeholder = RegExp(r"\{\{\s*([A-Za-z0-9_.\-]+)\s*\}\}");

const _hiddenStart = "\uE000", _hiddenEnd = "\uE001";
final _hiddenMark = RegExp("$_hiddenStart(\\d+)$_hiddenEnd");

/// What a template is filled with for a value that must not show: a mark
/// that [obscureHiddenValues] turns into a smear about as long as [value].
/// The value itself never goes into the picture.
String hiddenValueMark(String value) =>
    "$_hiddenStart${value.length.clamp(4, 14)}$_hiddenEnd";

/// Draws each value of a filled template that was [hiddenValueMark]ed as a
/// blurred-looking smear in its place: in text, a word of that length drawn
/// only as a thick, faint, round stroke of the text's own colour, so it
/// reads as a soft band; a photo becomes a faint block of its size.
String obscureHiddenValues(String svg) {
  // A photo: its <image> becomes a faint rounded block.
  var out = svg.replaceAllMapped(
    RegExp(
      r"<image\b[^>]*?"
      "$_hiddenStart"
      r"\d+"
      "$_hiddenEnd"
      r"[^>]*>(\s*</image>)?",
    ),
    (m) {
      final tag = _imageAsRect(m[0]!);
      return '$tag rx="6" fill="#8A8F98" fill-opacity="0.35"/>';
    },
  );
  // Text: per <text>, in its own colour and size.
  out = out.replaceAllMapped(
    RegExp(r"<text\b([^>]*)>(.*?)</text>", dotAll: true),
    (m) {
      final attributes = m[1]!, content = m[2]!;
      if (!_hiddenMark.hasMatch(content)) return m[0]!;
      final fill = _attribute(attributes, "fill") ?? "#808080";
      final size = _number(attributes, "font-size") ?? 14;
      final smeared = content.replaceAllMapped(
        _hiddenMark,
        (h) =>
            // Only the stroke, so thick that the letters run together into
            // one soft band: no letter shapes left.
            '<tspan fill-opacity="0" stroke="$fill" stroke-opacity="0.32" '
            'stroke-width="${size * 0.8}" stroke-linejoin="round" '
            'stroke-linecap="round">${"o" * int.parse(h[1]!)}</tspan>',
      );
      return "<text$attributes>$smeared</text>";
    },
  );
  // Anywhere else (an attribute): nothing.
  return out.replaceAll(_hiddenMark, "");
}

const _slotStart = "", _slotEnd = "";
final _slotMark = RegExp("$_slotStart([A-Za-z0-9_.\\-]+)$_slotEnd");

/// How an empty value slot looks, on a template ([drawValueSlots]) and on
/// the Yivi card: a faint fill and a dashed edge, both in the text's colour.
const double valueSlotFillOpacity = 0.08;
const double valueSlotEdgeOpacity = 0.6;
const double valueSlotEdgeWidth = 1.1;
const double valueSlotDash = 3.2;
const double valueSlotDashGap = 2.6;

/// The corners of a slot [height] high.
double valueSlotRadius(double height) => min(height / 2, 5.0);

String _slotLook(String color) =>
    'fill="$color" fill-opacity="$valueSlotFillOpacity" '
    'stroke="$color" stroke-opacity="$valueSlotEdgeOpacity" '
    'stroke-width="$valueSlotEdgeWidth" '
    'stroke-dasharray="$valueSlotDash $valueSlotDashGap"';

/// What a template is filled with for a value that is not there yet, as on
/// the example card of a type the user is about to add: a mark that
/// [drawValueSlots] turns into an empty dashed slot. [id] names the slot:
/// its label (`{{label.<id>}}`) sets the slot's length.
String valueSlotMark(String id) => "$_slotStart$id$_slotEnd";

/// The label of each slot in [template], for [drawValueSlots]: per
/// `<text>` that holds only `{{label.<id>}}`, how many characters its text
/// in [values] has and its font size.
Map<String, ({int chars, double size})> valueSlotLabels(
  String template,
  Map<String, String> values,
) => {
  for (final m in RegExp(
    r"<text\b([^>]*)>\s*\{\{\s*label\.([A-Za-z0-9_.\-]+)\s*\}\}\s*</text>",
  ).allMatches(template))
    m[2]!: (
      chars: (values["label.${m[2]}"] ?? m[2]!).characters.length,
      size: _number(m[1]!, "font-size") ?? 12,
    ),
};

/// Draws each [valueSlotMark] of a filled template as an empty slot with a
/// dashed edge, so the card reads as a form still to be filled in:
/// - a text that holds only marks becomes one rounded box per mark, in the
///   text's own colour (a dashed edge and a faint fill), where the text
///   would start, about as long as its label in [labels]; without a label
///   a few characters long, and a line of those stays short (the main value
///   under the card's name);
/// - a picture slot becomes a dashed block of its size;
/// - a mark in a text with other words, or anywhere else, is dropped.
String drawValueSlots(
  String svg, {
  Map<String, ({int chars, double size})> labels = const {},
}) {
  // A picture: its <image> becomes a dashed block.
  var out = svg.replaceAllMapped(
    RegExp(
      r"<image\b[^>]*?"
      "$_slotStart"
      r"[A-Za-z0-9_.\-]+"
      "$_slotEnd"
      r"[^>]*>(\s*</image>)?",
    ),
    (m) {
      final tag = _imageAsRect(m[0]!);
      return '$tag rx="6" ${_slotLook("#FFFFFF")}/>';
    },
  );
  out = out.replaceAllMapped(
    RegExp(r"<text\b([^>]*)>(.*?)</text>", dotAll: true),
    (m) {
      final attributes = m[1]!, content = m[2]!;
      final ids = [for (final s in _slotMark.allMatches(content)) s[1]!];
      if (ids.isEmpty) return m[0]!;
      final rest = content
          .replaceAll(_slotMark, "")
          .replaceAll(RegExp(r"</?tspan\b[^>]*>"), "")
          .trim();
      if (rest.isNotEmpty) {
        return "<text$attributes>${content.replaceAll(_slotMark, "")}</text>";
      }
      final fill = _attribute(attributes, "fill") ?? "#808080";
      final size = _number(attributes, "font-size") ?? 14;
      final x = _number(attributes, "x") ?? 0;
      final y = _number(attributes, "y") ?? 0;
      final anchor = _attribute(attributes, "text-anchor") ?? "start";
      final labelled = ids.any(labels.containsKey);
      var widths = [
        for (final id in ids)
          switch (labels[id]) {
            // About as long as its label, a little shorter for some.
            final l? => l.chars * l.size * 0.55 * (0.7 + 0.1 * (_hash(id) % 4)),
            // Five to eleven characters.
            null => (5 + _hash(id) % 7) * size * 0.5,
          },
      ];
      final gap = size * 0.35;
      final sum = widths.fold(0.0, (a, b) => a + b);
      // A line without labels (the main value under the name) stays short,
      // clear of the ornament at the right.
      final cap = size * 6;
      if (!labelled && sum > cap) {
        widths = [for (final w in widths) w * cap / sum];
      }
      final total =
          widths.fold(0.0, (a, b) => a + b) + gap * (widths.length - 1);
      var left = switch (anchor) {
        "end" => x - total,
        "middle" => x - total / 2,
        _ => x,
      };
      final height = size * 0.78;
      final radius = valueSlotRadius(height);
      final top = y - size * 0.8;
      final boxes = StringBuffer();
      for (final w in widths) {
        boxes.write(
          '<rect x="${_n(left)}" y="${_n(top)}" width="${_n(w)}" '
          'height="${_n(height)}" rx="${_n(radius)}" ${_slotLook(fill)}/>',
        );
        left += w + gap;
      }
      return boxes.toString();
    },
  );
  // Anywhere else (an attribute): nothing.
  return out.replaceAll(_slotMark, "");
}

/// An `<image ...>` as the open start of a `<rect` in its place, for the
/// caller to fill in and close.
String _imageAsRect(String image) => image
    .replaceFirst(RegExp(r"</image>$"), "")
    .replaceAll(RegExp(r'\s(xlink:)?href="[^"]*"'), "")
    .replaceFirst(RegExp(r"^<image"), "<rect")
    .replaceFirst(RegExp(r"\s*/?>$"), "");

String? _attribute(String attributes, String name) =>
    RegExp('\\b$name="([^"]*)"').firstMatch(attributes)?[1];

double? _number(String attributes, String name) => double.tryParse(
  RegExp('(?<![-\\w])$name="([\\d.]+)').firstMatch(attributes)?[1] ?? "",
);

/// A stable number for a slot's id, to vary lengths between slots.
int _hash(String id) => id.codeUnits.fold(0, (a, b) => a + b);

String _n(double v) => v.toStringAsFixed(2);

/// Replaces each `{{svg_id}}` placeholder with its XML-escaped value. Claims
/// that are missing (or were not disclosed) become empty.
String fillSvgTemplate(String svg, Map<String, String> values) =>
    svg.replaceAllMapped(_placeholder, (m) => _escapeXml(values[m[1]] ?? ""));

String _escapeXml(String s) => s
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&apos;");

/// A `data:image/...;base64,` URI for a base64 image attribute, so an issuer
/// template can show it through `<image href="{{svg_id}}">` (the only kind of
/// link irmago's sanitiser lets through). Null for every other value.
String? imageDataUri(AttributeValue? value) {
  if (value == null) return null;
  final data =
      value.base64Image ??
      (value.type == AttributeType.base64Image ? value.string : null);
  if (data == null || data.isEmpty) return null;
  final mime = data.startsWith("/9j/")
      ? "image/jpeg"
      : data.startsWith("iVBOR")
      ? "image/png"
      : data.startsWith("R0lGOD")
      ? "image/gif"
      : data.startsWith("UklGR")
      ? "image/webp"
      : null;
  if (mime == null) return null;
  return "data:$mime;base64,$data";
}

/// [attributeText] with "Yes" and "No" in the app's language.
String? localizedAttributeText(BuildContext context, AttributeValue? value) =>
    attributeText(
      value,
      yes: context.tr("credential.boolean_yes"),
      no: context.tr("credential.boolean_no"),
    );

/// The plain-text form of an attribute value, or null when it has none that
/// fits on a card (images, missing values).
String? attributeText(AttributeValue? value, {String? yes, String? no}) {
  if (value == null) return null;
  return switch (value.type) {
    AttributeType.string =>
      (value.string?.trim().isEmpty ?? true) ? null : value.string!.trim(),
    AttributeType.integer => value.intValue?.toString(),
    AttributeType.boolean =>
      value.boolValue == null ? null : (value.boolValue! ? yes : no),
    AttributeType.image || AttributeType.base64Image => null,
  };
}

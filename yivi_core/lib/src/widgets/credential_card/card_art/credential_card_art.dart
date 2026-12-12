import "dart:math";

import "package:flutter_svg/flutter_svg.dart";
import "package:material_ui/material_ui.dart";

import "../../../../package_name.dart";
import "../../../models/credential.dart";
import "../../../theme/yivi_edges.dart";
import "../../surfaces/base64_image.dart";
import "builtin_card_templates.dart";
import "card_art_support.dart";

/// The picture of a credential as a card, at any width (the height follows
/// the ID-1 card ratio). It is decorative: screen readers get the same
/// information from the text next to it.
///
/// Where the art comes from, in order:
/// 1. the issuer's SVG template (SD-JWT VC `svg_templates`), filled with the
///    claim values;
/// 2. a template Yivi ships for its own credentials (the PbDF scheme, see
///    [builtinCardTemplate]), filled with the attribute values;
/// 3. the Yivi card, in the issuer's colours (SD-JWT VC `simple` rendering);
/// 4. the Yivi card, tinted with the colour of the logo (IRMA credentials and
///    anything without colours).
class CredentialCardArt extends StatelessWidget {
  static const double designWidth = 358;
  static const double designHeight = 226;
  static const double aspectRatio = designWidth / designHeight;

  /// The corner radius at the design width.
  static const double cornerRadius = 13;

  final Credential credential;

  /// Text shown under the name on the Yivi card, usually the instance hint.
  final String? hintText;
  final double width;

  /// Shows the card washed out, e.g. in a notification about expired data.
  final bool greyedOut;

  /// The values not to show ([Attribute.pathKey]s): drawn as a
  /// blurred-looking smear in their place, e.g. what was not shared in an
  /// activity entry.
  final Set<String> obscured;

  /// The card of a type the user is about to add: every value is an empty
  /// slot with a dashed edge ([drawValueSlots]), under its label. It wins
  /// over [obscured].
  final bool placeholders;

  const CredentialCardArt({
    super.key,
    required this.credential,
    required this.width,
    this.hintText,
    this.greyedOut = false,
    this.obscured = const {},
    this.placeholders = false,
  });

  /// The corner shape of a card of [width]: plain round corners of
  /// [cornerRadius] at the design width, like a real ID-1 card (a 3.18 mm corner on 85.6 mm).
  static ShapeBorder _shapeFor(double width) =>
      RoundedRectangleBorder(borderRadius: radiusFor(width));

  /// The height of a card [width] wide.
  static double heightFor(double width) => width / aspectRatio;

  /// The corner radius of a card of [width], for shapes that follow it.
  static BorderRadius radiusFor(double width) =>
      BorderRadius.circular(cornerRadius * width / designWidth);

  @override
  Widget build(BuildContext context) {
    final height = heightFor(width);
    final shape = _shapeFor(width);
    final (template, builtin) = _template(context);

    Widget art = ClipPath(
      clipper: ShapeBorderClipper(shape: shape),
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FittedBox(
              fit: BoxFit.fill,
              child: MediaQuery.withNoTextScaling(
                child: SizedBox(
                  width: designWidth,
                  height: designHeight,
                  child: _art(context, template, builtin),
                ),
              ),
            ),
            IgnorePointer(
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: RoundedRectangleBorder(
                    borderRadius: radiusFor(width),
                    // With Increase Contrast the outline of any block.
                    side: MediaQuery.highContrastOf(context)
                        ? YiviEdges.block(context)
                        : BorderSide(color: _hairline(context, template)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (greyedOut) {
      art = Opacity(
        opacity: 0.6,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            0.2126, 0.7152, 0.0722, 0, 0, //
            0.2126, 0.7152, 0.0722, 0, 0, //
            0.2126, 0.7152, 0.0722, 0, 0, //
            0, 0, 0, 1, 0,
          ]),
          child: art,
        ),
      );
    }

    // No shadow: like a printed card, only its hairline sets it off.
    return ExcludeSemantics(child: art);
  }

  /// The fine line just inside the card's edge, the same in light and dark
  /// mode: a light line, so the card stands off the page and off the card it
  /// overlaps in the stack; on a light card a dark one, where a light line
  /// would vanish.
  Color _hairline(BuildContext context, SvgCardTemplate? template) {
    final top = _topColour(context, template);
    return top != null && top.computeLuminance() > 0.5
        ? const Color(0x33000000)
        : const Color(0x3DFFFFFF);
  }

  /// The colour at the top of the card (see [svgTopColour]), or null when
  /// that is not known.
  Color? _topColour(BuildContext context, SvgCardTemplate? template) {
    if (template != null) return svgTopColour(template.svg);
    final display = credential.display;
    return parseCssColor(display?.backgroundColor) ??
        yiviCardColors(parseCssColor(display?.logoTint)).top;
  }

  /// The SVG template the card is drawn from, and whether it is one of
  /// Yivi's own; null when it is the Yivi card.
  (SvgCardTemplate?, bool) _template(BuildContext context) {
    final issuerTemplate = pickSvgTemplate(
      credential.display?.svgTemplates ?? const [],
      brightness: Theme.of(context).brightness,
      highContrast: MediaQuery.highContrastOf(context),
    );
    if (issuerTemplate != null) return (issuerTemplate, false);
    final builtin = builtinCardTemplateFor(credential);
    return (builtin, builtin != null);
  }

  Widget _art(BuildContext context, SvgCardTemplate? template, bool builtin) {
    final yiviCard = _YiviCard(
      credential: credential,
      hintText: hintText,
      placeholder: placeholders,
    );
    if (template == null) return yiviCard;

    String text(Attribute a) {
      if (placeholders) {
        return valueSlotMark(a.svgId ?? "${a.claimPath.lastOrNull ?? ""}");
      }
      final shown =
          imageDataUri(a.value) ??
          localizedAttributeText(context, a.value) ??
          "";
      if (shown.isEmpty) return shown;
      return obscured.contains(Attribute.pathKey(a.claimPath))
          ? hiddenValueMark(shown)
          : shown;
    }

    final values = !builtin
        // An issuer template names its slots with `svg_id`.
        ? {
            for (final a in credential.attributes)
              if (a.svgId != null) a.svgId!: text(a),
          }
        // Ours use the attribute ids of the scheme, plus their names.
        : builtinTemplateValues(credential, text);
    final filled = fillSvgTemplate(template.svg, values);
    return SvgPicture.string(
      placeholders
          ? drawValueSlots(
              filled,
              labels: valueSlotLabels(template.svg, values),
            )
          : obscured.isEmpty
          ? filled
          : obscureHiddenValues(filled),
      width: designWidth,
      height: designHeight,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => yiviCard,
    );
  }
}

/// The card Yivi draws for a credential without a design of its own, in
/// the frame of the built-in cards: the issuer's logo on a white tile, the
/// credential's name and main value next to it, on a deep gradient in the
/// logo's hue with the Yivi facets down the right side (see [yiviCardColors]).
class _YiviCard extends StatelessWidget {
  final Credential credential;
  final String? hintText;

  /// An empty dashed slot where the main value goes, under the name.
  final bool placeholder;

  const _YiviCard({
    required this.credential,
    this.hintText,
    this.placeholder = false,
  });

  @override
  Widget build(BuildContext context) {
    final display = credential.display;
    final colours = yiviCardColors(
      parseCssColor(display?.logoTint),
      background: parseCssColor(display?.backgroundColor),
    );
    final text = parseCssColor(display?.textColor) ?? colours.text;
    final accent = display?.textColor == null
        ? colours.accent
        : text.withValues(alpha: 0.72);
    final image = display?.backgroundImage;
    final hint = hintText ?? "";

    TextStyle style(
      double size,
      FontWeight weight,
      Color color, {
      double spacing = 0,
    }) => TextStyle(
      fontFamily: "Open Sans",
      fontSize: size,
      height: 1.2,
      fontWeight: weight,
      letterSpacing: spacing,
      color: color,
    );
    Widget line(String value, TextStyle style) =>
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);

    return Stack(
      fit: StackFit.expand,
      children: [
        if (image != null)
          Image(
            // Decoded once, so a rebuilt card finds it in the cache.
            image: MemoryImage(decodeBase64Cached(image.base64)),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          )
        else
          CustomPaint(painter: _FacetsPainter(colours)),
        Positioned(
          left: 18.5,
          top: 16.5,
          child: _Logo(credential: credential, colour: colours.top),
        ),
        Positioned(
          left: 62,
          top: 17,
          right: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              line(
                credential.name,
                style(10.5, FontWeight.w700, accent, spacing: 0.4),
              ),
              if (placeholder)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: CustomPaint(
                    size: const Size(6 * 16 * 0.5, 16 * 0.78),
                    painter: _SlotPainter(text),
                  ),
                )
              else if (hint.isNotEmpty)
                line(hint, style(16, FontWeight.w700, text)),
            ],
          ),
        ),
      ],
    );
  }
}

/// An empty value slot on the Yivi card, as [drawValueSlots] draws one in a
/// template: a rounded box with a faint fill and a dashed edge.
class _SlotPainter extends CustomPainter {
  _SlotPainter(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(min(size.height / 2, 5)),
    );
    canvas.drawRRect(box, Paint()..color = colour.withValues(alpha: 0.08));
    final edge = Paint()
      ..color = colour.withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (final metric in (Path()..addRRect(box)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 3.2 + 2.6) {
        canvas.drawPath(metric.extractPath(d, d + 3.2), edge);
      }
    }
  }

  @override
  bool shouldRepaint(_SlotPainter old) => old.colour != colour;
}

/// The ground of the Yivi card: a vertical gradient, and the faceted shards
/// of the Yivi buttons (`assets/ui/btn-bg.svg`) down the right side.
class _FacetsPainter extends CustomPainter {
  _FacetsPainter(this.colours);

  final YiviCardColours colours;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colours.top, colours.bottom],
        ).createShader(rect),
    );
    // btn-bg.svg's shards (343 × 124), scaled onto the card's right side.
    final sx = size.width / CredentialCardArt.designWidth;
    final sy = size.height / CredentialCardArt.designHeight;
    double x(double v) =>
        (CredentialCardArt.designWidth - (343 - v) * 0.62) * sx;
    double y(double v) => v * CredentialCardArt.designHeight / 124 * sy;
    Path shard(List<(double, double)> points) =>
        Path()..addPolygon([for (final (a, b) in points) Offset(a, b)], true);
    final f = colours.facets;
    final shards = [
      (
        shard([
          (x(253.6), y(124)),
          (x(240.7), y(124)),
          (x(195), 0),
          (x(299.3), 0),
        ]),
        f[0],
      ),
      (shard([(x(299.3), y(124)), (x(253.6), y(124)), (x(299.3), 0)]), f[1]),
      (
        shard([
          (x(305.3), y(124)),
          (x(299.3), y(124)),
          (x(299.3), 0),
          (size.width, 0),
          (size.width, y(21.7)),
        ]),
        f[2],
      ),
      (
        shard([
          (x(305.3), y(124)),
          (size.width, y(124)),
          (size.width, y(21.7)),
        ]),
        f[1],
      ),
    ];
    for (final (path, colour) in shards) {
      canvas.drawPath(path, Paint()..color = colour);
    }
  }

  @override
  bool shouldRepaint(_FacetsPainter old) => old.colours != colours;
}

/// The issuer's logo, fitted whole into a white tile; the issuer's initial
/// when there is no logo.
class _Logo extends StatelessWidget {
  final Credential credential;

  /// The card's colour, for the initial.
  final Color colour;

  const _Logo({required this.credential, required this.colour});

  @override
  Widget build(BuildContext context) {
    final logo = credential.image;
    final source = credential.issuer.name.isNotEmpty
        ? credential.issuer.name
        : credential.name;
    return Container(
      width: 31,
      height: 31,
      padding: const EdgeInsets.all(3),
      alignment: Alignment.center,
      decoration: const ShapeDecoration(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
      ),
      child: logo != null
          // Decoded at the size it is laid out at (the card scales down
          // from there, so a thumbnail needs no more).
          ? Base64Image(base64: logo.base64, mimeType: logo.mimeType, size: 25)
          : Text(
              source.isEmpty ? "?" : source.characters.first.toUpperCase(),
              style: TextStyle(
                package: packageName,
                fontFamily: "Alexandria",
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: colour,
              ),
            ),
    );
  }
}

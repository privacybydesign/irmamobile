import "dart:math";

import "package:flutter/foundation.dart";

import "package:flutter_svg/flutter_svg.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../theme/yivi_edges.dart";
import "../../../theme/yivi_palette.dart";
import "../../../util/i18n.dart";
import "../../surfaces/base64_image.dart";
import "../instance_hint.dart";
import "builtin_card_templates.dart";
import "card_art_support.dart";
import "logo_pictogram.dart";

/// How a card is shown whose template is taller than a bank card. A
/// template that is less tall is always shown whole, at its own height.
enum TallCard {
  /// In the shape of a bank card: the top of the template. For cards that
  /// overlap (a fan, a pile, the stack behind its front card).
  top,

  /// As [top], and fading into the page toward its bottom: there is more of
  /// it. For a card alone in a place of a fixed height (a row, a grid cell);
  /// what a card does unless told otherwise.
  fade,

  /// All of it: the card is as tall as its template.
  whole,
}

/// The picture of a credential as a card, at any width. Its height follows
/// the ID-1 card ratio, or the shape of the issuer's template ([TallCard],
/// [heightOf]). It is decorative: screen readers get the same information
/// from the text next to it.
///
/// Where the art comes from, in order:
/// 1. the issuer's SVG template (SD-JWT VC `svg_templates`), filled with the
///    claim values;
/// 2. a template Yivi ships for its own credentials (the PbDF scheme, see
///    [builtinCardTemplate]), filled with the attribute values;
/// 3. the Yivi card ([_YiviCard]), in the issuer's colours (SD-JWT VC
///    `simple` rendering);
/// 4. the Yivi card, tinted with the colour of the logo (IRMA credentials and
///    anything without colours).
class CredentialCardArt extends StatelessWidget {
  static const double designWidth = bankCardWidth;
  static const double designHeight = bankCardHeight;
  static const double aspectRatio = bankCardRatio;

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

  /// What is wrong with the card, in a word ("Expired", "Revoked"), as a
  /// tag in its top right corner; see [cardProblemOf].
  final String? problem;

  /// How it is shown when its template is taller than a bank card.
  final TallCard tall;

  const CredentialCardArt({
    super.key,
    required this.credential,
    required this.width,
    this.hintText,
    this.problem,
    this.tall = TallCard.fade,
    this.greyedOut = false,
    this.obscured = const {},
    this.placeholders = false,
  });

  /// The corner shape of a card of [width]: plain round corners of
  /// [cornerRadius] at the design width, like a real ID-1 card (a 3.18 mm corner on 85.6 mm).
  static ShapeBorder _shapeFor(double width) =>
      RoundedRectangleBorder(borderRadius: radiusFor(width));

  /// The height of a bank card [width] wide: every card that has no issuer
  /// template of another shape.
  static double heightFor(double width) => width / aspectRatio;

  /// The shape (width / height) [credential]'s card is drawn in: a bank
  /// card's, or that of its issuer template ([svgCardRatio]); a taller one
  /// only when it is shown [TallCard.whole].
  static double ratioOf(
    BuildContext context,
    Credential credential, {
    TallCard tall = TallCard.fade,
  }) => _ratio(_templateOf(context, credential), tall);

  /// The height of [credential]'s card at [width] ([ratioOf]).
  static double heightOf(
    BuildContext context,
    Credential credential,
    double width, {
    TallCard tall = TallCard.fade,
  }) => width / ratioOf(context, credential, tall: tall);

  /// The size of [credential]'s whole card as large as fits in [room], for
  /// a card that stands alone: as wide as the room unless it would be
  /// taller than it.
  static Size wholeSizeIn(
    BuildContext context,
    Credential credential,
    Size room,
  ) {
    final ratio = ratioOf(context, credential, tall: TallCard.whole);
    final width = min(room.width, room.height * ratio);
    return Size(width, width / ratio);
  }

  static double _ratio((SvgCardTemplate?, bool) template, TallCard tall) {
    final (issuer, builtin) = template;
    final own = issuer == null || builtin
        ? aspectRatio
        : svgCardRatio(issuer.svg);
    return tall == TallCard.whole ? own : max(own, aspectRatio);
  }

  /// At its bottom a taller card fades into the page ([TallCard.fade]):
  /// softly, from halfway down.
  static const _fade = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFF000000),
      Color(0xFF000000),
      Color(0xF0000000),
      Color(0xC7000000),
      Color(0x80000000),
      Color(0x38000000),
      Color(0x0F000000),
      Color(0x00000000),
    ],
    stops: [0, 0.48, 0.56, 0.65, 0.75, 0.85, 0.93, 1],
  );

  /// The corner radius of a card of [width], for shapes that follow it.
  static BorderRadius radiusFor(double width) =>
      BorderRadius.circular(cornerRadius * width / designWidth);

  @override
  Widget build(BuildContext context) {
    final (template, builtin) = _templateOf(context, credential);
    final ratio = _ratio((template, builtin), tall);
    final height = width / ratio;
    final designHeight = ratio == aspectRatio
        ? CredentialCardArt.designHeight
        : designWidth / ratio;
    final shape = _shapeFor(width);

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
                  child: problem == null
                      ? _art(context, template, builtin, designHeight)
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            _art(context, template, builtin, designHeight),
                            Positioned(
                              top: 14,
                              right: 14,
                              child: _ProblemTag(problem!),
                            ),
                          ],
                        ),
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

    // More of it than shows: it fades into the page.
    if (tall == TallCard.fade &&
        _ratio((template, builtin), TallCard.whole) < ratio) {
      art = ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: _fade.createShader,
        child: art,
      );
    }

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

    // In a place made for a bank card, a card of another shape keeps its
    // own, in the middle of it, instead of being stretched to fit.
    if (ratio != aspectRatio) {
      art = Center(widthFactor: 1, heightFactor: 1, child: art);
    }

    // No shadow: like a printed card, only its hairline sets it off.
    return ExcludeSemantics(child: art);
  }

  /// The fine line just inside the card's edge, the same in light and dark
  /// mode: a light line, so the card stands off the page and off the card it
  /// overlaps in the stack; on a light card a dark one, where a light line
  /// would vanish.
  Color _hairline(BuildContext context, SvgCardTemplate? template) {
    final top = _topColor(context, template);
    return top != null && top.computeLuminance() > 0.5
        ? const Color(0x33000000)
        : const Color(0x3DFFFFFF);
  }

  /// The colour at the top of the card (see [svgTopColor]), or null when
  /// that is not known.
  Color? _topColor(BuildContext context, SvgCardTemplate? template) {
    if (template != null) return svgTopColor(template.svg);
    final display = credential.display;
    return parseCssColor(display?.backgroundColor) ??
        yiviCardColors(parseCssColor(display?.logoTint)).top;
  }

  /// The SVG template the card is drawn from, and whether it is one of
  /// Yivi's own; null when it is the Yivi card.
  static (SvgCardTemplate?, bool) _templateOf(
    BuildContext context,
    Credential credential,
  ) {
    final issuerTemplate = pickSvgTemplate(
      credential.display?.svgTemplates ?? const [],
      brightness: Theme.of(context).brightness,
      highContrast: MediaQuery.highContrastOf(context),
    );
    if (issuerTemplate != null) return (issuerTemplate, false);
    final builtin = builtinCardTemplateFor(credential);
    return (builtin, builtin != null);
  }

  Widget _art(
    BuildContext context,
    SvgCardTemplate? template,
    bool builtin,
    double designHeight,
  ) {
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
      // A template of another shape shows from its top; one about the shape
      // of a bank card loses a little on each side.
      alignment: svgCardRatio(template.svg) == aspectRatio
          ? Alignment.center
          : Alignment.topCenter,
      // The Yivi card is a bank card: in another shape, its top.
      errorBuilder: (_, _, _) => FittedBox(
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: designWidth,
          height: CredentialCardArt.designHeight,
          child: yiviCard,
        ),
      ),
    );
  }
}

/// A credential's card on its way between two places where it has another
/// shape (whole on one page, the top of it in a pile on the next): as wide
/// as [size] and cut off at its height, so it is never squeezed.
class CardArtFrame extends StatelessWidget {
  final Credential credential;
  final Size size;

  /// See [CredentialCardArt.hintText].
  final String? hintText;

  const CardArtFrame({
    super.key,
    required this.credential,
    required this.size,
    this.hintText,
  });

  @override
  Widget build(BuildContext context) {
    final art = CredentialCardArt(
      credential: credential,
      width: size.width,
      hintText: hintText,
      tall: TallCard.whole,
    );
    // A bank card has the one shape everywhere.
    if (CredentialCardArt.ratioOf(context, credential, tall: TallCard.whole) ==
        CredentialCardArt.aspectRatio) {
      return art;
    }
    return ClipRRect(
      borderRadius: CredentialCardArt.radiusFor(size.width),
      child: SizedBox.fromSize(
        size: size,
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minWidth: size.width,
          maxWidth: size.width,
          minHeight: 0,
          maxHeight: double.infinity,
          child: art,
        ),
      ),
    );
  }
}

/// The card Yivi draws for a credential without a design of its own, in
/// the frame of the built-in cards and in the issuer's colours (SD-JWT VC
/// `simple` rendering: `background_color`, `text_color`, `background_image`,
/// `logo`), or in the logo's hue when the issuer gives none:
///
/// - top left the logo as a one-ink pictogram in the glass tile of the
///   built-in cards, with the credential's name and main value next to it,
///   so the card is recognisable in the stack;
/// - lower right the logo in full, on the stage of the phone card;
/// - lower left who issued it.
class _YiviCard extends StatefulWidget {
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
  State<_YiviCard> createState() => _YiviCardState();
}

class _YiviCardState extends State<_YiviCard> {
  /// The credential's own logo; the issuer's only when it has none.
  LogoImage? get _logo =>
      widget.credential.image ?? widget.credential.issuer.image;

  /// What is known about the logo; null while it is worked out, and for a
  /// logo that cannot be read.
  LogoPictogram? get _pictogram {
    final logo = _logo;
    return logo == null ? null : cachedLogoPictogram(logo.base64);
  }

  @override
  void initState() {
    super.initState();
    _analyse();
  }

  @override
  void didUpdateWidget(_YiviCard old) {
    super.didUpdateWidget(old);
    final before = old.credential.image ?? old.credential.issuer.image;
    if (before?.base64 != _logo?.base64) _analyse();
  }

  Future<void> _analyse() async {
    final logo = _logo;
    if (logo == null || cachedLogoPictogram(logo.base64) != null) return;
    await logoPictogram(logo.base64, mimeType: logo.mimeType);
    if (mounted && _logo?.base64 == logo.base64) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final credential = widget.credential;
    final display = credential.display;
    final background = parseCssColor(display?.backgroundColor);
    final colors = yiviCardColors(
      parseCssColor(display?.logoTint),
      background: background,
    );
    final text = parseCssColor(display?.textColor) ?? colors.text;
    final accent = display?.textColor == null
        ? colors.accent
        : text.withValues(alpha: 0.74);
    final image = display?.backgroundImage;
    final hint = widget.hintText ?? "";
    final issuer = credential.issuer.name;
    final initial = (issuer.isNotEmpty ? issuer : credential.name)
        .characters
        .firstOrNull
        ?.toUpperCase();

    TextStyle style(
      double size,
      FontWeight weight,
      Color color, {
      double spacing = 0,
      double height = 1.2,
    }) => TextStyle(
      fontFamily: YiviPalette.bodyFont,
      fontSize: size,
      height: height,
      fontWeight: weight,
      letterSpacing: spacing,
      color: color,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(painter: _GradientPainter([colors.top, colors.bottom])),
        if (image != null) ...[
          Image(
            // Decoded once, so a rebuilt card finds it in the cache.
            image: MemoryImage(decodeBase64Cached(image.base64)),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          // Keeps the text readable on any picture.
          const CustomPaint(
            painter: _GradientPainter(
              [Color(0x61000000), Color(0x00000000), Color(0x6B000000)],
              stops: [0, 0.46, 1],
            ),
          ),
        ],
        Positioned(
          left: 18.5,
          top: 16.5,
          child: _HeaderTile(
            pictogram: _pictogram,
            // Nothing while the logo is worked out, so no letter flashes by.
            initial: _logo == null || _pictogram != null ? initial : null,
            color: text,
          ),
        ),
        Positioned(
          left: 62,
          top: 17,
          right: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                credential.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style(10.5, FontWeight.w700, accent, spacing: 0.4),
              ),
              if (widget.placeholder)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: CustomPaint(
                    size: const Size(6 * 16 * 0.5, 16 * 0.78),
                    painter: _SlotPainter(text),
                  ),
                )
              else if (hint.isNotEmpty)
                Text(
                  hint,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: style(16, FontWeight.w700, text, height: 1.25),
                ),
            ],
          ),
        ),
        Positioned(
          left: _stageLeft,
          top: _stageTop,
          child: _Stage(
            logo: _logo,
            pictogram: _pictogram,
            initial: initial,
            // On the issuer's own colour the logo stands on a tint of it;
            // without one on white, where any logo shows.
            tile: background == null
                ? Colors.white
                : text.withValues(alpha: 0.12),
            edge: (background == null ? Colors.white : text).withValues(
              alpha: 0.35,
            ),
            ink: background == null ? colors.top : text,
          ),
        ),
        if (issuer.isNotEmpty)
          Positioned(
            left: 20,
            bottom: 16,
            width: _stageLeft - 20 - 15,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr("issuance.source.issued_by"),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style(9.5, FontWeight.w600, accent, height: 1.37),
                ),
                Text(
                  issuer,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: style(12, FontWeight.w700, text, height: 1.25),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A word about what is wrong with a card, in its top right corner (in the
/// strip that shows in the stack): white with red text, the same on every
/// card and in light and dark mode, like the card itself.
class _ProblemTag extends StatelessWidget {
  final String label;

  const _ProblemTag(this.label);

  @override
  Widget build(BuildContext context) => Container(
    key: const Key("card_problem_tag"),
    height: 24,
    padding: const EdgeInsets.symmetric(horizontal: 9),
    alignment: Alignment.center,
    decoration: const ShapeDecoration(
      color: Colors.white,
      shape: StadiumBorder(),
    ),
    child: Text(
      label,
      maxLines: 1,
      style: const TextStyle(
        fontFamily: YiviPalette.bodyFont,
        fontSize: 11.5,
        height: 1.2,
        fontWeight: FontWeight.w700,
        color: Color(0xFFB3261E),
      ),
    ),
  );
}

/// The value a card without a design of its own shows where the page has
/// no hint for it ([CredentialCardArt.hintText]): its main value, as for a
/// single card of its type ([instanceHintFor]). Null when it has none.
String? ownCardHint(Credential credential) =>
    switch (instanceHintFor(credential, [credential])) {
      ValueHint(:final text) => text,
      _ => null,
    };

/// What is wrong with [credential] in one word, for the tag on its card
/// ([CredentialCardArt.problem]): revoked, or past its end date. Null for a
/// card that works.
String? cardProblemOf(BuildContext context, Credential credential) {
  if (credential.revoked) return context.tr("credential.revoked");
  if (credential.expired) return context.tr("share.problem.expired");
  return null;
}

/// A gradient from the top of the card to its bottom.
class _GradientPainter extends CustomPainter {
  const _GradientPainter(this.colors, {this.stops});

  final List<Color> colors;
  final List<double>? stops;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
          stops: stops,
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GradientPainter old) =>
      !listEquals(old.colors, colors) || !listEquals(old.stops, stops);
}

/// Where the stage stands and how large it is: as on the phone card.
const _stageLeft = 211.0;
const _stageTop = 91.0;
const _stageSize = 106.0;
const _stageRadius = 24.0;

/// The tile in the card's header, as on the built-in cards: glass in the
/// text colour, with the logo as a pictogram in that colour, or the issuer's
/// initial when the pictogram would be too small to read.
class _HeaderTile extends StatelessWidget {
  final LogoPictogram? pictogram;
  final String? initial;
  final Color color;

  const _HeaderTile({
    required this.pictogram,
    required this.initial,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final mask = pictogram?.mask;
    final letter = initial;
    return Container(
      width: 31,
      height: 31,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: color.withValues(alpha: 0.14),
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(10)),
          side: BorderSide(color: color.withValues(alpha: 0.32)),
        ),
      ),
      child: mask != null && !pictogram!.tooSmallToRead
          ? RawImage(
              image: mask,
              width: logoPictogramSize,
              height: logoPictogramSize,
              fit: BoxFit.contain,
              color: color,
              colorBlendMode: BlendMode.srcIn,
              filterQuality: FilterQuality.medium,
            )
          : letter == null
          ? null
          : Text(
              letter,
              style: TextStyle(
                fontFamily: YiviPalette.bodyFont,
                fontWeight: FontWeight.w700,
                fontSize: 17,
                height: 1,
                color: color,
              ),
            ),
    );
  }
}

/// The issuer's logo in full on the card's stage: a logo with its own
/// background fills the stage, a see-through one stands on [tile]. Without a
/// logo the issuer's initial.
class _Stage extends StatelessWidget {
  final LogoImage? logo;
  final LogoPictogram? pictogram;
  final String? initial;
  final Color tile;
  final Color edge;

  /// The colour of the initial.
  final Color ink;

  const _Stage({
    required this.logo,
    required this.pictogram,
    required this.initial,
    required this.tile,
    required this.edge,
    required this.ink,
  });

  @override
  Widget build(BuildContext context) {
    final logo = this.logo;
    final ground = pictogram?.ground;
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(_stageRadius)),
    );
    return Container(
      width: _stageSize,
      height: _stageSize,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: ShapeDecoration(color: ground ?? tile, shape: shape),
      foregroundDecoration: ShapeDecoration(
        shape: shape.copyWith(side: BorderSide(color: edge)),
      ),
      padding: EdgeInsets.all(logo != null && ground != null ? 0 : 16),
      child: logo != null
          ? Base64Image(
              base64: logo.base64,
              mimeType: logo.mimeType,
              fit: BoxFit.contain,
              size: _stageSize,
            )
          : Text(
              initial ?? "?",
              style: TextStyle(
                fontFamily: YiviPalette.bodyFont,
                fontWeight: FontWeight.w700,
                fontSize: 46,
                height: 1,
                color: ink,
              ),
            ),
    );
  }
}

/// An empty value slot on the Yivi card, as [drawValueSlots] draws one in a
/// template: a rounded box with a faint fill and a dashed edge.
class _SlotPainter extends CustomPainter {
  _SlotPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(valueSlotRadius(size.height)),
    );
    canvas.drawRRect(
      box,
      Paint()..color = color.withValues(alpha: valueSlotFillOpacity),
    );
    final edge = Paint()
      ..color = color.withValues(alpha: valueSlotEdgeOpacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = valueSlotEdgeWidth;
    for (final metric in (Path()..addRRect(box)).computeMetrics()) {
      for (
        var d = 0.0;
        d < metric.length;
        d += valueSlotDash + valueSlotDashGap
      ) {
        canvas.drawPath(metric.extractPath(d, d + valueSlotDash), edge);
      }
    }
  }

  @override
  bool shouldRepaint(_SlotPainter old) => old.color != color;
}

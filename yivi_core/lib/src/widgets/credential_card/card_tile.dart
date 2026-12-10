import "package:material_ui/material_ui.dart";

import "../../models/credential.dart";
import "../../theme/yivi_corners.dart";
import "../../theme/yivi_edges.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../surfaces/dashed_outline_painter.dart";
import "attribute_list/pinned_path.dart";
import "card_art/credential_card_art.dart";

/// A card as a tile: small card art, the name and issuer, an optional chip
/// and trailing control, and below that the values (and anything else in
/// [body]).
///
/// Plain data only: the activity details and the cards received in a
/// session both build one.
class CardTile extends StatelessWidget {
  /// Width of the small card art, at the card's 358:226 ratio.
  static const double miniWidth = 58;
  static const double miniHeight =
      miniWidth *
      CredentialCardArt.designHeight /
      CredentialCardArt.designWidth;

  final Widget art;
  final String title;
  final String subtitle;
  final Widget? chip;
  final Widget? trailing;
  final List<Widget> body;

  /// A spot for a card that is not there yet: see-through, with a dashed
  /// outline instead of a shadow.
  final bool dashed;

  /// A strip across the bottom of the tile, edge to edge: a [CardTileStrip]
  /// with another choice, a problem, or a note.
  final Widget? footer;

  /// Lines the title may take; one by default, cut off with "…".
  final int titleMaxLines;

  /// Lines the subtitle may take; one by default.
  final int subtitleMaxLines;

  /// On the head (the art, the title and the subtitle), to see when it has
  /// scrolled away.
  final Key? headKey;

  /// The room under [body]: none for a [CardAttributeList], whose rows keep
  /// their own.
  final double bottomPadding;

  const CardTile({
    super.key,
    required this.art,
    required this.title,
    required this.subtitle,
    this.chip,
    this.trailing,
    this.body = const [],
    this.dashed = false,
    this.footer,
    this.titleMaxLines = 1,
    this.subtitleMaxLines = 1,
    this.headKey,
    this.bottomPadding = YiviSpace.x12,
  });

  static const _shape = RoundedRectangleBorder(
    borderRadius: YiviCorners.cardRadius,
  );

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final decoration = dashed
        ? ShapeDecoration(
            color: palette.surface.withValues(alpha: 0.45),
            shape: _shape,
          )
        : ShapeDecoration(
            color: palette.surface,
            shape: RoundedRectangleBorder(
              borderRadius: YiviCorners.cardRadius,
              side: YiviEdges.block(context),
            ),
          );
    final tile = CustomPaint(
      foregroundPainter: dashed
          ? DashedOutlinePainter(
              shape: _shape,
              rtl: Directionality.of(context) == TextDirection.rtl,
              color: palette.link.withValues(alpha: 0.35),
            )
          : null,
      child: DecoratedBox(
        decoration: decoration,
        child: _withFooter(
          Padding(
            padding: EdgeInsets.fromLTRB(
              YiviSpace.x16,
              YiviSpace.x16,
              YiviSpace.x16,
              bottomPadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: YiviSpace.x12,
              children: [
                Row(
                  key: headKey,
                  spacing: YiviSpace.x12,
                  children: [
                    ExcludeSemantics(child: art),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: titleMaxLines,
                            overflow: TextOverflow.ellipsis,
                            style: palette
                                .display(15)
                                .copyWith(color: palette.text),
                          ),
                          Text(
                            subtitle,
                            maxLines: subtitleMaxLines,
                            overflow: TextOverflow.ellipsis,
                            style: palette.caption.copyWith(
                              color: palette.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ?chip,
                    ?trailing,
                  ],
                ),
                ...body,
              ],
            ),
          ),
        ),
      ),
    );
    // Values in it pin their path under the page's bar.
    if (body.isEmpty) return tile;
    return PinnedPathFrame(radius: YiviCorners.cardRadius, child: tile);
  }

  /// The content, with the [footer] strip under it, clipped to the tile's
  /// corners.
  Widget _withFooter(Widget content) {
    final strip = footer;
    if (strip == null) return content;
    return ClipPath(
      clipper: const ShapeBorderClipper(shape: _shape),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [content, strip],
      ),
    );
  }
}

/// A strip across the bottom of a [CardTile]: a line above and a row with
/// [children] (what state the card is in, and a pill to act on it). [line]
/// colours the line above it.
class CardTileStrip extends StatelessWidget {
  final List<Widget> children;
  final Color? line;

  const CardTileStrip({super.key, required this.children, this.line});

  /// The text in a strip.
  static TextStyle textStyle(BuildContext context) {
    final palette = YiviPalette.of(context);
    return palette.body(15).copyWith(height: 20 / 15, color: palette.heading);
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: line ?? palette.divider)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          YiviSpace.x16,
          YiviSpace.x12,
          YiviSpace.x16,
          YiviSpace.x12,
        ),
        child: Row(spacing: YiviSpace.x12, children: children),
      ),
    );
  }
}

/// Several cards as small card art, overlapping a little.
class CardTileMiniCards extends StatelessWidget {
  final List<Credential> cards;

  const CardTileMiniCards({super.key, required this.cards});

  @override
  Widget build(BuildContext context) {
    const w = CardTile.miniWidth;
    const h = CardTile.miniHeight;
    const step = 20.0;
    return SizedBox(
      width: w + (cards.length - 1) * step,
      height: h + (cards.length - 1) * 6,
      child: Stack(
        children: [
          for (final (i, card) in cards.indexed)
            Positioned(
              left: i * step,
              top: i * 6.0,
              child: CredentialCardArt(credential: card, width: w),
            ),
        ],
      ),
    );
  }
}

/// The outline of the chosen card: a 2 pt line in the link colour, 3 pt
/// outside [child] (a [CardTile]), as on the credential's page. Drawn
/// outside the card, so the card keeps its size.
class CardTileOutline extends StatelessWidget {
  final Widget child;
  final bool shown;

  /// The ring's colour; the link colour by default (green for a card that
  /// just landed).
  final Color? color;

  const CardTileOutline({
    super.key,
    required this.child,
    required this.shown,
    this.color,
  });

  static const _ring = 2.0;
  static const _gap = 3.0;

  @override
  Widget build(BuildContext context) {
    if (!shown) return child;
    final palette = YiviPalette.of(context);
    const out = -(_ring + _gap);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          left: out,
          top: out,
          right: out,
          bottom: out,
          child: IgnorePointer(
            child: DecoratedBox(
              key: const Key("card_tile_outline"),
              decoration: ShapeDecoration(
                shape: RoundedRectangleBorder(
                  borderRadius: const BorderRadius.all(
                    Radius.circular(YiviCorners.card + _ring + _gap),
                  ),
                  side: BorderSide(color: color ?? palette.link, width: _ring),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

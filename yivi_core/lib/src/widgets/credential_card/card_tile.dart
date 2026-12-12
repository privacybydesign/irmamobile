import "package:material_ui/material_ui.dart";

import "../../theme/yivi_corners.dart";
import "../../theme/yivi_edges.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "attribute_list/pinned_path.dart";

/// A card as a tile: small card art, the name and issuer, an optional chip,
/// and below that the values (and anything else in [body]).
///
/// Plain data only: the activity details and the cards received in a
/// session both build one.
class CardTile extends StatelessWidget {
  /// Width of the small card art, at the card's 358:226 ratio.
  static const double miniWidth = 58;

  final Widget art;
  final String title;
  final String subtitle;
  final Widget? chip;
  final List<Widget> body;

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
    this.body = const [],
    this.headKey,
    this.bottomPadding = YiviSpace.x12,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final decoration = ShapeDecoration(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: YiviCorners.cardRadius,
        side: YiviEdges.block(context),
      ),
    );
    final tile = DecoratedBox(
      decoration: decoration,
      child: Padding(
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
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: palette
                            .display(15)
                            .copyWith(color: palette.text),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: palette.caption.copyWith(
                          color: palette.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                ?chip,
              ],
            ),
            ...body,
          ],
        ),
      ),
    );
    // Values in it pin their path under the page's bar.
    if (body.isEmpty) return tile;
    return PinnedPathFrame(radius: YiviCorners.cardRadius, child: tile);
  }
}

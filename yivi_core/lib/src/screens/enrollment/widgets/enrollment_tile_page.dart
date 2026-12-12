import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_corners.dart";
import "../../../theme/yivi_edges.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../widgets/surfaces/icon_square.dart";
import "enrollment_page.dart";

/// The side of the large tile at the top of an enrollment step.
double enrollmentTileSize(BuildContext context) =>
    isTabletWindow(context) ? 168 : 132;

/// An enrollment step with a large tile (the Face ID step, error reports):
/// upright the tile and [text] together in the middle, [buttons] low;
/// sideways [text] with [buttons] beside the tile.
class EnrollmentTilePage extends StatelessWidget {
  /// The tile, centred ([EnrollmentTilePage.tile]).
  final Widget tile;
  final Widget text;
  final Widget buttons;

  /// How the tile and [text] line up upright, and [text] and [buttons]
  /// sideways.
  final CrossAxisAlignment uprightAlignment;
  final CrossAxisAlignment sidewaysAlignment;

  /// Sideways, between [text] and [buttons].
  final double sidewaysGap;

  const EnrollmentTilePage({
    super.key,
    required this.tile,
    required this.text,
    required this.buttons,
    required this.uprightAlignment,
    required this.sidewaysAlignment,
    required this.sidewaysGap,
  });

  /// The tile's square: the surface colour in the tile corner, outlined
  /// with Increase Contrast, [enrollmentTileSize] across; an [icon] in it
  /// or a [child].
  static Widget square(
    BuildContext context, {
    IconData? icon,
    Color? ink,
    double? iconSize,
    Widget? child,
  }) => IconSquare(
    icon: icon,
    fill: YiviPalette.of(context).surface,
    ink: ink,
    size: enrollmentTileSize(context),
    iconSize: iconSize,
    radius: YiviCorners.iconTile,
    side: YiviEdges.block(context),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final icon = Center(child: ExcludeSemantics(child: tile));
    if (!enrollmentSideways(context)) {
      return EnrollmentPage(
        about: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: uprightAlignment,
          children: [
            icon,
            const SizedBox(height: YiviSpace.x24),
            text,
          ],
        ),
        action: buttons,
      );
    }
    return EnrollmentPage(
      about: icon,
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: sidewaysAlignment,
        children: [
          text,
          SizedBox(height: sidewaysGap),
          buttons,
        ],
      ),
    );
  }
}

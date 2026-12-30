import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_corners.dart";
import "../../../theme/yivi_edges.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../widgets/surfaces/icon_square.dart";
import "enrollment_layout.dart";
import "enrollment_page.dart";

/// [enrollmentTileSize] on a phone.
const enrollmentPhoneTileSize = 132.0;

/// The side of the large tile at the top of an enrollment step: half as
/// large again on a tablet.
double enrollmentTileSize(BuildContext context) =>
    isTabletWindow(context) ? 252 : enrollmentPhoneTileSize;

/// An enrollment step with a large tile (the Face ID step, error reports):
/// upright the tile, the title and [body] together in the middle, [buttons]
/// low; on a phone held sideways the tile and the title on the left, [body]
/// and [buttons] on the right; on a tablet held sideways the tile alone on
/// the left.
class EnrollmentTilePage extends StatelessWidget {
  /// The tile, centred ([EnrollmentTilePage.tile]).
  final Widget tile;
  final String titleKey;

  /// Under the title: the explanation, or what is sent with a note.
  final Widget body;
  final Widget buttons;

  /// Between the title and [body].
  final double bodyGap;

  /// How the tile, the title and [body] line up upright, and the title,
  /// [body] and [buttons] on a tablet held sideways.
  final CrossAxisAlignment uprightAlignment;
  final CrossAxisAlignment sidewaysAlignment;

  /// On a phone held sideways, between [body] and [buttons].
  final double sidewaysGap;

  const EnrollmentTilePage({
    super.key,
    required this.tile,
    required this.titleKey,
    required this.body,
    required this.buttons,
    required this.bodyGap,
    required this.uprightAlignment,
    required this.sidewaysAlignment,
    required this.sidewaysGap,
  });

  /// The tile's square: the surface colour in the tile corner, outlined
  /// with Increase Contrast, [enrollmentTileSize] across, with [child]
  /// in it.
  static Widget square(BuildContext context, {required Widget child}) =>
      IconSquare(
        fill: YiviPalette.of(context).surface,
        size: enrollmentTileSize(context),
        radius: YiviCorners.iconTile,
        side: YiviEdges.block(context),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final icon = Center(child: ExcludeSemantics(child: tile));
    final layout = EnrollmentLayout.of(context);
    switch (layout) {
      case EnrollmentLayout.uprightPhone || EnrollmentLayout.uprightTablet:
        return EnrollmentPage(
          about: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: uprightAlignment,
            children: [
              icon,
              SizedBox(
                height: layout.tablet ? enrollmentTabletGap : YiviSpace.x24,
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: uprightAlignment,
                children: [
                  EnrollmentTitle(titleKey, textAlign: TextAlign.center),
                  SizedBox(height: bodyGap),
                  body,
                ],
              ),
            ],
          ),
          action: buttons,
        );
      case EnrollmentLayout.phoneSideways:
        // The tile and the title on the left, as every step held sideways.
        return EnrollmentPage(
          about: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              const SizedBox(height: YiviSpace.x16),
              EnrollmentTitle(titleKey, textAlign: TextAlign.center),
            ],
          ),
          fillAction: true,
          action: EnrollmentSidewaysAction(
            content: body,
            buttons: buttons,
            gap: sidewaysGap,
          ),
        );
      case EnrollmentLayout.tabletSideways:
        return EnrollmentPage(
          about: icon,
          action: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: sidewaysAlignment,
            children: [
              EnrollmentTitle(titleKey, textAlign: TextAlign.start),
              SizedBox(height: bodyGap),
              body,
              const SizedBox(height: enrollmentTabletGap),
              buttons,
            ],
          ),
        );
    }
  }
}

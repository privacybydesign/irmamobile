import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../widgets/surfaces/corner_badge.dart";
import "../activity_entry.dart";

/// What happened, as a round badge in the kind's colour: on a logo or on
/// deleted cards (with a [ring] in the colour of what is under it), and
/// before the kind's name.
class ActivityKindBadge extends StatelessWidget {
  final ActivityKind kind;
  final double size;
  final double iconSize;
  final Color? ring;
  final double ringWidth;

  const ActivityKindBadge(
    this.kind, {
    super.key,
    this.size = 20,
    this.iconSize = 12,
    this.ring,
    this.ringWidth = 0,
  });

  @override
  Widget build(BuildContext context) => CornerBadge(
    icon: kind.icon,
    fill: kind.badge(YiviPalette.of(context)),
    size: size,
    iconSize: iconSize,
    ring: ring,
    ringWidth: ringWidth,
  );
}

import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/i18n.dart";
import "../../../widgets/surfaces/point_row.dart";

/// A row of an enrollment page's group ([PointRow]), from translation keys:
/// the welcome page's values and the terms in short.
class EnrollmentPointRow extends StatelessWidget {
  final IconData icon;
  final String titleKey;
  final String textKey;

  const EnrollmentPointRow({
    super.key,
    required this.icon,
    required this.titleKey,
    required this.textKey,
  });

  static const double dividerIndent = PointRow.dividerIndent;

  static Widget iconSquare(YiviPalette palette, IconData icon) =>
      PointRow.iconSquare(palette, icon);

  /// On a tablet a row is about 88 high (one line of text), 64 on a phone.
  static const double tabletVertical = 23;

  @override
  Widget build(BuildContext context) => PointRow(
    icon: icon,
    title: context.tr(titleKey),
    text: context.tr(textKey),
    vertical: isTabletWindow(context) ? tabletVertical : YiviSpace.x12,
  );
}

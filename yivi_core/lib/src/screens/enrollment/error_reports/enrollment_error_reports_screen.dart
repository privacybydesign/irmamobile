import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../../widgets/surfaces/inset_group.dart";
import "../widgets/enrollment_actions.dart";
import "../widgets/enrollment_page.dart";
import "../widgets/enrollment_pictures.dart";
import "../widgets/enrollment_point_row.dart";
import "../widgets/enrollment_tile_page.dart";

/// Error reports, "Help improve Yivi?": whether the app may send error
/// reports and now and then its status, in the layout of the Face ID step
/// with its own picture in the tile's place, and what is sent in short on
/// the page itself. Don't share and Share reports are equal answers
/// ([actions]); either can be changed later in Settings.
class EnrollmentErrorReportsScreen extends StatelessWidget {
  final EnrollmentStepActions actions;

  const EnrollmentErrorReportsScreen({super.key, required this.actions});

  static const _points = [
    (
      Icons.error_outline_rounded,
      "enrollment.error_reports.details.point_1_title",
      "enrollment.error_reports.details.point_1_text",
    ),
    (
      Icons.monitor_heart_outlined,
      "enrollment.error_reports.details.point_2_title",
      "enrollment.error_reports.details.point_2_text",
    ),
    (
      Icons.visibility_off_outlined,
      "enrollment.error_reports.details.point_3_title",
      "enrollment.error_reports.details.point_3_text",
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final sideways = enrollmentSideways(context);
    final align = sideways ? TextAlign.start : TextAlign.center;

    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: sideways
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        EnrollmentTitle("enrollment.error_reports.title", textAlign: align),
        const SizedBox(height: YiviSpace.x16),
        // What is sent, in short: what the reporting details sheet held.
        InsetGroup(
          key: const Key("error_reports_points"),
          dividerIndent: EnrollmentPointRow.dividerIndent,
          children: [
            for (final (icon, title, text) in _points)
              EnrollmentPointRow(icon: icon, titleKey: title, textKey: text),
          ],
        ),
        const SizedBox(height: YiviSpace.x12),
        Text(
          context.tr("enrollment.error_reports.later"),
          textAlign: align,
          style: palette.paragraphSmall.copyWith(color: palette.secondaryText),
        ),
      ],
    );
    return EnrollmentTilePage(
      tile: EnrollmentPictureView(
        key: const Key("enrollment_error_reports_picture"),
        picture: EnrollmentPicture.errorReports,
        width: EnrollmentPictureView.largeWidth(context),
        // Upright only the picture sits higher, not the text.
        raised: !sideways,
      ),
      text: text,
      buttons: SizedBox(
        width: double.infinity,
        child: EnrollmentStepButtons(actions: actions),
      ),
      uprightAlignment: CrossAxisAlignment.center,
      sidewaysAlignment: CrossAxisAlignment.start,
      sidewaysGap: YiviSpace.x16,
    );
  }
}

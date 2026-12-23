import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_space.dart";
import "enrollment_pictures.dart";

/// The picture at the top of a sheet opened from an enrollment step: the
/// picture of the document it shows.
class EnrollmentSheetHero extends StatelessWidget {
  final EnrollmentPicture picture;

  const EnrollmentSheetHero({super.key, required this.picture});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: YiviSpace.x8, bottom: YiviSpace.x24),
    child: Center(
      child: EnrollmentPictureView(
        key: const Key("enrollment_sheet_hero"),
        picture: picture,
        width: EnrollmentPictureView.sheetWidth(context),
      ),
    ),
  );
}

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:local_auth/local_auth.dart";
import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../pin/providers/biometric_provider.dart";
import "../../pin/widgets/biometric_glyph.dart";
import "../done/enrollment_done_page.dart";
import "../widgets/enrollment_actions.dart";
import "../widgets/enrollment_layout.dart";
import "../widgets/enrollment_page.dart";
import "../widgets/enrollment_tile_page.dart";

/// What the device calls its biometric, for the strings
/// `enrollment.biometric.*_<kind>`: Face ID or Touch ID on iOS, face unlock
/// or fingerprint on Android.
String biometricKindOf(BuildContext context, BiometricType? type) =>
    switch (type) {
      BiometricType.face => isIOSTheme(context) ? "face_id" : "face",
      BiometricType.fingerprint =>
        isIOSTheme(context) ? "touch_id" : "fingerprint",
      _ => "fingerprint",
    };

/// The enrollment step that offers Face ID, Touch ID or the fingerprint to
/// open the app. Sharing data still asks for the PIN.
///
/// Its buttons ([actions]: Not now, Use …) belong to the enrollment: Use
/// first confirms with the system prompt and only then turns it on; a failed
/// or cancelled prompt leaves it off, and the step is done either way.
class EnrollmentBiometricScreen extends ConsumerWidget {
  final EnrollmentStepActions actions;

  const EnrollmentBiometricScreen({super.key, required this.actions});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = YiviPalette.of(context);
    final layout = EnrollmentLayout.of(context);
    final type = ref.watch(biometricTypeProvider).value;
    final kind = biometricKindOf(context, type);
    final align = layout.sideways ? TextAlign.start : TextAlign.center;

    // Half as large again on a tablet, with its tile.
    final glyph = layout.tablet ? 138.0 : 72.0;
    // Turns into the lock of the done page when that comes in.
    final tile = enrollmentBiometricTile(
      EnrollmentTilePage.square(
        context,
        child: BiometricGlyph(type: type, color: palette.link, size: glyph),
      ),
    );

    return EnrollmentTilePage(
      tile: tile,
      titleKey: "enrollment.biometric.title_$kind",
      body: EnrollmentLead("enrollment.biometric.body", textAlign: align),
      bodyGap: YiviSpace.x8,
      buttons: EnrollmentStepButtons(actions: actions),
      uprightAlignment: CrossAxisAlignment.stretch,
      sidewaysAlignment: CrossAxisAlignment.stretch,
      sidewaysGap: YiviSpace.x24,
    );
  }
}

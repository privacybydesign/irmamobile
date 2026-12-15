import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "qr_scanner.dart";

/// Shown by a [QrScannerFactory] implementation in place of the camera
/// picture when the camera cannot be started: what went wrong, in the scan
/// window, white on the dark camera.
class QrCameraError extends StatelessWidget {
  /// The cause as the scanner reports it. Not translated: it is there so
  /// that support can read it from a screenshot.
  final String details;

  const QrCameraError({super.key, required this.details});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        final window = QRScannerState.windowFor(constraints.biggest);
        return Stack(
          children: [
            Positioned.fromRect(
              rect: window.deflate(YiviSpace.x12),
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: YiviSpace.x8,
                    children: [
                      Text(
                        context.tr("qr_scanner.camera_error.title"),
                        style: palette.display(17),
                        textAlign: TextAlign.center,
                      ),
                      Text(
                        context.tr("qr_scanner.camera_error.message"),
                        style: palette.rowSubtitle,
                        textAlign: TextAlign.center,
                      ),
                      Text(
                        details,
                        style: palette.caption.copyWith(
                          color: palette.secondaryText,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

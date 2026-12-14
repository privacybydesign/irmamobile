import "package:material_ui/material_ui.dart";

import "../../../theme/theme.dart";
import "../../../widgets/translated_text.dart";

/// Shown by a [QrScannerFactory] implementation in place of the camera preview
/// when the camera cannot be started.
class QrCameraError extends StatelessWidget {
  /// The cause as the scanner reports it. Not translated: it is there so that
  /// support can read it from a screenshot.
  final String details;

  const QrCameraError({super.key, required this.details});

  @override
  Widget build(BuildContext context) {
    final textTheme = IrmaTheme.of(context).textTheme;

    return ColoredBox(
      color: Colors.black,
      // QRScanner draws its instruction over the top third and the scan window
      // below it, so start at the top of that window.
      child: Align(
        alignment: Alignment.bottomCenter,
        child: FractionallySizedBox(
          heightFactor: 0.6,
          widthFactor: 0.8,
          child: Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 16,
                children: [
                  TranslatedText(
                    "qr_scanner.camera_error.title",
                    style: textTheme.displaySmall?.copyWith(
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  TranslatedText(
                    "qr_scanner.camera_error.message",
                    style: textTheme.bodyMedium?.copyWith(color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                  Text(
                    details,
                    style: textTheme.bodySmall?.copyWith(color: Colors.white70),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

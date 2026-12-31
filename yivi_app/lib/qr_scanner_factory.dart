import "package:flutter/foundation.dart";
import "package:flutter/widgets.dart";
import "package:mobile_scanner/mobile_scanner.dart";
import "package:yivi_core/yivi_core.dart";

/// QR scanner backed by `mobile_scanner` (CameraX + bundled ML Kit on
/// Android, AVFoundation on iOS). Renders into a Flutter texture rather than
/// a SurfaceView-based PlatformView, so Impeller can composite it.
class MobileScannerQrFactory implements QrScannerFactory {
  @override
  Widget build({required void Function(String code) onCodeFound}) {
    return MobileScanner(
      controller: MobileScannerController(
        formats: const [BarcodeFormat.qrCode],
        // On iOS, pin to the standard 1x back camera. CameraLensType.any lets
        // iOS pick the virtual builtInTripleCamera, whose default zoom maps to
        // the ultra-wide (0.5x) constituent lens. Note the naming trap:
        // `normal` is the wide-angle 1x lens; `wide` is the ultra-wide one.
        //
        // On Android `any` is the default back camera, which is the 1x one. Do
        // not pin it there: `normal` only accepts a camera that reports a
        // 20-35mm equivalent focal length, and since mobile_scanner 7.4.0 a
        // phone without one gets "No cameras available" instead of a fallback.
        lensType: defaultTargetPlatform == .iOS
            ? CameraLensType.normal
            : CameraLensType.any,
      ),
      onDetect: (capture) {
        final raw = capture.barcodes.firstOrNull?.rawValue;
        if (raw != null) onCodeFound(raw);
      },
      errorBuilder: (_, error) => QrCameraError(
        details: [
          error.errorCode.name,
          ?error.errorDetails?.message,
        ].join(": "),
      ),
    );
  }
}

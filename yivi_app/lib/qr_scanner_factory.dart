import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter/widgets.dart";
import "package:mobile_scanner/mobile_scanner.dart";
import "package:yivi_core/yivi_core.dart";

/// QR scanner backed by `mobile_scanner` (CameraX + bundled ML Kit on
/// Android, AVFoundation on iOS). Renders into a Flutter texture rather than
/// a SurfaceView-based PlatformView, so Impeller can composite it.
class MobileScannerQrFactory implements QrScannerFactory {
  @override
  Widget build({
    required void Function(String code) onCodeFound,
    required ScannerTorch torch,
  }) => _Scanner(onCodeFound: onCodeFound, torch: torch);
}

class _Scanner extends StatefulWidget {
  final void Function(String code) onCodeFound;
  final ScannerTorch torch;

  const _Scanner({required this.onCodeFound, required this.torch});

  @override
  State<_Scanner> createState() => _ScannerState();
}

class _ScannerState extends State<_Scanner> {
  // Owned here, so the torch can be switched and the camera is released
  // with the scanner (MobileScanner stops a controller it is given, but
  // leaves disposing it to its owner).
  final _controller = qrScannerController();

  @override
  void initState() {
    super.initState();
    widget.torch.connect(() => unawaited(_controller.toggleTorch()));
    _controller.addListener(_reportTorch);
  }

  void _reportTorch() {
    final state = _controller.value.torchState;
    widget.torch.report(
      available: state != TorchState.unavailable,
      on: state == TorchState.on,
    );
  }

  @override
  void dispose() {
    widget.torch.connect(null);
    _controller.removeListener(_reportTorch);
    unawaited(_controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MobileScanner(
      controller: _controller,
      onDetect: (capture) {
        final raw = capture.barcodes.firstOrNull?.rawValue;
        if (raw != null) widget.onCodeFound(raw);
      },
      errorBuilder: (_, error) => qrCameraError(error),
    );
  }
}

/// The scanner's camera: QR codes only, from the back camera.
@visibleForTesting
MobileScannerController qrScannerController() => MobileScannerController(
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
);

/// Our own message when the camera cannot be started, with the cause as
/// mobile_scanner reports it.
@visibleForTesting
QrCameraError qrCameraError(MobileScannerException error) => QrCameraError(
  details: [error.errorCode.name, ?error.errorDetails?.message].join(": "),
);

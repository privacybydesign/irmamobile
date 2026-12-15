import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mobile_scanner/mobile_scanner.dart";
import "package:yivi/qr_scanner_factory.dart";

MobileScannerController _controllerFor(TargetPlatform platform) {
  debugDefaultTargetPlatformOverride = platform;
  try {
    return qrScannerController();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

void main() {
  test("takes the default back camera on Android", () {
    // CameraLensType.normal fails on phones without a camera that reports a
    // 20-35mm equivalent focal length.
    final controller = _controllerFor(TargetPlatform.android);

    expect(controller.lensType, CameraLensType.any);
    expect(controller.facing, CameraFacing.back);
  });

  test("pins the 1x camera on iOS", () {
    // CameraLensType.any gives the ultra-wide lens on iPhones with three.
    final controller = _controllerFor(TargetPlatform.iOS);

    expect(controller.lensType, CameraLensType.normal);
    expect(controller.facing, CameraFacing.back);
  });

  test("shows our own message when the camera cannot be started", () {
    expect(
      qrCameraError(
        const MobileScannerException(
          errorCode: MobileScannerErrorCode.unsupported,
          errorDetails: MobileScannerErrorDetails(
            message: "No cameras available.",
          ),
        ),
      ).details,
      "unsupported: No cameras available.",
    );
    expect(
      qrCameraError(
        const MobileScannerException(
          errorCode: MobileScannerErrorCode.genericError,
        ),
      ).details,
      "genericError",
    );
  });
}

import "package:flutter/foundation.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mobile_scanner/mobile_scanner.dart";
import "package:yivi/qr_scanner_factory.dart";
import "package:yivi_core/yivi_core.dart";

MobileScanner _buildFor(TargetPlatform platform) {
  debugDefaultTargetPlatformOverride = platform;
  try {
    return MobileScannerQrFactory().build(onCodeFound: (_) {}) as MobileScanner;
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

void main() {
  test("takes the default back camera on Android", () {
    // CameraLensType.normal fails on phones without a camera that reports a
    // 20-35mm equivalent focal length.
    final controller = _buildFor(TargetPlatform.android).controller!;

    expect(controller.lensType, CameraLensType.any);
    expect(controller.facing, CameraFacing.back);
  });

  test("pins the 1x camera on iOS", () {
    // CameraLensType.any gives the ultra-wide lens on iPhones with three.
    final controller = _buildFor(TargetPlatform.iOS).controller!;

    expect(controller.lensType, CameraLensType.normal);
    expect(controller.facing, CameraFacing.back);
  });

  testWidgets("shows our own message when the camera cannot be started", (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox());
    final errorBuilder = _buildFor(TargetPlatform.android).errorBuilder!;

    Widget buildError(MobileScannerException error) =>
        errorBuilder(tester.element(find.byType(SizedBox)), error);

    expect(
      buildError(
        const MobileScannerException(
          errorCode: MobileScannerErrorCode.unsupported,
          errorDetails: MobileScannerErrorDetails(
            message: "No cameras available.",
          ),
        ),
      ),
      isA<QrCameraError>().having(
        (e) => e.details,
        "details",
        "unsupported: No cameras available.",
      ),
    );
    expect(
      buildError(
        const MobileScannerException(
          errorCode: MobileScannerErrorCode.genericError,
        ),
      ),
      isA<QrCameraError>().having((e) => e.details, "details", "genericError"),
    );
  });
}

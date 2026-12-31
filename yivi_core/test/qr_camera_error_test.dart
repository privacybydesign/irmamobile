import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/providers/qr_scanner_factory_provider.dart";
import "package:yivi_core/src/screens/scanner/widgets/qr_camera_error.dart";
import "package:yivi_core/src/screens/scanner/widgets/qr_instruction.dart";
import "package:yivi_core/src/screens/scanner/widgets/qr_scanner.dart";

import "helpers/document_flow_test_app.dart";

/// A scanner whose camera does not start.
class _FailingQrFactory implements QrScannerFactory {
  @override
  Widget build({required void Function(String code) onCodeFound}) =>
      const QrCameraError(details: "unsupported: No cameras available.");
}

Future<void> _pumpScanner(
  WidgetTester tester, {
  Locale locale = const Locale("en", "US"),
  Size surface = documentFlowPhone,
}) => pumpDocumentFlow(
  tester,
  Scaffold(body: QRScanner(onFound: (_) {})),
  locale: locale,
  surface: surface,
  overrides: [qrScannerFactoryProvider.overrideWithValue(_FailingQrFactory())],
);

void main() {
  testWidgets("explains in the user's language that the camera fails", (
    tester,
  ) async {
    await _pumpScanner(tester, locale: const Locale("nl", "NL"));

    expect(find.text("De camera start niet"), findsOneWidget);
    expect(find.textContaining("Sluit andere apps"), findsOneWidget);
    // What support needs from a screenshot.
    expect(find.text("unsupported: No cameras available."), findsOneWidget);
  });

  for (final (name, surface) in [
    ("portrait", documentFlowPhone),
    ("landscape", documentFlowPhone.flipped),
  ]) {
    testWidgets("stays clear of the instruction in $name", (tester) async {
      await _pumpScanner(tester, surface: surface);

      final instruction = tester.getRect(
        find.descendant(
          of: find.byType(QRInstruction),
          matching: find.byType(Container),
        ),
      );
      final title = tester.getRect(find.text("The camera does not start"));
      final details = tester.getRect(find.textContaining("unsupported"));

      expect(title.top, greaterThanOrEqualTo(instruction.bottom));
      expect(details.bottom, lessThanOrEqualTo(surface.height));
    });
  }
}

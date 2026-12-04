import "dart:io";

import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/document_face.dart";

/// The word on the drawn passport's cover fits beside the spine in each of
/// the app's languages, in the display face it is drawn in.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final bold = File("fonts/alexandria/Alexandria-Bold.ttf").readAsBytesSync();
    await (FontLoader("packages/yivi_core/Alexandria")..addFont(
          Future.value(ByteData.sublistView(Uint8List.fromList(bold))),
        ))
        .load();
  });

  for (final word in ["PASSPORT", "PASPOORT", "REISEPASS", "PASSEPORT"]) {
    test("$word fits the cover", () {
      final fit = DocumentFaces.coverWordFit(word);
      // ignore: avoid_print
      print("$word: ${fit.width.toStringAsFixed(1)} wide at ${fit.size}");
      // Beside the spine (6.5) with room to both edges of the 100 wide cover.
      expect(fit.width, lessThanOrEqualTo(76));
      expect(fit.size, greaterThanOrEqualTo(9));
    });
  }
}

import "package:flutter/painting.dart";

/// The colours of the document and phone pictures in the document flow
/// (the NFC stages, the scan scene, the document faces). They have no theme
/// token: they are the same in both themes.
class DocumentColors {
  DocumentColors._();

  // The document faces of the scan scene (see `DocumentFaces`).

  /// An ID card or residence permit: its face, and its border and the edge
  /// of its slab.
  static const idFace = Color(0xFFDCE7F6);
  static const idEdge = Color(0xFF8FA6C8);

  /// A driving licence: its face, and its border and the edge of its slab.
  static const licenceFace = Color(0xFFFADFD6);
  static const licenceEdge = Color(0xFFD69C8C);

  /// What is printed on a card: text lines, the heavier title line, the chip.
  static const faceLines = Color(0x523C506E);
  static const faceTitle = Color(0x803C506E);
  static const faceChip = Color(0xFFD8BE6A);

  /// The photo on an ID card and the figure in it.
  static const idPhoto = Color(0xFFC4D2E8);
  static const idFigure = Color(0xFF7F97BD);

  /// The frame of the licence's photo, and the figure in it.
  static const licenceFigure = Color(0xFFD9A0AE);

  /// The passport: the inside of its cover around the pages, the darker
  /// outside of the cover, the gold printed on it.
  static const passportInside = Color(0xFF7A1E2E);
  static const passportBack = Color(0xFF6B1827);

  /// The outside of the passport's cover seen face on: its lighter band
  /// near the spine, and the cover itself (also its back side as it turns).
  static const passportCoverLight = Color(0xFF7F2032);
  static const passportCover = Color(0xFF74192B);
  static const passportGold = Color(0xFFD9B36A);

  /// The passport's pages: the paper, the two tones of the page block seen
  /// from the side, the lines, the faint ring, the photo and its figure.
  static const passportPage = Color(0xFFF4ECDD);
  static const passportPagesUpper = Color(0xFFDDD2BC);
  static const passportPagesLower = Color(0xFFE9DFCB);
  static const passportLines = Color(0x4D6E5A3C);
  static const passportRing = Color(0xFFE7DECB);
  static const passportPhoto = Color(0xFFE0D2B8);
  static const passportFigure = Color(0xFFA8936D);

  /// The characters of the machine readable lines.
  static const zoneInk = Color(0xCC23262D);

  /// The zone and the marks while the camera looks, and once it has read.
  static const scanBlue = Color(0xFF2F6BDB);
  static const scanGreen = Color(0xFF1E9E5A);

  /// The phone of the scan scene: its side, its body, and its camera screen
  /// from top to bottom.
  static const phoneEdge = Color(0xFF0A0B0D);
  static const phoneBody = Color(0xFF15181C);
  static const phoneScreenTop = Color(0xFF2B323B);
  static const phoneScreenBottom = Color(0xFF20262E);

  /// The person of the face check, seen from the side and in the selfie:
  /// its blues from light to dark, and the mouth.
  static const personLightest = Color(0xFFA9BCDA);
  static const personLight = Color(0xFF93A8CB);
  static const personMid = Color(0xFF7F97BD);
  static const personDark = Color(0xFF5E769F);
  static const personDarkest = Color(0xFF3E5177);
  static const personMouth = Color(0xFF6C83AC);
}

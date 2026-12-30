part of "../document_stage_scene.dart";

/// How a chip read starts, which decides what the drawn phone shows.
enum ChipStart {
  /// With a tap on the app's Start button, after which the system shows its
  /// own scan sheet (an iPhone). The chip is read near the top of the back.
  onTap,

  /// By itself, as soon as the document touches the device (Android). The
  /// chip is read at the middle of the back.
  atOnce,
}

/// The drawn device.
enum StageDevice { phone, tablet }

/// One kind of document on the stage, at 1.35 pt per mm (the open passport
/// a little under scale, at 1.25).
class StageDocument {
  const StageDocument._({
    required this.size,
    required this.face,
    required this.preview,
    required this.lead,
    required this.tail,
    this.opens = false,
    this.turnsOver = false,
    this.edge = DocumentColors.passportBack,
  });

  static const passport = StageDocument._(
    size: Size(156, 220),
    face: DocumentFaceKind.passportOpen,
    preview: 0.5,
    lead: StageTimes.rest + StageTimes.passportTurn + 1500,
    tail: 1300,
    opens: true,
  );
  static const card = StageDocument._(
    size: Size(116, 73),
    face: DocumentFaceKind.idCardBack,
    preview: 0.64,
    lead: StageTimes.rest + 1600,
    tail: 1000,
    turnsOver: true,
    edge: DocumentColors.idEdge,
  );
  static const licence = StageDocument._(
    size: Size(116, 73),
    face: DocumentFaceKind.drivingLicenceFront,
    preview: 0.64,
    lead: 0,
    tail: 0,
    edge: DocumentColors.licenceEdge,
  );

  /// A residence permit is drawn as the ID card.
  factory StageDocument.of(DocumentType type) => switch (type) {
    DocumentType.passport => passport,
    DocumentType.identityCard || DocumentType.residencePermit => card,
    DocumentType.drivingLicence => licence,
  };

  /// Lying on the floor, open where it opens.
  final Size size;

  /// The side the camera reads.
  final DocumentFaceKind face;

  /// How large it shows on the drawn phone's camera screen.
  final double preview;

  /// In the camera introduction's scan: when the phone's part starts, and
  /// how long the way back takes after it.
  final double lead;
  final double tail;

  /// The passport opens on its photo page; the ID card is turned over.
  final bool opens;
  final bool turnsOver;

  /// The colour of a card's side.
  final Color edge;

  /// Standing: the closed passport is upright, its spine on the left.
  double get standWidth => opens ? size.height / 2 : size.width;
  double get standHeight => opens ? size.width : size.height;

  /// The booklet is thicker than a card.
  double get thick => opens ? 5 : 2;

  /// A quarter of the open passport's length.
  double get quarter => size.height / 4;

  /// From the drawing's own size to the document's size here.
  double get faceScale => size.width / face.size.width;
}

/// The times of the stage, in ms, as on the canvas.
abstract final class StageTimes {
  /// The phone's part of the camera introduction's scan.
  static const double main = 4400;

  /// How long a document lies still before it is turned or opened.
  static const double rest = 1100;

  /// How long the passport takes to turn, spine across, before it opens.
  static const double passportTurn = 1100;

  /// The moves between pages.
  static const double intoCamera = 800;
  static const double panelBack = 650;
  static const double ringOut = 800;
  static const double ringBack = 550;
}

/// The times of the chip introduction's loop (the canvas's `CHIPT`): at
/// rest beside the device, the document round to the back, the rings, the
/// pretend read, the check held, and back out.
class ChipTimes {
  ChipTimes(ChipStart how) {
    final tap = how == ChipStart.onTap;
    read = tap ? 4600 : 5400;
    ringDuration = tap ? 900 : 1300;
    ringGap = tap ? 350 : 650;
    beamAt = tap ? tapAt + 800 : there;
    start = beamAt + ringDuration + ringGap;
    readUntil = start + read;
    leaveAt = readUntil + held;
    loop = leaveAt + back + 300;
  }

  /// At rest before anything moves; short, so the explanation is seen to
  /// start.
  static const double a = 600;
  static const double rise = 2500;
  static const double held = 1700;
  static const double back = 1600;
  static const double there = a + rise;
  static const double tapAt = there + 2500;

  late final double read;
  late final double ringDuration;
  late final double ringGap;

  /// When the rings go out; when the pretend read starts and ends.
  late final double beamAt;
  late final double start;
  late final double readUntil;

  /// When the document starts to come back out; the whole loop.
  late final double leaveAt;
  late final double loop;
}

/// The drawn tablet: smaller than a real one would be next to these
/// documents, so both stay clear; portrait, as one holds it to read.
class _Device {
  const _Device(
    this.width,
    this.height,
    this.radius,
    this.screenInset,
    this.screenRadius,
    this.previewScale,
    this.hoverHeight,
  );

  static const phone = _Device(96, 198, 20, 4, 16, 1, 170);
  static const tablet = _Device(190, 270, 24, 9, 15, 1.45, 250);

  final double width;
  final double height;
  final double radius;
  final double screenInset;
  final double screenRadius;

  /// How much larger the document shows on its screen than on the phone's.
  final double previewScale;

  /// How high it is held over a card in the camera introduction.
  final double hoverHeight;
}

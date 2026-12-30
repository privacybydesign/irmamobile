part of "document_scan_host.dart";

/// The states of the stage, one page of the sheet's navigator: the camera
/// introduction, the camera, the chip introduction, reading (from Start on
/// the chip introduction: the ring in its large place), and read;
/// [chipOwn] where the chip read shows a layout of its own (NFC off, a
/// failure, the loader after the face check).
enum StagePage {
  intro,
  camera,
  chipIntro,
  reading,
  done,
  chipOwn,

  /// The face check introduction.
  face,

  /// The face check's dark cover, over the sheet while the face service
  /// runs its own screen.
  faceCover,
}

/// The moves between pages that the canvas has.
enum _MoveKind {
  /// The drawn phone's screen lifts off and grows into the camera's panel.
  intoCamera,

  /// The read camera, covered by its dark tile, shrinks back onto the drawn
  /// phone; then everything stands up for the chip.
  outOfCamera,

  /// Start on the chip introduction: the ring on the drawn phone's screen
  /// flies out to its large place, empty, while the stage fades (on an
  /// iPhone behind the system's sheet).
  ringOut,

  /// The reverse, onto the chip introduction's start.
  ringBack,

  /// The check shrinks back onto the drawn phone as the stage returns, and
  /// the document comes out.
  ringDone,

  /// From Done: the document leaves, the device turns to the person who
  /// comes in.
  intoFace,

  /// Start: the view comes back over the shoulder, then the drawn screen
  /// lifts off and grows into the dark cover.
  faceStart,

  /// The cover lifts back onto the drawn screen.
  faceBack,
}

/// The host's own beats, in milliseconds (the scene's are [StageTimes]).
abstract final class _ScanTimes {
  /// The face check's cover is held a moment while the face service puts
  /// up its own screen.
  static const double faceCoverHold = 900;

  /// Done is a moment before the face check may follow.
  static const double doneHold = 400;

  /// The face check's start: the device turns to its start pose, then its
  /// screen grows into the cover.
  static const double faceTurn = 450;
  static const double faceGrow = 800;

  /// Back from the cover to the face check.
  static const double faceBack = 800;

  /// The cross-fade between pages where things stand still.
  static const fade = Duration(milliseconds: 160);

  /// The glow behind the rings while the chip is read.
  static const readingGlow = Duration(milliseconds: 1100);

  /// The camera's panel fading in.
  static const panelIn = Duration(milliseconds: 250);

  /// The words changing: the old ones out, then the new ones in.
  static const words = Duration(milliseconds: 460);

  /// One turn of the spinner round the ring while the read waits for NFC.
  static const spinnerTurn = Duration(milliseconds: 1400);

  /// The ring moving down under the words, or back up.
  static const ringLow = Duration(milliseconds: 460);

  /// The stage keeps drawing this long after the camera's page came, while
  /// its panel settles in.
  static const double panelSettles = 450;

  /// Once the document is read: the drawn one takes its done pose, and the
  /// cover fades over the picture. The stage keeps drawing for
  /// [readSettles], which must outlast [readCoverTo].
  static const double readPose = 300;
  static const double readCoverFrom = 200;
  static const double readCoverTo = 650;
  static const double readSettles = 700;

  /// When the face introduction says where to look, in its loop.
  static const double lookFrom = 500;
  static const double lookTo = 3500;

  /// How long a read may stand still, and the chip not be found, before
  /// the reminder.
  static const readStall = Duration(seconds: 4);
  static const findStall = Duration(seconds: 6);
}

/// The corners of the camera's panel at rest: the drawn panel's and the
/// real camera's, which takes its place.
const double _panelRadius = 26;

/// A move between two pages of the stage: [mix] gives the pose [u] ms into
/// it, which takes [duration].
class _Move {
  _Move(this.kind, this.to, this.duration, this.mix);

  final _MoveKind kind;
  final StagePage to;
  final double duration;
  final StagePose Function(double u) mix;
  double u = 0;
}

/// The camera's panel at rest, in the page's points, and how much larger
/// than on the drawn screen it shows things.
typedef _PanelRest = ({Rect rect, double scale});

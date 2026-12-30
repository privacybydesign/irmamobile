import "dart:async";
import "dart:math" as math;

import "package:flutter/foundation.dart";
import "package:flutter/scheduler.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:mrz_parser/mrz_parser.dart";
import "package:vcmrtd/vcmrtd.dart";

import "../../../models/mrz.dart";
import "../../../providers/ocr_processor_provider.dart";
import "../../../theme/yivi_motion.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/after_frame.dart";
import "../../../util/angle.dart";
import "../../../util/i18n.dart";
import "../../../util/test_detection.dart";
import "../../../widgets/sheet/sheet_actions.dart";
import "../../../widgets/sheet/sheet_layout.dart";
import "../../scanner/util/camera_access.dart";
import "document_flow.dart";
import "document_flow_steps.dart";
import "document_issuance.dart";
import "document_step_scaffold.dart";
import "document_translation_keys.dart";
import "nfc_reading_screen.dart";
import "widgets/document_flow_footer.dart";
import "widgets/document_stage_painter.dart";
import "widgets/document_stage_scene.dart";
import "widgets/mrz_scanner.dart";
import "widgets/scene_motion.dart";
import "widgets/stage_camera_panel.dart";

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

/// The document flow from the camera introduction to the chip
/// introduction as one continuous scene (canvas: Document scan animation,
/// "The whole flow"): one stage that fills the sheet edge to edge, with the
/// words lying over its top and the button over its floor. It is one page
/// of the sheet's navigator, so the scene survives the page changes: the
/// [DocumentFlow]'s steps on the stage ([DocumentStep.onStage]) are its
/// states, and it moves from one to the next instead of being swapped.
///
/// Things we draw may move and turn into each other; the real camera's
/// picture only fades or is covered: it shows once its panel is in place,
/// and is covered by a dark tile before that tile goes back onto the drawn
/// phone.
///
/// Under reduced motion and in integration tests ([motionStill]) nothing
/// runs: each page shows its rest pose and a change of page is a short
/// cross-fade.
class DocumentScanHost extends ConsumerStatefulWidget {
  const DocumentScanHost({
    required this.type,
    required this.onOpenCamera,
    super.key,
  });

  final DocumentType type;

  /// "Open camera" on the camera introduction.
  final VoidCallback onOpenCamera;

  @override
  ConsumerState<DocumentScanHost> createState() => DocumentScanHostState();
}

class DocumentScanHostState extends ConsumerState<DocumentScanHost>
    with TickerProviderStateMixin {
  /// How far the picture runs on under the sheet's bar and under its
  /// buttons, beyond this page.
  static const double _overTop = 64;
  static const double _overBottom = 112;

  static const double _panelBack = StageTimes.panelBack;

  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  /// Repaints the stage and the panel without rebuilding the page.
  final _frame = ValueNotifier<int>(0);

  /// The page shown, the time on it (ms), the move to the next one, and the
  /// float's clock.
  StagePage page = StagePage.intro;
  double _tp = 0;
  _Move? _move;
  double _now = 0;

  /// A cross-fade between pages where things stand still (0: out).
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: _ScanTimes.fade,
    value: 1,
  );
  StagePage? _fadingTo;

  /// How much of the stage shows ([_stageShown]), kept where the stage's
  /// fade reads it: it repaints, it rebuilds nothing (a rebuild inside the
  /// page's layout builder would lay the whole page out again each frame).
  late final AnimationController _shown = AnimationController(
    vsync: this,
    value: 1,
  );

  bool _still = false;

  /// How far the ring on an iPhone is down under the words (1), from its
  /// place above the system's sheet (0): see [_ringLowered].
  late final AnimationController _ringLow = AnimationController(
    vsync: this,
    duration: _ScanTimes.ringLow,
  )..addListener(() => _frame.value++);

  /// The spinner's turn while the read waits for NFC: once round in 1.4 s.
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: _ScanTimes.spinnerTurn,
  )..addListener(() => _frame.value++);

  /// The words' room at the top of the page, as the last layout had it.
  double _wordsRoom = 0;

  StageScene? _scene;
  _PanelRest? _panelRest;

  /// What the camera sees, and when it read the document (ms on the page;
  /// -1 not yet).
  MrzLook _look = MrzLook.looking;
  double _readAt = -1;

  /// The words' room at the top of the picture, as measured: it only grows,
  /// so the views do not jump back and forth.
  double _wordsHeight = 0;
  final _wordsKey = GlobalKey();

  late final (MrzParser, ScannedMrz Function(MrzResult)) _reader =
      DocumentFlowSteps.mrzReader(widget.type);

  StageDevice get _device =>
      useFormSheet(context) ? StageDevice.tablet : StageDevice.phone;

  /// An iPhone reads after a tap on Start; Android and tablets (an iPad
  /// has no NFC) by themselves.
  ChipStart get _start =>
      _device == StageDevice.phone &&
          defaultTargetPlatform != TargetPlatform.android
      ? ChipStart.onTap
      : ChipStart.atOnce;

  DocumentFlow get _flow =>
      ref.read(documentFlowProvider(widget.type).notifier);

  /// The chip read on the stage, if the flow is that far.
  static ChipRead? _chipRead(DocumentFlowState flow) =>
      flow.stack.lastWhere((s) => s.onStage).chipRead;

  /// The page of the flow's step on the stage, and for the chip where its
  /// read is ([chip]).
  StagePage _pageOf(DocumentFlowState flow, NfcChipState? chip) =>
      switch (flow.stack.lastWhere((s) => s.onStage)) {
        ChipIntroStep() => StagePage.chipIntro,
        CaptureStep() => StagePage.camera,
        FaceIntroStep() => StagePage.face,
        ChipStep() || PreparingStep() => switch (chip) {
          // From Start on the chip introduction the read starts at once
          // (on an iPhone the system's sheet comes up): the ring is out.
          null ||
          NfcChipState.waiting ||
          NfcChipState.listening ||
          NfcChipState.reading ||
          // An interrupted read keeps the ring and its progress.
          NfcChipState.reconnecting ||
          NfcChipState.sessionEnded ||
          NfcChipState.waitingForNfc => StagePage.reading,
          NfcChipState.done => StagePage.done,
          // The system's sheet cancelled: back to the chip introduction
          // (the flow steps back, see [build]).
          NfcChipState.cancelled =>
            _start == ChipStart.onTap ? StagePage.chipIntro : StagePage.chipOwn,
          NfcChipState.other => StagePage.chipOwn,
        },
        _ => StagePage.intro,
      };

  /// The read's own state, its progress, and the step the flow was on.
  NfcChipState? _chip;
  double _progress = 0;
  DocumentStep? _lastTop;

  /// The chip's reader for each read, kept as the page rebuilds.
  final _chipKeys = <int, GlobalKey<NfcReadingScreenState>>{};

  /// The reminder under the ring: shown when the read stalls.
  bool _remind = false;
  Timer? _remindTimer;
  Object? _remindFor;

  @override
  void initState() {
    super.initState();
    final flow = ref.read(documentFlowProvider(widget.type));
    _lastTop = flow.top;
    page = _chipRead(flow) == null ? _pageOf(flow, null) : StagePage.reading;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = motionStill(context);
    _sync();
  }

  @override
  void dispose() {
    _remindTimer?.cancel();
    _ticker.dispose();
    _fade.dispose();
    _shown.dispose();
    _ringLow.dispose();
    _spin.dispose();
    _frame.dispose();
    super.dispose();
  }

  /// Runs the clock while something moves.
  void _sync() {
    final run = !_still && (_move != null || _moving);
    if (run && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    } else if (!run && _ticker.isActive) {
      _ticker.stop();
    }
  }

  /// The loops of the two introductions run on; the camera's panel settles
  /// in and covers itself once read.
  bool get _moving => switch (page) {
    StagePage.intro || StagePage.chipIntro || StagePage.done => true,
    StagePage.camera =>
      _tp < _ScanTimes.panelSettles ||
          (_readAt >= 0 && _tp - _readAt < _ScanTimes.readSettles),
    StagePage.face => true,
    // Held a moment while the face service puts up its own screen.
    StagePage.faceCover => _tp < _ScanTimes.faceCoverHold,
    StagePage.reading || StagePage.chipOwn => false,
  };

  void _tick(Duration elapsed) {
    final dt = math.min(100.0, (elapsed - _last).inMicroseconds / 1000);
    _last = elapsed;
    _now += dt;
    final move = _move;
    if (move != null) {
      if (!_sheetHolds(move, dt)) move.u += dt;
      if (move.u >= move.duration) {
        setState(() => _enter(move.to));
        // The cover is complete: the face check itself starts.
        if (move.kind == _MoveKind.faceStart) _flow.answerFace(true);
      } else if (_hidesCamera != _panelOut() >= 0 ||
          _hidesRing != _ringOut() >= 0 ||
          _hidesSelfie != _faceCover() >= 0 ||
          _buttonsHeld != _wayOnHeld) {
        // The tile or the ring is back on the drawn phone: the drawing takes
        // over.
        setState(() {});
      }
    } else {
      _tp += dt;
      // Done is a moment, not a stop: then on to the face check, if that
      // came while the document was still coming out.
      if (page == StagePage.done && _faceWaits && _tp >= _ScanTimes.doneHold) {
        _go(StagePage.face);
      }
      // The cover has had its moment: what the stage shows now (the
      // loader) comes through.
      if (page == StagePage.faceCover && _tp >= _ScanTimes.faceCoverHold) {
        setState(() {});
      }
    }
    _frame.value++;
    _showStage();
    _sayWords();
    _sync();
  }

  /// How long the large check has waited for the system's reader sheet, and
  /// how long the app has been active again since.
  double _sheetWait = 0;
  double _sheetGone = 0;

  /// Whether the large check stays where it is this frame. An iPhone's
  /// reader sheet lies over the stage after the read and resigns the app
  /// active while it does: the check only goes back into the drawn phone a
  /// moment after the app is active again, so the move is seen. Never
  /// longer than four seconds.
  bool _sheetHolds(_Move move, double dt) {
    if (move.kind != _MoveKind.ringDone || move.u > 0) return false;
    if (defaultTargetPlatform != TargetPlatform.iOS) return false;
    final state = WidgetsBinding.instance.lifecycleState;
    final active = state == null || state == AppLifecycleState.resumed;
    _sheetWait += dt;
    _sheetGone = active ? _sheetGone + dt : 0;
    return _sheetGone < 120 && _sheetWait < 4000;
  }

  void _showStage() {
    if (_scene == null) return;
    final shown = _stageShown();
    if (_shown.value != shown) _shown.value = shown;
  }

  /// The face check asked for while Done was still moving.
  bool _faceWaits = false;

  void _enter(StagePage to) {
    page = to;
    _tp = 0;
    _move = null;
    // Where nothing runs, the pictures only repaint when told.
    _frame.value++;
    _readAt = -1;
    _look = MrzLook.looking;
  }

  /// To [to] from where things are: a move where the canvas has one, a
  /// short cross-fade otherwise and where things stand still.
  void _go(StagePage to) {
    final scene = _scene;
    if (to == StagePage.face &&
        !_still &&
        (_move?.kind == _MoveKind.ringDone ||
            (page == StagePage.done && _tp < _ScanTimes.doneHold))) {
      _faceWaits = true;
      return;
    }
    if (to != StagePage.face) _faceWaits = false;
    if (scene == null || _still || _move != null) {
      _jump(to);
      return;
    }
    if (to == StagePage.face && page == StagePage.done) {
      _faceWaits = false;
      final from = pose();
      _move = _Move(
        _MoveKind.intoFace,
        to,
        StageScene.faceIn,
        (u) => scene.intoFace(from, u / StageScene.faceIn),
      );
      setState(() {});
      _sync();
      return;
    }
    if (to == StagePage.face && page == StagePage.faceCover) {
      final start = scene.faceStart;
      _move = _Move(_MoveKind.faceBack, to, _ScanTimes.faceBack, (_) => start);
      setState(() {});
      _sync();
      return;
    }
    if (page == StagePage.intro && to == StagePage.camera) {
      final from = pose();
      _move = _Move(
        _MoveKind.intoCamera,
        to,
        StageTimes.intoCamera,
        (u) => scene.intoCamera(from, u / StageTimes.intoCamera),
      );
    } else if (page == StagePage.camera && to == StagePage.chipIntro) {
      _move = _Move(
        _MoveKind.outOfCamera,
        to,
        _panelBack + scene.riseDuration,
        (u) => u < _panelBack ? scene.layDone : scene.rise(u - _panelBack),
      );
    } else if (page == StagePage.chipIntro && to == StagePage.reading) {
      // Wherever the loop is, the ring arrives empty, with the waves.
      final from = pose();
      const d = StageTimes.ringOut;
      _move = _Move(_MoveKind.ringOut, to, d, (u) {
        final e = 1 - seg(u, 0, 0.6 * d);
        return from.copyWith({
          Pose.p: from[Pose.p] * e,
          Pose.ok: from[Pose.ok] * e,
          Pose.rd: from[Pose.rd] * (1 - seg(u, 0, 0.5 * d)),
          Pose.light: from[Pose.light] * (1 - seg(u, 0, d)),
          Pose.pulse: -1,
        });
      });
    } else if (page == StagePage.reading && to == StagePage.chipIntro) {
      final start = scene.chipAt(0);
      _move = _Move(_MoveKind.ringBack, to, StageTimes.ringOut, (_) => start);
    } else if (page == StagePage.reading && to == StagePage.done) {
      final read = scene.readyAt(1, read: true);
      const back = StageTimes.ringBack;
      _sheetWait = 0;
      _sheetGone = 0;
      _move = _Move(
        _MoveKind.ringDone,
        to,
        back + ChipTimes.back,
        (u) => u < back ? read : scene.comeOut(read, u - back),
      );
    } else {
      _jump(to);
      return;
    }
    setState(() {});
    _sync();
  }

  /// To [to] without a move: a short cross-fade.
  void _jump(StagePage to) {
    _fadingTo = to;
    _fade.reverse().whenComplete(() {
      if (!mounted || _fadingTo != to) return;
      _fadingTo = null;
      setState(() => _enter(to));
      _sync();
      _fade.forward();
    });
  }

  /// What the stage shows now.
  StagePose pose() {
    final scene = _scene!;
    final move = _move;
    if (move != null) return move.mix(move.u);
    return switch (page) {
      StagePage.intro => _still ? scene.layRead : scene.intro(_tp),
      StagePage.camera =>
        _readAt < 0
            ? scene.layFramed
            : StagePose.lerp(
                scene.layFramed,
                scene.layDone,
                _still
                    ? 1
                    : seg(_tp - _readAt, 0, _ScanTimes.readPose, easeOut),
              ),
      StagePage.chipIntro => _still ? scene.chipStill : scene.chipAt(_tp),
      StagePage.reading => scene.readyAt(_progress, reading: _reads),
      StagePage.done => scene.done,
      StagePage.chipOwn => scene.ready,
      StagePage.face => _still ? scene.faceStill : scene.faceAt(_tp),
      StagePage.faceCover => scene.faceStart,
    };
  }

  /// How much of the stage shows (it sinks and fades while the camera is
  /// out).
  double _stageShown() {
    final move = _move;
    if (move != null) {
      final u = move.u;
      return switch (move.kind) {
        _MoveKind.intoCamera => 1 - seg(u, 180, 620),
        _MoveKind.outOfCamera => u < _panelBack ? seg(u, 120, 600) : 1,
        _MoveKind.ringOut => 1 - seg(u, 60, 560),
        _MoveKind.ringBack => seg(u, 240, StageTimes.ringOut),
        _MoveKind.ringDone => seg(u, 0, 450),
        _MoveKind.intoFace => 1,
        _MoveKind.faceStart =>
          u < _ScanTimes.faceTurn
              ? 1
              : 1 - seg(u - _ScanTimes.faceTurn, 160, 600),
        _MoveKind.faceBack => seg(u, 200, 640),
      };
    }
    return switch (page) {
      StagePage.intro ||
      StagePage.chipIntro ||
      StagePage.done ||
      StagePage.face => 1,
      _ => 0,
    };
  }

  /// How far the ring is from the drawn screen (0) to its large place (1);
  /// -1 when it is not out.
  double _ringOut() {
    final move = _move;
    if (move != null) {
      final u = move.u;
      return switch (move.kind) {
        _MoveKind.ringOut => seg(u, 0, StageTimes.ringOut),
        _MoveKind.ringBack => 1 - seg(u, 0, StageTimes.ringOut),
        _MoveKind.ringDone =>
          u < StageTimes.ringBack ? 1 - seg(u, 0, StageTimes.ringBack) : -1,
        _ => -1,
      };
    }
    return page == StagePage.reading ? 1 : -1;
  }

  /// The chip is being read: on an iPhone from when the system's sheet is
  /// up (only the ring on the page); elsewhere once the chip answers,
  /// waiting for it until then (the ring's waves, "Hold it in place").
  bool get _reads =>
      _chip == NfcChipState.reading ||
      _interrupted ||
      (_chip == NfcChipState.listening && _start == ChipStart.onTap);

  /// The read is interrupted but keeps its progress: the connection dropped,
  /// or (iOS) the system ended the NFC session or keeps NFC for a moment.
  bool get _interrupted =>
      _chip == NfcChipState.reconnecting ||
      _chip == NfcChipState.sessionEnded ||
      _chip == NfcChipState.waitingForNfc;

  bool _hidesCamera = false;
  bool _hidesRing = false;
  bool _hidesSelfie = false;

  /// Start on the face check introduction: the view comes back over the
  /// shoulder, the drawn screen lifts off and grows into a dark cover over
  /// the sheet, and then the face check starts (the face service's own
  /// screen).
  void _startFace() {
    final scene = _scene;
    if (scene == null || _move != null || _fadingTo != null) return;
    if (_still) {
      setState(() => _enter(StagePage.faceCover));
      _flow.answerFace(true);
      return;
    }
    final from = pose(), start = scene.faceStart;
    _move = _Move(
      _MoveKind.faceStart,
      StagePage.faceCover,
      _ScanTimes.faceTurn + _ScanTimes.faceGrow,
      (u) => u < _ScanTimes.faceTurn
          ? StagePose.lerp(from, start, easeInOut(u / _ScanTimes.faceTurn))
          : start,
    );
    setState(() {});
    _sync();
  }

  /// How far the drawn screen has grown into the dark cover (0 on the
  /// device, 1 over the sheet); -1 when it is not out.
  double _faceCover() {
    final move = _move;
    if (move != null) {
      final u = move.u;
      return switch (move.kind) {
        _MoveKind.faceStart =>
          u < _ScanTimes.faceTurn
              ? -1
              : seg(u - _ScanTimes.faceTurn, 80, _ScanTimes.faceGrow),
        _MoveKind.faceBack => 1 - seg(u, 0, _ScanTimes.faceBack),
        _ => -1,
      };
    }
    return page == StagePage.faceCover ? 1 : -1;
  }

  /// The cover now: the drawn screen carried from its place and slant on
  /// the turned device to the whole sheet. Its picture of the person fades
  /// out in the last part, so what the face service shows next is never
  /// mixed with our drawing.
  StageCover? _cover() {
    final fk = _faceCover();
    final scene = _scene;
    if (fk < 0 || scene == null) return null;
    double mx(double a, double b) => a + (b - a) * fk;
    const k = StageScene.unitsPerPoint;
    final p = pose();
    final c = scene.faceScreenAt(p);
    final s0 = c.zoom / k;
    final inset = scene.screenInset;
    final whole = Rect.fromLTRB(
      0,
      -_overTop,
      _size.width,
      _size.height + _overBottom,
    );
    final move = _move;
    final u = move?.u ?? 0;
    return StageCover(
      middle: Offset.lerp(
        c.middle / k - const Offset(0, _overTop),
        whole.center,
        fk,
      )!,
      size: Size(
        mx((scene.deviceWidth - 2 * inset) * s0, whole.width),
        mx((scene.deviceHeight - 2 * inset) * s0, whole.height),
      ),
      radius: mx(scene.screenRadius * s0, 0),
      ex: Offset.lerp(c.ex, const Offset(1, 0), fk)!,
      ey: Offset.lerp(c.ey, const Offset(0, 1), fk)!,
      picture: switch (move?.kind) {
        _MoveKind.faceStart =>
          1 - seg(u - _ScanTimes.faceTurn, 500, _ScanTimes.faceGrow),
        _MoveKind.faceBack => seg(u, 0, 300),
        _ => 0,
      },
      shift: 0.92 * clamp01((90 - p[Pose.pry]) / 76),
    );
  }

  /// After the camera the button waits for the scene to stand up.
  bool get _wayOnHeld {
    final move = _move;
    final scene = _scene;
    return move != null &&
        scene != null &&
        ((move.kind == _MoveKind.outOfCamera &&
                move.u < _panelBack + 0.75 * scene.riseDuration) ||
            (move.kind == _MoveKind.intoFace &&
                move.u < 0.7 * StageScene.faceIn));
  }

  bool _buttonsHeld = false;

  /// The large ring's place in a page of [size]: on an iPhone between the
  /// words and the system's sheet, elsewhere in the middle.
  ({Offset middle, double diameter}) _ringRest(Size size) => _split
      ? (
          middle: Offset(_endIn(size).center.dx, size.height * 0.49),
          diameter: <double>[
            240,
            _endIn(size).width * 0.8,
            size.height * 0.62,
          ].reduce(math.min),
        )
      // On an iPhone large and high: right under the words, above the
      // system's sheet; with the sheet gone and a title and a line over
      // it, down under those.
      : _start == ChipStart.onTap
      ? _iPhoneRing(size)
      : (
          middle: Offset(size.width / 2, math.min(336, size.height * 0.56)),
          diameter: 240,
        );
  Size _size = Size.zero;

  /// The ring on an iPhone: its place above the system's sheet, moved down
  /// under the words as far as [_ringLow] is.
  ({Offset middle, double diameter}) _iPhoneRing(Size size) {
    const diameter = 256.0;
    const high = 204.0;
    final low = math.max(
      high,
      math.min(
        _wordsRoom + YiviSpace.x16 + diameter / 2,
        size.height - YiviSpace.x16 - diameter / 2,
      ),
    );
    final t = Curves.easeInOut.transform(_ringLow.value);
    return (
      middle: Offset(size.width / 2, high + (low - high) * t),
      diameter: diameter,
    );
  }

  /// On an iPhone the system's sheet is gone while the read is interrupted
  /// and a title and a line ask to read on, or to wait: the ring goes down
  /// under them.
  bool get _ringLowered =>
      _start == ChipStart.onTap &&
      (_chip == NfcChipState.sessionEnded ||
          _chip == NfcChipState.waitingForNfc);

  void _moveRing() {
    // The ring reads the read's state as it paints: paint it again when that
    // changes, also when nothing moves.
    if (_chip != _ringChip) {
      _ringChip = _chip;
      _frame.value++;
    }
    // Waiting for NFC: the spinner turns round the ring (it stands still
    // with reduced motion).
    if (_chip == NfcChipState.waitingForNfc) {
      if (!_still && !_spin.isAnimating) _spin.repeat();
      if (_still) _spin.stop();
    } else if (_spin.isAnimating || _spin.value != 0) {
      _spin
        ..stop()
        ..value = 0;
    }
    final to = _ringLowered ? 1.0 : 0.0;
    if (_ringLow.value == to || _ringLow.isAnimating && _ringLowTo == to) {
      return;
    }
    _ringLowTo = to;
    if (_still) {
      _ringLow.value = to;
    } else {
      _ringLow.animateTo(to);
    }
  }

  double? _ringLowTo;
  NfcChipState? _ringChip;

  /// Where the sheet has two columns ([useSheetColumns]): the words and the
  /// button in the start column, the picture's views fitted to the end
  /// column, measured once laid out.
  bool _split = false;
  Rect? _endColumn;
  final _endKey = GlobalKey();

  /// The end column in a page of [size]: as measured, or as [SheetSplit]
  /// lays it out until then.
  Rect _endIn(Size size) {
    final measured = _endColumn;
    if (measured != null) return measured;
    final width = math.min(size.width, sidewaysMaxWidth);
    final column = (width - sidewaysColumnGap) / 2;
    final left = (size.width - width) / 2 + column + sidewaysColumnGap;
    return Rect.fromLTWH(
      left,
      YiviSpace.x12,
      column,
      size.height - YiviSpace.x12,
    );
  }

  void _measureEnd() {
    final box = _endKey.currentContext?.findRenderObject() as RenderBox?;
    final host = context.findRenderObject() as RenderBox?;
    if (box == null || host == null || !box.hasSize || !mounted) return;
    final rect = box.localToGlobal(Offset.zero, ancestor: host) & box.size;
    if (rect != _endColumn) setState(() => _endColumn = rect);
  }

  /// The ring now: carried from the drawn screen to its large place, the
  /// same ring all the way.
  StageRing? _ring() {
    final rk = _ringOut();
    final scene = _scene;
    if (rk < 0 || scene == null) return null;
    double mx(double a, double b) => a + (b - a) * rk;
    const k = StageScene.unitsPerPoint;
    final p = pose();
    final float = _still ? 0.0 : floatAt(_now, p[Pose.flt]);
    final c = scene.ringAt(p, float);
    final rest = _ringRest(_size);
    final d0 = c.diameter / k;
    final ok = clamp01(p[Pose.ok]);
    var (:waves, :percent) = ringFill(p);
    if (_move?.kind == _MoveKind.ringOut) {
      // Emptying on the way: one after the other, never on top.
      final rd = p[Pose.rd];
      percent = clamp01(math.min(2 * rd - 1, 1 - ok * 2));
      waves = clamp01(1 - 2 * math.max(rd, ok));
    }
    // Off the drawn screen as far as that faces the viewer: seen from the
    // side (Start pressed while the loop looks at the device edge-on) the
    // ring does not come out of the edge, but grows in at its place.
    final from = _move?.kind == _MoveKind.ringOut ? _facing(p) : 1.0;
    final startMiddle = Offset.lerp(
      rest.middle,
      c.middle / k - const Offset(0, _overTop),
      from,
    )!;
    final startDiameter =
        rest.diameter * 0.86 + (d0 - rest.diameter * 0.86) * from;
    return StageRing(
      middle: Offset.lerp(startMiddle, rest.middle, rk)!,
      diameter: startDiameter * math.pow(rest.diameter / startDiameter, rk),
      opacity: 1 - (1 - from) * (1 - clamp01(rk / 0.6)),
      stroke: mx(3.5, 2.5),
      fontSize: mx(11, 8.4),
      progress: clamp01(p[Pose.p]),
      done: ok,
      waves: waves,
      percent: percent,
      spin: _chip == NfcChipState.waitingForNfc ? 1 : 0,
      turn: _spin.value,
    );
  }

  /// How much the drawn screen at [p] faces the viewer: 1 straight on, 0
  /// from 60° to the side and beyond.
  static double _facing(StagePose p) =>
      clamp01((math.cos(radians(p[Pose.yaw])) - 0.5) / 0.35);

  /// How far the camera's picture is from the drawn screen (0) to its
  /// panel (1); -1 when it is not out.
  double _panelOut() {
    final move = _move;
    if (move != null) {
      final u = move.u;
      return switch (move.kind) {
        _MoveKind.intoCamera => seg(u, 100, 800),
        _MoveKind.outOfCamera =>
          u < _panelBack ? 1 - seg(u, 0, _panelBack) : -1,
        _ => -1,
      };
    }
    return page == StagePage.camera ? 1 : -1;
  }

  /// The camera's panel now: carried from the drawn screen's place and
  /// slant to its own, one rectangle all the way.
  StagePanel? _panel() {
    final pk = _panelOut();
    final scene = _scene;
    final rest = _panelRest;
    if (pk < 0 || scene == null || rest == null) return null;
    double mx(double a, double b) => a + (b - a) * pk;
    final p = pose();
    final c = scene.screenAt(p);
    const k = StageScene.unitsPerPoint;
    final s0 = c.zoom / k;
    final s = s0 * math.pow(rest.scale / s0, pk);
    final inset = scene.screenInset;
    final doc = scene.document;
    final move = _move;
    final u = move?.u ?? 0;
    final framed = clamp01(p[Pose.framed]);
    final ms = 1.25 - 0.25 * framed;
    final read = _readAt >= 0;
    return StagePanel(
      middle: Offset.lerp(
        c.middle / k - const Offset(0, _overTop),
        rest.rect.center,
        pk,
      )!,
      size: Size(
        mx((scene.deviceWidth - 2 * inset) * s0, rest.rect.width),
        mx((scene.deviceHeight - 2 * inset) * s0, rest.rect.height),
      ),
      radius: mx(scene.screenRadius * s0, _panelRadius),
      ex: Offset.lerp(c.ex, const Offset(1, 0), pk)!,
      ey: Offset.lerp(c.ey, const Offset(0, 1), pk)!,
      opacity: mx(clamp01(p[Pose.pa]), 1),
      scale: s,
      // The drawn document fades out of the picture on the way: the panel
      // arrives showing only what the real camera sees.
      preview: move?.kind == _MoveKind.intoCamera ? 1 - seg(u, 150, 600) : 0,
      previewAt: Offset(p[Pose.pvx], p[Pose.pvy]) * s,
      previewScale: scene.previewScale * doc.faceScale * s,
      face: doc.face,
      framed: framed,
      read: clamp01(p[Pose.okc]),
      check: clamp01(p[Pose.chk]),
      marks: Size(
        (doc.size.width * scene.previewScale + 10) * s * ms,
        (doc.size.height * scene.previewScale + 10) * s * ms,
      ),
      markWidth: mx(2 * s0, 4),
      markRadius: mx(3 * s0, 14),
      dim: switch (move?.kind) {
        _MoveKind.outOfCamera => 1 - seg(u, 0, 250),
        null => _still ? 1 : seg(_tp, 0, 400),
        _ => 0,
      },
      cover: switch (move?.kind) {
        _MoveKind.outOfCamera => math.min(1, pk * 2.5),
        null =>
          read
              ? (_still
                    ? 1
                    : seg(
                        _tp - _readAt,
                        _ScanTimes.readCoverFrom,
                        _ScanTimes.readCoverTo,
                      ))
              : 0,
        _ => 0,
      },
    );
  }

  /// The camera's panel at rest in a page of [size], under words that
  /// reach down to [top].
  _PanelRest _panelFor(Size size, double top) {
    final scene = _scene!;
    final doc = scene.document;
    final pw = doc.size.width * scene.previewScale + 10;
    final ph = doc.size.height * scene.previewScale + 10;
    if (_split) {
      // In the middle of the end column.
      final end = _endIn(size);
      final width = math.min(400.0, end.width);
      final height = math.max(
        120.0,
        math.min(doc.opens ? 500.0 : 340.0, size.height - 32),
      );
      return (
        rect: Rect.fromCenter(
          center: Offset(end.center.dx, (size.height - 16) / 2 + 8),
          width: width,
          height: height,
        ),
        scale: math.min((width - 40) / pw, (height - 70) / ph),
      );
    }
    final width = size.width - 32;
    final height = math.max(
      120.0,
      math.min(
        doc.opens ? 569.0 : 340.0,
        // Room for "Enter manually" under it where it is not in the
        // page's bottom bar.
        size.height -
            top -
            (SheetSlotAction.atBottom(context) ? YiviSpace.x8 : 56),
      ),
    );
    return (
      rect: Rect.fromLTWH(16, top, width, height),
      scale: math.min((width - 28) / pw, (height - 70) / ph),
    );
  }

  void _onLook(MrzLook look) {
    if (!mounted || page != StagePage.camera || _move != null) return;
    setState(() {
      _look = look;
      if (look == MrzLook.found && _readAt < 0) _readAt = _tp;
    });
    _frame.value++;
    _sync();
  }

  String get _doc => widget.type.keySegment;

  /// The document's name and the device's, in the words.
  String get _name => context.tr(widget.type.nameKey);
  String get _deviceWord =>
      context.tr("document_flow.stage.device.${_device.name}");

  /// [painter] over the whole stage, repainted each frame: on its own
  /// layer, so the words and the buttons are not.
  static Widget _paintLayer(CustomPainter painter) => Positioned.fill(
    child: RepaintBoundary(
      child: IgnorePointer(child: CustomPaint(painter: painter)),
    ),
  );

  /// The camera's title and line while it [look]s.
  (String, String) _cameraWords(MrzLook look) {
    const k = "document_flow.stage.camera";
    // The code of a card is on its back: the words keep saying so,
    // as people hold up the front.
    final back =
        widget.type == DocumentType.identityCard ||
        widget.type == DocumentType.residencePermit;
    final lines = context.tr(back ? "$k.lines_back" : "$k.lines");
    final aim = back
        ? context.tr("$k.aim_back")
        : context.tr("$k.aim", {"document": _name});
    return switch (look) {
      MrzLook.steady => (context.tr("$k.steady"), lines),
      MrzLook.glare => (aim, context.tr("mrz_scanner.glare_hint")),
      _ => (aim, lines),
    };
  }

  /// The camera's panel goes under the tallest of its words in a page
  /// [width] wide: at least a title of one line and a line of two.
  double _panelTop(double width, TextScaler text, YiviPalette palette) {
    final key = (width, text, palette, Localizations.localeOf(context));
    final kept = _panelTopFor;
    if (kept != null && kept.$1 == key) return kept.$2;
    final top = _measurePanelTop(width, text, palette);
    _panelTopFor = (key, top);
    return top;
  }

  (Object, double)? _panelTopFor;

  double _measurePanelTop(double width, TextScaler text, YiviPalette palette) {
    double tall(String words, TextStyle style, double inset) => (TextPainter(
      text: TextSpan(
        text: words,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textAlign: TextAlign.center,
      textDirection: Directionality.of(context),
      textScaler: text,
    )..layout(maxWidth: math.max(0, width - inset))).height;
    var top = _Words.heightOf(text, titleLines: 1);
    for (final look in MrzLook.values) {
      final (title, body) = _cameraWords(look);
      top = math.max(
        top,
        _Words.titleTop +
            tall(title, palette.titleStep.copyWith(color: palette.text), 52) +
            _Words.gap +
            tall(body, palette.lead, 60),
      );
    }
    return top + 16;
  }

  /// The title and the line under it, in step with the picture.
  (String, String) _wordsFor(StageScene scene) {
    final to = _move?.to ?? page;
    final device = _deviceWord;
    final name = _name;
    const k = "document_flow.stage";
    switch (to) {
      case StagePage.intro:
        return (
          context.tr("$k.intro.$_doc.title"),
          context.tr("$k.intro.$_doc.body"),
        );
      case StagePage.camera:
        if (_readAt >= 0 && _move == null) {
          return (context.tr("$k.camera.read"), "");
        }
        return _cameraWords(_look);
      case StagePage.chipIntro:
        final t = scene.chip;
        final ms = _move != null || _still ? 0.0 : _tp % t.loop;
        final keep = context.tr("$k.chip.keep", {"document": name});
        if (scene.tapToStart && ms >= ChipTimes.tapAt - 500 && ms < t.start) {
          return (context.tr("$k.chip.tap_title"), keep);
        }
        if (!scene.tapToStart && ms >= ChipTimes.there && ms < t.start) {
          return (context.tr("$k.chip.auto_title"), keep);
        }
        if (ms >= t.start && ms < t.leaveAt) {
          return (
            context.tr("$k.chip.hold_title"),
            context.tr("$k.chip.hold_body"),
          );
        }
        final where = context.tr(
          scene.tapToStart ? "$k.chip.where_top" : "$k.chip.where_middle",
        );
        return (
          context.tr("$k.chip.$_doc.title", {"device": device}),
          widget.type == DocumentType.passport
              ? "$where ${context.tr("$k.chip.closed")}"
              : where,
        );
      // iOS ended the session: read on from where it was.
      case StagePage.reading when _chip == NfcChipState.sessionEnded:
        return (
          context.tr("document_flow.nfc.session_ended_title", {
            "document": name,
            "device": device,
          }),
          context.tr("document_flow.nfc.session_ended_body"),
        );
      case StagePage.reading when _chip == NfcChipState.waitingForNfc:
        return (
          context.tr("document_flow.nfc.waiting_nfc_title"),
          context.tr("document_flow.nfc.waiting_nfc_body", {
            "document": name,
            "device": device,
          }),
        );
      case StagePage.reading when !_reads && !scene.tapToStart:
        return (
          context.tr("$k.ready.auto_title"),
          context.tr("$k.ready.auto_body"),
        );
      case StagePage.reading:
        // While it reads, only the ring is on the page; on an iPhone the
        // reminder (or, after the connection dropped, the request to hold
        // the document back) stands here, above the system's sheet.
        if (!scene.tapToStart) return ("", "");
        if (_chip == NfcChipState.reconnecting) {
          return ("", _reposition(name));
        }
        return ("", _remind ? _reminder(name, device) : "");
      case StagePage.done:
        return (
          context.tr("$k.done.title"),
          context.tr("$k.done.body", {"document": name}),
        );
      case StagePage.face:
        final ms = _move != null || _still ? 0.0 : _tp % StageScene.faceLoop;
        if (ms >= _ScanTimes.lookFrom && ms < _ScanTimes.lookTo) {
          return (
            context.tr("$k.face.look_title", {"device": device}),
            context.tr("$k.face.look_body"),
          );
        }
        return (
          context.tr("face_verification.intro.head"),
          context.tr("$k.face.body", {"document": name}),
        );
      case StagePage.chipOwn || StagePage.faceCover:
        return ("", "");
    }
  }

  /// Starts the wait for a stalled read: a reminder once the read has not
  /// moved for [_ScanTimes.readStall], or the chip has not been found for
  /// [_ScanTimes.findStall].
  void _watchStall() {
    final key = switch (_chip) {
      NfcChipState.reading => (true, _progress),
      NfcChipState.listening => (false, 0.0),
      _ => null,
    };
    if (key == _remindFor) return;
    _remindFor = key;
    _remindTimer?.cancel();
    _remind = false;
    if (key == null) return;
    _remindTimer = Timer(
      key.$1 ? _ScanTimes.readStall : _ScanTimes.findStall,
      () {
        if (mounted) setState(() => _remind = true);
      },
    );
  }

  String _reminder(String name, String device) => context.tr(
    "document_flow.stage.reminder",
    {"document": name, "device": device},
  );

  String _reposition(String name) =>
      context.tr(nfcRepositionKey, {"document": name});

  (String, String)? _words;

  void _sayWords() {
    final scene = _scene;
    if (scene == null || !mounted) return;
    final words = _wordsFor(scene);
    if (words != _words) setState(() => _words = words);
  }

  /// The image description of the picture on the two introductions; the
  /// camera's own picture has none.
  String? _imageLabel() {
    const k = "document_flow.stage";
    return switch (page) {
      StagePage.intro => context.tr("$k.intro.$_doc.image_alt"),
      StagePage.camera => null,
      StagePage.chipIntro => context.tr("$k.chip.image_alt", {
        "document": _name,
        "device": _deviceWord,
      }),
      StagePage.face => context.tr("$k.face.image_alt", {
        "document": _name,
        "device": _deviceWord,
      }),
      _ => null,
    };
  }

  /// The buttons of each page: the way on; on the camera only "Enter
  /// manually", where it was (the camera moves on by itself).
  List<DocumentFlowButton> _buttons() {
    final hasCamera = ref.read(ocrProcessorProvider) != null;
    // A press while things move is let go (the button keeps its look).
    VoidCallback idle(VoidCallback action) => () {
      if (_move == null && _fadingTo == null) action();
    };
    // Cancel while the chip is read: back to the chip introduction.
    final cancel = DocumentFlowButton(
      key: const Key("document_flow_nfc_cancel"),
      labelKey: "document_flow.cancel",
      style: DocumentFlowButtonStyle.secondary,
      onPressed: () => _onRead(
        (read) => ref.read(documentIssuanceProvider(read).notifier).cancel(),
      ),
    );
    return switch (_move?.to ?? page) {
      StagePage.intro => [
        DocumentFlowButton(
          key: DocumentFlowButton.primaryKey,
          // Without a camera the details are typed in.
          labelKey: hasCamera
              ? "document_flow.stage.open_camera"
              : "document_flow.start",
          onPressed: idle(widget.onOpenCamera),
        ),
      ],
      // Read: "Enter manually" goes.
      StagePage.camera when _readAt >= 0 => [],
      // Back from the camera, the way on comes in once the chip
      // introduction's scene has arrived.
      StagePage.chipIntro when _wayOnHeld => [],
      StagePage.camera => [
        DocumentFlowButton(
          key: DocumentFlowButton.primaryKey,
          labelKey: widget.type.scanManualKey,
          style: DocumentFlowButtonStyle.secondary,
          onPressed: idle(() {
            if (_readAt < 0) _flow.typeIn();
          }),
        ),
      ],
      // Start reads the chip at once: on an iPhone the system's sheet
      // comes up, elsewhere the device listens.
      StagePage.chipIntro => [
        DocumentFlowButton(
          key: DocumentFlowButton.primaryKey,
          labelKey: "document_flow.start",
          onPressed: idle(_flow.next),
        ),
      ],
      StagePage.face => [
        DocumentFlowButton(
          key: DocumentFlowButton.primaryKey,
          labelKey: "face_verification.intro.start",
          onPressed: idle(_startFace),
        ),
      ],
      // iOS ended the session: a new one carries on with the read. Only
      // that: the bar's close still stops the whole flow.
      StagePage.reading when _chip == NfcChipState.sessionEnded => [
        DocumentFlowButton(
          key: DocumentFlowButton.primaryKey,
          labelKey: "document_flow.nfc.resume",
          onPressed: () => _onRead((read) {
            ref
                .read(documentReaderOf(read.mrz).notifier)
                .resumeAfterSessionEnded();
          }),
        ),
      ],
      StagePage.reading when _chip == NfcChipState.waitingForNfc => [cancel],
      _ => [],
    };
  }

  /// Runs [action] on the chip read on the stage, if there is one.
  void _onRead(void Function(ChipRead read) action) {
    final read = _chipRead(ref.read(documentFlowProvider(widget.type)));
    if (read != null) action(read);
  }

  /// The scene for a page of [size], kept while nothing about it changes.
  StageScene _sceneFor(Size size, double wordsTop) {
    const k = StageScene.unitsPerPoint;
    final units = Size(
      size.width * k,
      (size.height + _overTop + _overBottom) * k,
    );
    final end = _endIn(size);
    final safe = _split
        ? EdgeInsets.fromLTRB(
            end.left * k,
            (_overTop + YiviSpace.x8) * k,
            (size.width - end.right) * k,
            (_overBottom + 6) * k,
          )
        : EdgeInsets.only(
            top: (_overTop + wordsTop) * k,
            bottom: (_overBottom + 6) * k,
          );
    final old = _scene;
    if (old != null &&
        old.size == units &&
        old.safe == safe &&
        old.device == _device &&
        old.start == _start &&
        identical(old.document, StageDocument.of(widget.type))) {
      return old;
    }
    return _scene = StageScene(
      type: widget.type,
      device: _device,
      start: _start,
      size: units,
      safe: safe,
    );
  }

  /// After a layout: the words' room, if they need more than they had.
  void _measureWords() {
    final box = _wordsKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !mounted) return;
    final h = box.size.height + YiviSpace.x8;
    if (h > _wordsHeight + 0.5) setState(() => _wordsHeight = h);
  }

  /// What the camera read: on to the chip introduction. Also the seam the
  /// integration tests read through (they have no camera).
  void readFromCamera(MrzResult result) => _flow.read(_reader.$2(result));

  /// The real camera, in the panel once it is there.
  Widget _camera() => CameraAccessBuilder(
    inTests: CameraAccess.denied,
    builder: (context, access) => switch (access) {
      null => const SizedBox.expand(),
      CameraAccess.granted => MrzScanner(
        mrzParser: _reader.$1,
        onSuccess: readFromCamera,
        onLook: _onLook,
      ),
      _ => const CameraPermissionFallback(),
    },
  );

  @override
  Widget build(BuildContext context) {
    // The flow's step decides the page; the stage moves there. Back from
    // typing the details in, it is at once where the typing leaves it.
    final flow = ref.watch(documentFlowProvider(widget.type));
    final read = _chipRead(flow);
    Widget? chip;
    if (read != null) {
      // The reader only while it is wanted: it goes while the data is
      // fetched after the face check, and a new one reads after it.
      final issuance = ref.watch(documentIssuanceProvider(read));
      final reader = issuance is IssuanceIdle
          ? ref.watch(documentReaderOf(read.mrz))
          : null;
      _chip = reader == null
          ? NfcChipState.other
          : nfcChipStateOf(issuance, reader);
      final progress =
          reader != null && (_chip == NfcChipState.reading || _interrupted)
          ? progressForState(reader)
          : 0.0;
      // The ring stands still between reads of the progress: repaint it.
      if (progress != _progress) {
        _progress = progress;
        _frame.value++;
      }
      // The read itself: kept as long as this read is on.
      final key = _chipKeys.putIfAbsent(read.attempt, GlobalKey.new);
      _chipKeys.removeWhere((attempt, _) => attempt != read.attempt);
      chip = NfcReadingScreen(key: key, mrz: read.mrz, attempt: read.attempt);
    } else {
      _chip = null;
      _chipKeys.clear();
    }
    _watchStall();
    _moveRing();
    var to = _pageOf(flow, _chip);
    // The system's sheet cancelled: the chip introduction again, its loop
    // running.
    if (_chip == NfcChipState.cancelled &&
        _start == ChipStart.onTap &&
        flow.top is ChipStep) {
      afterFrame(() {
        final now = ref.read(documentFlowProvider(widget.type));
        if (now.top is ChipStep && _chip == NfcChipState.cancelled) {
          _flow.back();
        }
      });
    }
    // Start on the face check: still its introduction until the cover is
    // complete and the check is answered.
    if (to == StagePage.face && _move?.kind == _MoveKind.faceStart) {
      to = StagePage.faceCover;
    }
    final before = _lastTop;
    _lastTop = flow.top;
    if (to != (_fadingTo ?? _move?.to ?? page)) {
      afterFrame(() {
        if (to == (_fadingTo ?? _move?.to ?? page)) return;
        // Under the cover while the face service puts up its own screen:
        // only the introduction again (the cover goes back onto the device)
        // or, after a moment, what the stage shows next.
        if ((page == StagePage.faceCover ||
                _move?.kind == _MoveKind.faceStart) &&
            to != StagePage.face &&
            (_move != null || (_tp < _ScanTimes.faceCoverHold && !_still))) {
          return;
        }
        // Back from typing the details in, it is at once where the typing
        // leaves it.
        if (before case CaptureStep(manual: true)) {
          _fadingTo = null;
          setState(() => _enter(to));
          _sync();
          return;
        }
        _go(to);
      });
    }
    final palette = YiviPalette.of(context);
    final look = StageLook.of(
      palette,
      startLabel: context.tr("document_flow.start"),
      sheetTitle: context.tr("document_flow.nfc.sheet_title"),
      sheetCancel: context.tr("document_flow.cancel"),
      coverWord: _coverWord(context),
    );
    final text = MediaQuery.textScalerOf(context);
    // Room for a title and a line of two lines each.
    final reserve = _Words.heightOf(text, titleLines: 2) + YiviSpace.x8;
    final buttons = _buttons();

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        _split = useSheetColumns(context);
        if (!_split) _endColumn = null;
        _wordsRoom = math.max(reserve, _wordsHeight);
        final scene = _sceneFor(size, _wordsRoom);
        _panelRest = _panelFor(
          size,
          _split ? 0 : _panelTop(size.width, text, palette),
        );
        _showStage();
        final words = _words = _wordsFor(scene);
        SchedulerBinding.instance.addPostFrameCallback((_) {
          _measureWords();
          if (_split) _measureEnd();
        });
        final cameraUp = page == StagePage.camera && _move == null;
        final label = _imageLabel();
        _size = size;
        _hidesCamera = _panelOut() >= 0;
        _hidesRing = _ringOut() >= 0;
        _hidesSelfie = _faceCover() >= 0;
        _buttonsHeld = _wayOnHeld;
        final ringRest = _ringRest(size);
        final ringBox = Rect.fromCircle(
          center: ringRest.middle,
          radius: ringRest.diameter / 2,
        );
        // NFC off, a failure, the loader: the read's own layout, with its
        // own buttons.
        if (page == StagePage.chipOwn && _move == null && chip != null) {
          return DocumentStepScaffold(
            body: FadeTransition(opacity: _fade, child: chip),
          );
        }
        final wordsWidget = _Words(
          key: _wordsKey,
          title: words.$1,
          body: words.$2,
          still: _still,
          split: _split,
        );
        return DocumentStepScaffold(
          bottomBar: _split ? null : DocumentFlowFooter(buttons: buttons),
          body: FadeTransition(
            opacity: _fade,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Names the page shown, for the integration tests.
                Positioned(
                  left: 0,
                  top: 0,
                  child: SizedBox.shrink(
                    key: ValueKey("document_stage_${(_move?.to ?? page).name}"),
                  ),
                ),
                // The read itself, kept on: on the stage's own pages it
                // shows nothing (its loader under the face check would show
                // through otherwise), and running nothing: its loader's
                // spinner would keep the frames coming.
                if (chip != null)
                  Positioned.fill(
                    child: TickerMode(
                      enabled: false,
                      child: Offstage(child: chip),
                    ),
                  ),
                // While it reads, a faint light gathers round the ring; the
                // sheet keeps its own colour. It goes where the ring goes.
                AnimatedBuilder(
                  animation: _ringLow,
                  builder: (context, glow) {
                    final ring = _ringRest(size);
                    return Positioned.fromRect(
                      rect: Rect.fromCircle(
                        center: ring.middle,
                        radius: ring.diameter * 0.8,
                      ),
                      child: glow!,
                    );
                  },
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: page == StagePage.reading && _reads ? 1 : 0,
                      duration: _still ? Duration.zero : _ScanTimes.readingGlow,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            colors: palette.isDark
                                ? const [Color(0x0DFFFFFF), Color(0x00FFFFFF)]
                                : const [Color(0x33FFFFFF), Color(0x00FFFFFF)],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: -_overTop,
                  bottom: -_overBottom,
                  // Its fade and drop change each frame of a move: on its
                  // own layer.
                  child: RepaintBoundary(
                    child: FadeTransition(
                      opacity: _shown,
                      child: DocumentStage(
                        scene: scene,
                        pose: pose,
                        look: look,
                        now: _still ? null : () => _now,
                        // It drops a little as it fades.
                        drop: () => (1 - _shown.value) * 22,
                        repaint: _frame,
                        hideCamera: _hidesCamera,
                        hideRing: _hidesRing,
                        hideSelfie: _hidesSelfie,
                      ),
                    ),
                  ),
                ),
                _paintLayer(
                  StagePanelPainter(_panel, front: false, repaint: _frame),
                ),
                if (cameraUp && _panelRest != null)
                  Positioned.fromRect(
                    rect: _panelRest!.rect,
                    child: ClipRRect(
                      key: const Key("document_camera_panel"),
                      borderRadius: BorderRadius.circular(_panelRadius),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: _still ? 1 : 0, end: 1),
                        duration: _ScanTimes.panelIn,
                        builder: (context, opacity, child) =>
                            Opacity(opacity: opacity, child: child),
                        child: _camera(),
                      ),
                    ),
                  ),
                _paintLayer(
                  StagePanelPainter(_panel, front: true, repaint: _frame),
                ),
                _paintLayer(
                  StageRingPainter(_ring, look: look, repaint: _frame),
                ),
                if (page == StagePage.reading && _reads && _move == null)
                  AnimatedBuilder(
                    animation: _ringLow,
                    builder: (context, ring) {
                      final rest = _ringRest(size);
                      return Positioned.fromRect(
                        rect: Rect.fromCircle(
                          center: rest.middle,
                          radius: rest.diameter / 2,
                        ),
                        child: ring!,
                      );
                    },
                    child: Semantics(
                      label: context.tr(widget.type.readingLabelKey),
                      value: "${(_progress * 100).round().clamp(0, 100)}%",
                      child: const SizedBox.expand(),
                    ),
                  ),
                if (!scene.tapToStart)
                  Positioned(
                    left: _split ? _endIn(size).left : YiviSpace.x24,
                    right: _split
                        ? size.width - _endIn(size).right
                        : YiviSpace.x24,
                    top: ringBox.bottom + YiviSpace.x16,
                    child: _Reminder(
                      shown:
                          (_remind || _chip == NfcChipState.reconnecting) &&
                          _move == null &&
                          page == StagePage.reading,
                      still: _still,
                      type: widget.type,
                      device: _device,
                      text: _chip == NfcChipState.reconnecting
                          ? _reposition(_name)
                          : _reminder(_name, _deviceWord),
                    ),
                  ),
                if (label != null)
                  Positioned.fromRect(
                    rect: _split
                        ? _endIn(size)
                        : Rect.fromLTRB(
                            0,
                            math.max(reserve, _wordsHeight),
                            size.width,
                            size.height,
                          ),
                    child: Semantics(
                      image: true,
                      label: label,
                      child: const SizedBox.expand(),
                    ),
                  ),
                if (_split)
                  // The words and the button in the start column; the end
                  // column is where the stage's views are fitted.
                  Positioned.fill(
                    child: SheetSplit(
                      endFills: true,
                      start: [wordsWidget],
                      end: IgnorePointer(child: SizedBox.expand(key: _endKey)),
                      actions: DocumentFlowFooter.sheetActions(
                        context,
                        buttons,
                      ),
                    ),
                  )
                else
                  Positioned(left: 0, right: 0, top: 0, child: wordsWidget),
                // The face check's dark cover, over everything on the page.
                _paintLayer(StageCoverPainter(_cover, repaint: _frame)),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The title and the line under it, centred over the top of the picture;
/// when they change they fade and rise.
class _Words extends StatelessWidget {
  const _Words({
    required this.title,
    required this.body,
    required this.still,
    this.split = false,
    super.key,
  });

  final String title;
  final String body;
  final bool still;

  /// In the start column of a sheet with two columns: left-aligned, the
  /// split heading.
  final bool split;

  /// Room over the title, and between the title and the line, in one
  /// column; the stage's layout reserves them with the two styles' line
  /// heights ([titleLine], [bodyLine]).
  static const double titleTop = 10;
  static const double gap = YiviSpace.x8;
  static const double titleLine = 30;
  static const double bodyLine = 24;

  /// The height of a title of [titleLines] lines and a line of two.
  static double heightOf(TextScaler text, {required int titleLines}) =>
      titleTop +
      titleLines * text.scale(titleLine) +
      gap +
      2 * text.scale(bodyLine);

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final words = Column(
      key: ValueKey((title, body)),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title.isNotEmpty)
          Padding(
            padding: split
                ? EdgeInsets.zero
                : const EdgeInsets.fromLTRB(26, titleTop, 26, 0),
            child: Text(
              title,
              textAlign: split ? TextAlign.start : TextAlign.center,
              style: split
                  ? documentSplitHeadingStyle(palette)
                  : palette.titleStep.copyWith(color: palette.text),
            ),
          ),
        if (body.isNotEmpty)
          Padding(
            padding: split
                ? const EdgeInsets.only(top: gap)
                : const EdgeInsets.fromLTRB(30, gap, 30, 0),
            child: Text(
              body,
              textAlign: split ? TextAlign.start : TextAlign.center,
              style: split ? documentSplitBodyStyle(palette) : palette.lead,
            ),
          ),
      ],
    );
    return Semantics(
      liveRegion: true,
      header: true,
      container: true,
      child: AnimatedSwitcher(
        duration: still ? Duration.zero : _ScanTimes.words,
        // One after the other: the old words fade and drop away in the
        // first half, the new ones rise in the second.
        switchInCurve: const Interval(0.5, 1, curve: Curves.easeOut),
        switchOutCurve: const Interval(0.5, 1, curve: Curves.easeIn),
        layoutBuilder: (current, previous) => Stack(
          alignment: split ? Alignment.topLeft : Alignment.topCenter,
          children: [...previous, ?current],
        ),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: AnimatedBuilder(
            animation: animation,
            child: child,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, 7 * (1 - animation.value)),
              child: child,
            ),
          ),
        ),
        child: words,
      ),
    );
  }
}

/// The word on the drawn passport's cover: its name in the app's language,
/// in capitals (PASSPORT, PASPOORT, REISEPASS, PASSEPORT).
String _coverWord(BuildContext context) =>
    context.tr(DocumentType.passport.nameKey).toUpperCase();

/// A small reminder under the ring when the read stalls: the device with
/// the document behind it, small and quiet, and one line. It fades in and
/// out without moving the ring.
class _Reminder extends StatelessWidget {
  const _Reminder({
    required this.shown,
    required this.still,
    required this.type,
    required this.device,
    required this.text,
  });

  final bool shown;
  final bool still;
  final DocumentType type;
  final StageDevice device;
  final String text;

  /// About a third of the stage: drawn at a stage's size, scaled down.
  static const _picture = Size(120, 100);
  static const _drawn = Size(372, 310);

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    const k = StageScene.unitsPerPoint;
    final scene = StageScene(
      type: type,
      device: device,
      start: ChipStart.atOnce,
      size: Size(_drawn.width * k, _drawn.height * k),
      safe: EdgeInsets.zero,
    );
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: shown ? 1 : 0,
        duration: still ? Duration.zero : YiviMotion.standard,
        child: Semantics(
          liveRegion: shown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: YiviSpace.x8,
            children: [
              SizedBox.fromSize(
                size: _picture,
                child: ClipRect(
                  child: FittedBox(
                    child: SizedBox.fromSize(
                      size: _drawn,
                      child: DocumentStage(
                        scene: scene,
                        // From the side, so the document shows behind
                        // the device (a tablet hides it from the front).
                        pose: () => scene.chipAt(ChipTimes.there),
                        look: StageLook.of(
                          palette,
                          startLabel: "",
                          sheetTitle: "",
                          sheetCancel: "",
                          coverWord: _coverWord(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                shown ? text : "",
                textAlign: TextAlign.center,
                style: palette.paragraphLoose,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

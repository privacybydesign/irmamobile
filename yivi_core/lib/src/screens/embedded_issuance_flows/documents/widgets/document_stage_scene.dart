import "dart:math" as math;
import "dart:typed_data";

import "package:material_ui/material_ui.dart";
import "package:vcmrtd/vcmrtd.dart";

import "document_colors.dart";
import "document_face.dart";
import "scene_motion.dart";

// The document flow's one stage, as on the canvas (Document scan animation,
// "The whole flow"): a round floor, one drawn device, one document and one
// view that moves through them, from the camera introduction to the chip
// read. Everything the picture shows at a moment is a [StagePose]; this file
// has the numbers and the pure functions that give a pose for a time, and
// the moves from one pose to the next. The painter is in
// `document_stage_painter.dart`.
//
// Units: the canvas draws its phone sheet 372 points wide as 320 units.
// Everything here is in those units ([StageScene.unitsPerPoint]); the stage
// is orthographic, y down, z towards the viewer of a standing phone's
// screen, the floor at y = 0.

/// How far the selfie camera's picture is slid aside in [pose] (a share of
/// its width): in place once the device faces the person.
double selfieShift(StagePose pose) =>
    0.92 * clamp01((90 - pose[Pose.pry]) / 76);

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

/// The numbers a [StagePose] is made of.
enum Pose {
  // The view: turned round the vertical axis and tilted down (degrees), how
  // close, and the point it looks at.
  yaw,
  pitch,
  zoom,
  fx,
  fy,
  fz,
  // The device: where its middle is, how far it is laid back (90: flat,
  // screen up), its opacity, how far its screen shows the camera, and where
  // the document is on that camera screen.
  px,
  py,
  pz,
  prx,
  pa,
  cam,
  pvx,
  pvy,
  // On the camera screen: the corner marks closed around the document, the
  // marks and the lines read (green), the check.
  framed,
  okc,
  chk,
  // The four sight lines from the lens to the document's corners: shown
  // (1), or gone once the document is read and the stage moves on (0).
  ray,
  // The document: where its middle is and how far it is laid back (90:
  // flat on the floor); the passport's quarter turn (1: spine across) and
  // its cover (180: open); a card turned over (180: its back up).
  dx,
  dy,
  dz,
  drx,
  turn,
  open,
  flip,
  // The chip introduction: the document round to behind the device, and
  // pressed against its back.
  round,
  press,
  // The ring on the screen: filled, turned into the check; the drawn
  // system sheet up, Start pressed, the touch mark on it.
  p,
  ok,
  sheet,
  down,
  tch,
  // How much the device and the document float; the light narrowing while
  // it reads; the percentage showing; the drawn Start button showing.
  flt,
  light,
  rd,
  sb,
  // The floor: where its solid middle ends (percent) and its size.
  fle,
  fls,
  // The blue band over the lines (0 to 1 while it sweeps), and the time
  // into the rings going out (ms, -1 when none).
  sweep,
  pulse,
  // The face check: the device's turn about its upright axis (its front
  // faces the person, +x, at 90) and its lean; its screen showing the selfie
  // camera, and the success screen; the person's place and presence; the
  // document's fade; the floor's shift.
  pry,
  prz,
  sel,
  fok,
  hx,
  ha,
  da,
  flx,
  // The scan: the fan of light, the band down the face, the line to it, the
  // face's outline glowing, all turned green; the chin lifting; a blink.
  bo,
  beam,
  ro,
  glow,
  hok,
  chin,
  blink,
}

/// Everything the stage shows at one moment: a flat set of numbers, one for
/// each [Pose]. Immutable; [copyWith] makes a changed copy.
@immutable
class StagePose {
  const StagePose._(this._v);

  /// A pose with all numbers [values] (by [Pose]), zero where left out.
  factory StagePose(Map<Pose, double> values) {
    final v = Float64List(Pose.values.length);
    for (final MapEntry(:key, :value) in values.entries) {
      v[key.index] = value;
    }
    return StagePose._(v);
  }

  final Float64List _v;

  double operator [](Pose key) => _v[key.index];

  /// This pose with [changes].
  StagePose copyWith(Map<Pose, double> changes) {
    final v = Float64List.fromList(_v);
    for (final MapEntry(:key, :value) in changes.entries) {
      v[key.index] = value;
    }
    return StagePose._(v);
  }

  /// This pose with the view of [view].
  StagePose withView(StageView view) => copyWith(view.entries);

  /// The view of this pose.
  StageView get view => StageView(
    this[Pose.yaw],
    this[Pose.pitch],
    this[Pose.zoom],
    this[Pose.fx],
    this[Pose.fy],
    this[Pose.fz],
  );

  /// From [a] to [b] by [k]: the zoom by ratio, so it feels even; the band
  /// and the rings off on the way (the canvas's `lerpP`).
  static StagePose lerp(StagePose a, StagePose b, double k) {
    final v = Float64List(Pose.values.length);
    for (var i = 0; i < v.length; i++) {
      v[i] = i == Pose.zoom.index
          ? a._v[i] * math.pow(b._v[i] / a._v[i], k)
          : a._v[i] + (b._v[i] - a._v[i]) * k;
    }
    v[Pose.sweep.index] = -1;
    v[Pose.pulse.index] = -1;
    return StagePose._(v);
  }

  @override
  bool operator ==(Object other) {
    if (other is! StagePose) return false;
    for (var i = 0; i < _v.length; i++) {
      if (_v[i] != other._v[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_v);
}

/// A view on the stage: turned [yaw] and tilted [pitch] degrees, [zoom], and
/// the point ([fx], [fy], [fz]) it looks at.
@immutable
class StageView {
  const StageView(
    this.yaw,
    this.pitch,
    this.zoom,
    this.fx,
    this.fy, [
    this.fz = 0,
  ]);

  final double yaw;
  final double pitch;
  final double zoom;
  final double fx;
  final double fy;
  final double fz;

  Map<Pose, double> get entries => {
    Pose.yaw: yaw,
    Pose.pitch: pitch,
    Pose.zoom: zoom,
    Pose.fx: fx,
    Pose.fy: fy,
    Pose.fz: fz,
  };

  /// From [a] to [b] by [k], the zoom by ratio (the canvas's `lerpC`).
  static StageView lerp(StageView a, StageView b, double k) => StageView(
    a.yaw + (b.yaw - a.yaw) * k,
    a.pitch + (b.pitch - a.pitch) * k,
    a.zoom * math.pow(b.zoom / a.zoom, k),
    a.fx + (b.fx - a.fx) * k,
    a.fy + (b.fy - a.fy) * k,
    a.fz + (b.fz - a.fz) * k,
  );
}

/// Where a point of the stage lands in the picture, before the zoom and
/// the move to the view's middle: turned [yaw], tilted [pitch] (the canvas's
/// `proj0`).
Offset _stageProject(double yaw, double pitch, double x, double y, double z) {
  final c = math.cos(yaw * degree);
  final s = math.sin(yaw * degree);
  return Offset(
    x * c + z * s,
    y * math.cos(pitch * degree) + (-x * s + z * c) * math.sin(pitch * degree),
  );
}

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

/// The stage for one document, one device and one way of starting the chip
/// read, in a picture of [size] units with [safe] kept clear (words at the
/// top, the button at the bottom, the words' column at the start where the
/// sheet has columns): the sizes, the fitted views, the poses for a time,
/// and the moves between pages. A port of the canvas's `flowStage`.
class StageScene {
  StageScene({
    required DocumentType type,
    required this.device,
    required this.start,
    required this.size,
    required this.safe,
  }) : document = StageDocument.of(type),
       chip = ChipTimes(start),
       _dev = device == StageDevice.tablet ? _Device.tablet : _Device.phone {
    _build();
  }

  /// Units per point of the sheet: 320 units are 372 points, as on the
  /// canvas.
  static const double unitsPerPoint = 320 / 372;

  /// The device is this thick.
  static const double thickness = 13;

  /// Every view looks down a little, so the floor shows.
  static const double tilt = 9;

  /// The side view of the chip introduction.
  static const double sideYaw = 72;
  static const double sidePitch = 12;

  /// The view of the camera introduction's scan.
  static const double layYaw = 35;
  static const double layPitch = 42;

  /// The middle of the floor, where the document lies for the camera.
  static const double floorX = -60;

  /// How far behind the device the document travels round it.
  static const double _gap = 64;

  /// How high a standing document is lifted off the floor.
  static const double _lift = 16;

  final StageDocument document;
  final StageDevice device;
  final ChipStart start;
  final ChipTimes chip;

  /// The picture, and the parts of it that other things lie over.
  final Size size;
  final EdgeInsets safe;

  final _Device _dev;

  bool get tapToStart => start == ChipStart.onTap;

  double get deviceWidth => _dev.width;
  double get deviceHeight => _dev.height;
  double get deviceRadius => _dev.radius;
  double get screenInset => _dev.screenInset;
  double get screenRadius => _dev.screenRadius;

  /// The spot on the back that reads the chip, from the device's middle.
  double get spotY => tapToStart ? -deviceHeight / 2 + 42 : -6;

  /// The camera's lens on the device's back, from its middle (x across, y
  /// along it).
  Offset get lens => Offset(deviceWidth / 2 - 28, -deviceHeight / 2 + 28);

  /// What the camera looks at in the camera introduction: the whole
  /// document on the floor, as wide and as deep as this.
  Size get aim => Size(document.size.width - 6, document.size.height - 6);

  /// How high the device hovers over the document in the camera
  /// introduction.
  double get hoverHeight => -_hover.py;

  /// Where the standing device's middle is: its foot 25 over the floor.
  double get standY => -(deviceHeight / 2 + 25);

  /// How large the document shows on the device's camera screen.
  double get previewScale => document.preview * _dev.previewScale;

  /// How far the camera preview moves the other way when the device is
  /// [offset] from where it hovers, so the preview stays over the document.
  double _previewShift(double offset) => -offset * previewScale * 0.8;

  /// The part of the picture the views are fitted into.
  Rect get fitArea => Rect.fromLTRB(
    safe.left,
    safe.top,
    size.width - safe.right,
    size.height - safe.bottom,
  );

  late final StagePose base;

  /// The chip introduction's views: close from the front, from the side,
  /// on the screen, and the device with the document behind it whole.
  late final StageView near;
  late final StageView side;
  late final StageView screen;
  late final StageView whole;

  late final ({double px, double py, double pz}) _hover;
  late final ({double px, double py, double pz}) _far;
  late final StageView _layCam;
  late final StagePose stand;
  late final StagePose _lay0;

  /// The camera introduction's scan, read; and framed, not read yet: what
  /// the camera page starts from.
  late final StagePose layRead;
  late final StagePose layFramed;

  /// [layRead] once the stage moves on to the chip: without sight lines.
  late final StagePose layDone;

  /// The chip introduction's start.
  late final StagePose chip0;

  /// Ready to read: the document against the back, the device whole.
  late final StagePose ready;

  /// Read: the document back out beside the device, the ring a check.
  late final StagePose done;

  double get _touch => thickness / 2 + document.thick / 2 + 0.5;

  /// Where the document's middle is in the chip introduction: [round] takes
  /// it from beside the device (on its left, 0) to behind it, well clear of
  /// it (1); [press] then takes it straight forward until it lies against
  /// the back.
  Map<Pose, double> chipDocument(double round, double press) {
    final cw = document.standWidth;
    final ch = document.standHeight;
    return {
      Pose.dx: -(deviceWidth / 2 + cw / 2 + 16) * (1 - round),
      Pose.dy:
          standY +
          spotY +
          (ch / 2 - deviceHeight / 2 + 30 - spotY) * (1 - round),
      Pose.dz:
          -(_touch * math.min(1, press) + _gap * round * (1 - press).abs()),
    };
  }

  /// A view that holds [points] whole in [fitArea], at most [max] close
  /// (the canvas's `fitCam`).
  StageView fit(
    double yaw,
    double pitch,
    List<List<double>> points,
    double max,
  ) {
    var a = double.infinity,
        b = -double.infinity,
        c = double.infinity,
        d = -double.infinity;
    for (final p in points) {
      final o = _stageProject(yaw, pitch, p[0], p[1], p[2]);
      a = math.min(a, o.dx);
      b = math.max(b, o.dx);
      c = math.min(c, o.dy);
      d = math.max(d, o.dy);
    }
    final area = fitArea;
    final zoom = [
      max,
      (area.width - 20) / (b - a),
      (area.height - 12) / (d - c),
    ].reduce(math.min);
    final cx = (a + b) / 2,
        cy = (c + d) / 2,
        zt = cy * math.sin(pitch * degree);
    return StageView(
      yaw,
      pitch,
      zoom,
      cx * math.cos(yaw * degree) - zt * math.sin(yaw * degree),
      cy * math.cos(pitch * degree),
      cx * math.sin(yaw * degree) + zt * math.cos(yaw * degree),
    );
  }

  /// [fit] as a view that looks at a point on the plane z = 0, as the chip
  /// loop blends them.
  StageView _flatFit(
    double yaw,
    double pitch,
    List<List<double>> points,
    double max,
  ) {
    final f = fit(yaw, pitch, points, max);
    final o = _stageProject(yaw, pitch, f.fx, f.fy, f.fz);
    final fx = o.dx / math.cos(yaw * degree);
    return StageView(
      yaw,
      pitch,
      f.zoom,
      fx,
      (o.dy + fx * math.sin(yaw * degree) * math.sin(pitch * degree)) /
          math.cos(pitch * degree),
    );
  }

  static List<List<double>> _box(
    double x,
    double y,
    double z,
    double w,
    double h,
    double t,
  ) => [
    for (final i in const [-1, 1])
      for (final j in const [-1, 1])
        for (final l in const [-1, 1])
          [x + i * w / 2, y + j * h / 2, z + l * t / 2],
  ];

  void _build() {
    final w = deviceWidth,
        h = deviceHeight,
        cw = document.standWidth,
        ch = document.standHeight;
    final py = standY;
    final area = fitArea;
    base = StagePose({
      Pose.pitch: tilt,
      Pose.zoom: 1,
      Pose.py: py,
      Pose.pa: 1,
      Pose.flip: document.turnsOver ? 180 : 0,
      Pose.flt: 1,
      Pose.sb: 1,
      Pose.fle: 62,
      Pose.fls: 1,
      Pose.sweep: -1,
      Pose.pulse: -1,
      Pose.ray: 1,
      Pose.hx: 400,
      Pose.da: 1,
    });

    // The chip scene's four views, with everything whole in each of them.
    final uTop = math.min(-h / 2, spotY - ch / 2);
    final uBot = math.max(h / 2, spotY + ch / 2);
    final gBot = math.max(uBot, -py + 14);
    final vs = area.height, hw = area.width;
    if (device == StageDevice.tablet) {
      final dev = _box(0, py, 0, w, h, thickness);
      final floor = [
        [-w * 0.7, 0.0, 0.0],
        [w * 0.7, 0.0, 0.0],
      ];
      List<List<double>> docAt(double r, double p) {
        final c = chipDocument(r, p);
        return [
          ..._box(
            c[Pose.dx]!,
            c[Pose.dy]!,
            c[Pose.dz]!,
            cw,
            ch,
            document.thick,
          ),
          [c[Pose.dx]!, 0, 0],
        ];
      }

      near = _flatFit(0, tilt, [...dev, ...docAt(0, 0), ...floor], 1.6);
      side = _flatFit(sideYaw, sidePitch, [
        ...dev,
        ...docAt(0, 0),
        ...docAt(1, 0),
        ...floor,
      ], 1.4);
      whole = _flatFit(0, tilt, [...dev, ...docAt(1, 1), ...floor], 1.5);
      screen = _flatFit(0, tilt, [...dev, ...floor], 1.9);
    } else {
      final zoom = [
        1.9,
        vs / (ch + 16),
        hw / (cw + 16),
        if (!tapToStart) vs / (h + 18),
        vs / (gBot - uTop + 22),
      ].reduce(math.min);
      near = StageView(0, tilt, 1.14, -(cw + 16) / 2, py + 8);
      side = StageView(
        sideYaw,
        sidePitch,
        document.opens ? 0.88 : 1.08,
        0,
        py - (document.opens ? 16 : 6),
      );
      screen = StageView(0, tilt, zoom, 0, py + (uTop + gBot) / 2);
      whole = StageView(
        0,
        tilt,
        [
          document.opens ? 1.18 : 1.42,
          vs / (gBot - uTop + 18),
          hw / (math.max(w, cw) + 18),
        ].reduce(math.min),
        0,
        py + (uTop + gBot) / 2,
      );
    }

    // The camera introduction: looking down at an angle on the document on
    // the floor and the device flat above it.
    // The device is placed by its camera, not by its body: the lens, in the
    // top corner of its back, is straight above the middle of the document,
    // held high enough for all of it (the open passport, both pages) to
    // show under it.
    _hover = (
      px: floorX - lens.dx,
      py: -(device == StageDevice.tablet
          ? _dev.hoverHeight
          : document.opens
          ? 195.0
          : _dev.hoverHeight),
      pz: -lens.dy,
    );
    final hov = _hover;
    final dw = document.size.width,
        dh = document.size.height,
        thick = document.thick;
    _layCam = fit(layYaw, layPitch, [
      [floorX, document.turnsOver ? -96 : 0, 0],
      for (final i in const [-1, 1])
        for (final j in const [-1, 1]) ...[
          [floorX + i * dw / 2, 0, j * dh / 2],
          [floorX + i * dw / 2, -thick, j * dh / 2],
          [hov.px + i * w * 0.6, 0, hov.pz + j * (h / 2 + 8)],
          [hov.px + i * w / 2, hov.py - thickness / 2 - 5, hov.pz + j * h / 2],
        ],
    ], 1.24);
    // Where the device is when it is not scanning: outside the picture on
    // the middle right, a little higher than it hovers, flat and screen up.
    // The drawn tablet is large: it parks further out, so it never pops up
    // at the picture's edge when it appears or goes.
    final d =
        (hw / 2 + safe.right + 170) / _layCam.zoom +
        (device == StageDevice.tablet ? math.max(w, h) / 2 : 0);
    _far = (
      px: hov.px + d * math.cos(layYaw * degree),
      py: hov.py - 24,
      pz: hov.pz + d * math.sin(layYaw * degree),
    );

    layRead = lay(document.lead + StageTimes.main * 0.74).copyWith({
      Pose.px: hov.px,
      Pose.py: hov.py,
      Pose.pz: hov.pz,
      Pose.sweep: -1,
    });
    layFramed = layRead.copyWith({Pose.okc: 0, Pose.chk: 0});
    layDone = layRead.copyWith({Pose.ray: 0});
    _lay0 = lay(0);
    final frontCam = fit(0, tilt, [
      [floorX - cw / 2, -_lift, 0],
      [floorX + cw / 2, -_lift - ch, 0],
      [floorX, 0, 0],
    ], [1.28, (hw - 90) / cw, (vs - 90) / ch].reduce(math.min));
    stand = _lay0.withView(frontCam).copyWith({
      Pose.pa: 0,
      Pose.cam: 0,
      Pose.drx: 0,
      Pose.dy: _lieY(0, ch / 2, _lift),
      Pose.flt: 1,
      Pose.fle: base[Pose.fle],
      Pose.fls: base[Pose.fls],
    });
    chip0 = chipAt(0);
    ready = base.withView(whole).copyWith({
      Pose.round: 1,
      Pose.press: 1,
      ...chipDocument(1, 1),
    });
    done = base.withView(near).copyWith({
      ...chipDocument(0, 0),
      Pose.p: 1,
      Pose.ok: 1,
      Pose.sb: 0,
    });
    _buildFace();
  }

  // The camera introduction.

  /// The scan's own loop, the approved beats: the document opens or turns
  /// over, the phone comes in, frames, sweeps once, reads, leaves.
  double get _scanEnd => document.lead + StageTimes.main;
  double get _scanLoop => _scanEnd + document.tail;

  ({double px, double py, double pz}) _flyTo(double k) => (
    px: _far.px + (_hover.px - _far.px) * k,
    py: _far.py + (_hover.py - _far.py) * k - math.sin(math.pi * k) * 12,
    pz: _far.pz + (_hover.pz - _far.pz) * k,
  );

  /// The scan at [ms] of its own loop.
  StagePose lay(double ms) {
    final lead = document.lead, end = _scanEnd, rest = StageTimes.rest;
    final t = clamp01((ms - lead) / StageTimes.main);
    final turn = document.opens
        ? seg(ms, rest, rest + StageTimes.passportTurn) -
              seg(ms, end + 700, end + 1300)
        : 0.0;
    final open = document.opens
        ? 180 *
              (seg(ms, rest + StageTimes.passportTurn, lead) -
                  seg(ms, end, end + 700))
        : 0.0;
    final flip = document.turnsOver
        ? 180 * (seg(ms, rest, lead) - seg(ms, end, end + 1000))
        : 0.0;
    // Right before the scan the device flies in from the right in a
    // shallow arc, already showing the camera, and right after the check
    // it flies back out the same way.
    final up = seg(t, 0, 0.22, easeOut) - seg(t, 0.86, 1, easeInto);
    final leave = seg(t, 0.86, 1);
    final hover = math.sin(math.pi * seg(t, 0.22, 0.86)) * 4;
    final dip = math.sin(math.pi * seg(t, 0.58, 0.68)) * 3;
    final f = _flyTo(up);
    final py = f.py - (hover - dip) * up;
    final framed = seg(t, 0.2, 0.32, easeOut);
    final ok = seg(t, 0.58, 0.66, easeOut);
    return base.withView(_layCam).copyWith({
      Pose.px: f.px,
      Pose.py: py,
      Pose.pz: f.pz,
      Pose.prx: 90,
      Pose.pa: t > 0 && t < 1 ? 1 : 0,
      Pose.cam: 1,
      Pose.pvx: _previewShift(f.px - _hover.px),
      Pose.pvy: _previewShift(f.pz - _hover.pz),
      Pose.framed: framed * (1 - leave),
      // The sight lines are gone by the time the device starts to leave:
      // they do not travel along with it.
      Pose.ray: seg(t, 0, 0.2) - seg(t, 0.8, 0.86),
      Pose.okc: ok,
      Pose.chk: ok * (1 - leave),
      Pose.dx: floorX,
      Pose.dy: -(document.thick / 2 + 0.3),
      Pose.dz: 0,
      Pose.drx: 90,
      Pose.turn: turn,
      Pose.open: open,
      Pose.flip: flip,
      Pose.flt: 0,
      Pose.fle: 64,
      Pose.fls: 1.5,
      Pose.sweep: (t - 0.3) / 0.28,
    });
  }

  /// Where the document's middle is for a lean (0 standing, 90 lying), so
  /// its lower edge, [e] below its middle, never goes into the floor.
  double _lieY(double drx, double e, double gap) =>
      -(e * math.cos(drx * degree).abs() +
          document.thick / 2 * math.sin(drx * degree) +
          0.3 +
          gap);

  /// How far the document reaches below its middle as it opens or turns.
  double _reach(StagePose p) =>
      document.standHeight / 2 +
      (document.opens
          ? (document.size.height / 2 - document.standHeight / 2) *
                math.max(p[Pose.turn], p[Pose.open] / 180)
          : 0);

  // The passport lies down already turned (spine across), so the scan's own
  // quarter turn is skipped: its time starts shortly before the cover opens
  // and stops when the cover has closed again.
  double get _t0 =>
      document.opens ? StageTimes.rest + StageTimes.passportTurn - 350 : 0;
  double get _span => document.opens ? _scanEnd + 700 - _t0 : _scanLoop;
  // Short: with nothing moving it is not clear that an explanation is
  // coming.
  static const double _standStill = 700;
  double get _lieDown => document.opens ? 1500 : 1300;
  double get _standUp => document.opens ? 1300 : 1100;
  double get _pre => document.lead > 0 ? 0 : 500;
  double get _post => document.tail > 0 ? 0 : 400;
  double get _scanFrom => _standStill + _lieDown + _pre;

  /// The camera introduction's loop: the document alone, standing, seen
  /// from the front; it lies back onto the floor while the view swings down;
  /// the scan; and back up.
  double get introLoop => _scanFrom + _span + _post + _standUp;

  /// The phases of [introLoop], for tests: standing, lying down, the scan
  /// starts, the scan ends, standing up.
  List<double> get introBeats => [
    _standStill,
    _standStill + _lieDown,
    _scanFrom,
    _scanFrom + _span + _post,
    introLoop,
  ];

  /// Where the scan's read moment is in [introLoop].
  double introAt(double u) =>
      _scanFrom - _t0 + document.lead + StageTimes.main * u;

  StagePose _layT(double u) =>
      document.opens ? lay(_t0 + u).copyWith({Pose.turn: 1}) : lay(u);

  /// [k]: 0 standing, 1 lying with the device in its place; [back] on the
  /// way up again.
  StagePose _settle(double k, bool back) {
    final p = StagePose.lerp(stand, _lay0, seg(k, 0, 0.75));
    final kd = back ? seg(k, 0, 0.8) : seg(k, 0, 0.85);
    final drx = 90 * kd;
    return p.copyWith({
      Pose.drx: drx,
      Pose.dy: _lieY(drx, document.standHeight / 2, _lift * (1 - kd)),
      Pose.flt: 1 - (back ? seg(k, 0.5, 1) : seg(k, 0, 0.5)),
      // No device yet: it comes right before the scan.
      Pose.pa: 0,
      Pose.sweep: -1,
      Pose.pulse: -1,
      // The passport turns its spine across while it lies down: one move.
      if (document.opens) Pose.turn: seg(k, 0.1, 0.95),
      // On the way up the read lines fade from green back to blue, rather
      // than switching at once.
      if (back) Pose.okc: _layT(_span)[Pose.okc] * seg(k, 0.4, 1),
    });
  }

  /// The camera introduction at [ms] of [introLoop].
  StagePose intro(double ms) {
    final m = ms % introLoop;
    if (m < _standStill) return stand;
    if (m < _standStill + _lieDown) {
      return _settle((m - _standStill) / _lieDown, false);
    }
    if (m < _scanFrom) return _layT(0);
    if (m < _scanFrom + _span) return _layT(m - _scanFrom);
    if (m < _scanFrom + _span + _post) return _layT(_span);
    return _settle(1 - (m - _scanFrom - _span - _post) / _standUp, true);
  }

  // The chip introduction.

  /// The chip introduction at [ms] of its loop: the approved loop.
  StagePose chipAt(double ms) {
    final t = chip;
    final m = ms % t.loop;
    var p = clamp01((m - t.start) / t.read);
    if (m >= t.leaveAt) p = 1 - seg(m, t.leaveAt, t.leaveAt + 300);
    final ok =
        seg(m, t.readUntil, t.readUntil + 300) *
        (1 - seg(m, t.leaveAt, t.leaveAt + 300));
    final pulse = m >= t.beamAt && m < t.start ? m - t.beamAt : -1.0;
    const a = ChipTimes.a,
        rise = ChipTimes.rise,
        there = ChipTimes.there,
        back = ChipTimes.back;
    var cam = StageView.lerp(near, side, seg(m, a, a + 0.6 * rise));
    if (tapToStart) {
      cam = StageView.lerp(cam, whole, seg(m, there + 600, there + 2400));
      cam = StageView.lerp(
        cam,
        screen,
        seg(m, t.start + 0.3 * t.read, t.start + 0.68 * t.read),
      );
    } else {
      cam = StageView.lerp(cam, screen, seg(m, there + 1300, there + 3900));
    }
    cam = StageView.lerp(cam, near, seg(m, t.leaveAt, t.leaveAt + back));
    final round =
        seg(m, a, a + 0.6 * rise) -
        seg(m, t.leaveAt + 0.35 * back, t.leaveAt + back);
    final press =
        seg(m, a + 0.72 * rise, there, easeOut) -
        seg(m, t.leaveAt, t.leaveAt + 0.35 * back, easeInto);
    const tapAt = ChipTimes.tapAt;
    return base.withView(cam).copyWith({
      Pose.round: round,
      Pose.press: press,
      ...chipDocument(round, press),
      Pose.p: p,
      Pose.ok: ok,
      Pose.pulse: pulse,
      Pose.sheet: tapToStart
          ? seg(m, tapAt + 700, tapAt + 1250, easeOut) -
                seg(m, t.leaveAt + 150, t.leaveAt + 650, easeInto)
          : 0,
      Pose.down: tapToStart
          ? math.sin(math.pi * seg(m, tapAt + 250, tapAt + 650))
          : 0,
      Pose.tch: tapToStart
          ? seg(m, tapAt, tapAt + 200, easeOut) *
                (1 - seg(m, tapAt + 600, tapAt + 800))
          : 0,
      Pose.rd: m >= t.start && m < t.leaveAt && ok < 0.5 ? 1 : 0,
      Pose.light:
          seg(m, t.start, t.start + 1100) -
          seg(m, t.leaveAt - 200, t.leaveAt + 500),
    });
  }

  /// The chip introduction at rest, where the picture stands still: round
  /// to behind the device, seen from the side (as on the canvas).
  StagePose get chipStill => chipAt(ChipTimes.a + 0.6 * ChipTimes.rise);

  /// Ready to read with the real [progress], [read] once done.
  StagePose readyAt(
    double progress, {
    bool reading = false,
    bool read = false,
  }) => ready.copyWith({
    Pose.p: clamp01(progress),
    Pose.ok: read ? 1 : 0,
    Pose.rd: reading && !read ? 1 : 0,
    Pose.sb: 0,
  });

  // The moves between pages.

  /// Into the camera, [u] 0 to 1 from [from]: the device is brought above
  /// the document with its marks closed (if it was not there yet, it flies
  /// in, and a document that was still opening or turning finishes that
  /// first). Its screen then lifts off (the host moves it).
  StagePose intoCamera(StagePose from, double u) {
    final framed = layFramed;
    final changes = <Pose, double>{};
    var p = StagePose.lerp(from, framed, seg(u, 0, 0.45));
    // From the opening (the document still standing): it lies down first,
    // quickly, and only then does it open or turn over and does the device
    // come over it, so the two never meet.
    final upright = from[Pose.drx] < 89.5;
    if (upright) {
      final kd = seg(u, 0, 0.3);
      final g0 = math.max(
        0.0,
        -from[Pose.dy] + _lieY(from[Pose.drx], _reach(from), 0),
      );
      final drx = from[Pose.drx] + (90 - from[Pose.drx]) * kd;
      changes[Pose.drx] = drx;
      for (final key in const [Pose.turn, Pose.open, Pose.flip]) {
        changes[key] =
            from[key] + (framed[key] - from[key]) * seg(u, 0.25, 0.45);
      }
      p = p.copyWith(changes);
      changes[Pose.dy] = _lieY(drx, _reach(p), g0 * (1 - kd));
      changes[Pose.flt] = from[Pose.flt] * (1 - seg(u, 0, 0.25));
      if (from[Pose.pa] >= 0.05) {
        final kp = seg(u, 0.12, 0.45);
        final px = from[Pose.px] + (_hover.px - from[Pose.px]) * kp;
        final pz = from[Pose.pz] + (_hover.pz - from[Pose.pz]) * kp;
        changes[Pose.px] = px;
        changes[Pose.pz] = pz;
        changes[Pose.py] =
            from[Pose.py] +
            (_hover.py - from[Pose.py]) * kp -
            math.sin(math.pi * kp) * 16;
        changes[Pose.pvx] = _previewShift(px - _hover.px);
        changes[Pose.pvy] = _previewShift(pz - _hover.pz);
      }
    }
    if (from[Pose.pa] < 0.05) {
      // No device on stage: it flies in from the right, once the document
      // is down.
      final f = _flyTo(seg(u, upright ? 0.15 : 0, 0.45, easeOut));
      changes
        ..[Pose.px] = f.px
        ..[Pose.py] = f.py
        ..[Pose.pz] = f.pz
        ..[Pose.pa] = 1
        ..[Pose.cam] = 1
        ..[Pose.pvx] = _previewShift(f.px - _hover.px)
        ..[Pose.pvy] = _previewShift(f.pz - _hover.pz)
        ..[Pose.framed] = seg(u, 0.25, 0.45, easeOut);
    }
    return p.copyWith(changes);
  }

  /// How long [rise] takes.
  double get riseDuration => document.opens ? 1700 : 1400;

  /// Out of the camera and up, [ms] into it: the view swings up to the
  /// front while the device stands up at its place and the document slides
  /// clear of it, closes, and stands up on its left.
  StagePose rise(double ms) {
    final sw = clamp01(ms / riseDuration);
    final a = layRead, c0 = chip0;
    final p = StagePose.lerp(a, c0, easeInOut(sw));
    double tr(
      double from,
      double to, [
      double Function(double) f = easeInOut,
    ]) => seg(sw, from, to, f);
    final kp = tr(0, 0.75), kr = tr(0.08, 0.85);
    final changes = <Pose, double>{
      Pose.px: mix(a[Pose.px], 0, kp),
      Pose.py: mix(a[Pose.py], standY, kp),
      Pose.pz: mix(a[Pose.pz], 0, kp),
      Pose.prx: 90 * (1 - kr),
      Pose.dz: 0,
      // No sight lines on the way up; back (unseen, the device upright)
      // at its end.
      Pose.ray: tr(0.85, 1, (x) => x),
    };
    if (document.opens) {
      // Slide left, clear of the device; close; turn upright while still
      // flat on the floor; stand up.
      final mid = -(deviceWidth / 2 + document.size.width / 2 + 8),
          up = tr(0.7, 1);
      changes
        ..[Pose.dx] = mix(
          // From rest: the stage stood still while the camera's tile went
          // back onto the device.
          mix(floorX, mid, tr(0, 0.35)),
          c0[Pose.dx],
          tr(0.5, 1),
        )
        ..[Pose.open] = 180 * (1 - tr(0.15, 0.6))
        ..[Pose.turn] = 1 - tr(0.5, 0.85)
        ..[Pose.drx] = 90 * (1 - up)
        ..[Pose.dy] = mix(a[Pose.dy], c0[Pose.dy], up);
    } else {
      final up = tr(0.35, 1);
      changes
        ..[Pose.dx] = mix(floorX, c0[Pose.dx], tr(0, 0.5))
        ..[Pose.drx] = 90 * (1 - up)
        ..[Pose.dy] = mix(a[Pose.dy], c0[Pose.dy], up);
    }
    // The view draws back a little and looks left on the way, so the
    // document stays whole while it slides clear. It starts from rest, as
    // everything does here: the stage stood still until now.
    final wide = tr(0, 0.35) - tr(0.55, 1);
    changes[Pose.zoom] =
        p[Pose.zoom] * (1 - (document.opens ? 0.38 : 0.14) * wide);
    changes[Pose.fx] = p[Pose.fx] - (document.opens ? 80 : 20) * wide;
    return p.copyWith(changes);
  }

  /// Done, [ms] into it from [from]: the document comes back out, as in the
  /// loop; the check stays.
  StagePose comeOut(StagePose from, double ms) {
    const b = ChipTimes.back;
    final p = StagePose.lerp(from, done, seg(ms, 0, b));
    final press = 1 - seg(ms, 0, 0.35 * b, easeInto);
    final round = 1 - seg(ms, 0.35 * b, b);
    return p.copyWith({
      Pose.press: press,
      Pose.round: round,
      Pose.ok: 1,
      Pose.p: 1,
      Pose.sb: 0,
      ...chipDocument(round, press),
    });
  }

  // The face check.
  //
  // The device stands on the left, a person in profile on the right,
  // looking at it. The device always faces the person, a little way in
  // front of their face; it is the view that goes round the two of them:
  // from over the person's shoulder (their back, and their face on the
  // device's screen) round to the side (the device from its side, the
  // person in profile, and the scan between them), and back.

  /// The face check's loop.
  static const double faceLoop = 6900;

  /// The view over the person's shoulder is turned this far.
  static const double overYaw = -40;

  /// The room between the device and the person.
  static const double _faceGap = 64;

  /// The person's drawing (156 by 200) as tall as this.
  double get headHeight => math.min(deviceHeight * 1.2, 240);
  double get headScale => headHeight / 200;
  double get headWidth => 156 * headScale;
  double get _faceTotal => thickness + _faceGap + headWidth;

  /// Where the device stands, and where the person's middle is (across,
  /// and up from the floor).
  double get faceDeviceX => thickness / 2 - _faceTotal / 2;
  double get headX => _faceTotal / 2 - headWidth / 2;
  double get headY => -(headHeight / 2 + 16);

  /// The selfie camera, below the device's top on its front.
  double get selfieY => device == StageDevice.tablet ? screenInset / 2 : 13.25;

  /// The places on the face the scan goes along, in the drawing's units:
  /// from the hairline over the nose to the chin.
  static const List<Offset> faceTrack = [
    Offset(58, 30),
    Offset(45, 58),
    Offset(43, 71),
    Offset(31, 91),
    Offset(38, 104),
    Offset(38, 112),
    Offset(44, 128),
  ];

  late final StageView faceSide;
  late final StageView faceOver;
  late final StagePose _faceBase;
  late final double _headFar;
  late final double _docOut;

  void _buildFace() {
    final h = deviceHeight, w = deviceWidth;
    List<List<double>> pair(double bw) => [
      [headX - bw / 2, headY - headHeight / 2, 0],
      [headX + bw / 2, headY + headHeight / 2, 0],
      [0, 0, 0],
      for (final i in const [-1, 1])
        for (final j in const [-1, 1])
          [faceDeviceX, standY + i * h / 2, j * w / 2],
    ];
    StageView shifted(StageView v, double zoom) {
      // The two of them sit a little right of the middle.
      final z = v.zoom * zoom, d = 12 / z;
      return StageView(
        v.yaw,
        v.pitch,
        z,
        v.fx - d * math.cos(v.yaw * degree),
        v.fy,
        v.fz - d * math.sin(v.yaw * degree),
      );
    }

    faceSide = shifted(fit(0, tilt, pair(headWidth), 1.3), 0.94);
    faceOver = shifted(
      fit(overYaw, tilt, pair(headWidth / math.cos(overYaw * degree)), 1.3),
      0.9,
    );
    final area = fitArea;
    _headFar =
        headX + (area.width / 2 + safe.right + headWidth) / faceOver.zoom / 0.7;
    _docOut = area.width / 2 + document.standWidth;
    final gone = chipDocument(0, 0);
    _faceBase = base.copyWith({
      ...gone,
      Pose.dx: gone[Pose.dx]! - _docOut,
      Pose.da: 0,
      Pose.flx: -floorX,
      Pose.ok: 1,
      Pose.p: 1,
      Pose.sb: 0,
      Pose.px: faceDeviceX,
      Pose.pry: 90,
      Pose.hx: headX,
      Pose.ha: 1,
    });
  }

  /// The face check introduction at [ms] of its loop: over the shoulder,
  /// round to the side, the scan (a fan of light, a band down the face and
  /// back, the outline glowing, all turning green), back over the shoulder,
  /// and the success screen.
  StagePose faceAt(double ms) {
    final m = ms % faceLoop;
    final side = seg(m, 500, 1500) - seg(m, 3700, 4700);
    final held = seg(m, 1300, 1700) - seg(m, 3400, 3700);
    double tri(double a, double b) =>
        math.sin(math.pi * clamp01((m - a) / (b - a)));
    return _faceBase
        .withView(StageView.lerp(faceOver, faceSide, side))
        .copyWith({
          Pose.prz: -1.2 + math.sin(m / 330) * 0.5 * held,
          Pose.py: standY - 7 + math.sin(m / 370) * 0.9 * held,
          Pose.bo: seg(m, 1300, 1550, easeOut) - seg(m, 3500, 3800),
          Pose.beam: seg(m, 1500, 2400) - seg(m, 2400, 3200),
          Pose.ro: seg(m, 1450, 1550) - seg(m, 3150, 3250),
          Pose.glow: seg(m, 1550, 2500) - seg(m, 4000, 4300),
          Pose.hok: seg(m, 3150, 3400, easeOut) - seg(m, 6000, 6400),
          Pose.sel: 1,
          Pose.fok: seg(m, 4700, 5000) - seg(m, 5950, 6450),
          Pose.chin: seg(m, 900, 1450) - seg(m, 3700, 4300),
          Pose.blink: math.max(tri(300, 460), tri(5300, 5460)),
        });
  }

  /// The face check at rest, where the picture stands still: from the
  /// side, the fan open.
  StagePose get faceStill => faceAt(2000);

  /// The loop's start without any of the scan: what Start goes back to
  /// before the screen lifts off.
  StagePose get faceStart => faceAt(0).copyWith({
    Pose.bo: 0,
    Pose.ro: 0,
    Pose.glow: 0,
    Pose.hok: 0,
    Pose.fok: 0,
    Pose.chin: 0,
    Pose.blink: 0,
  });

  /// How long the move from Done takes.
  static const double faceIn = 1700;

  /// From Done, [u] 0 to 1 from [from]: the document leaves on the left and
  /// fades; the device turns to face the right while the view comes round
  /// to over the shoulder; its screen becomes the selfie camera; the person
  /// comes in from the right, once.
  StagePose intoFace(StagePose from, double u) {
    final p = StagePose.lerp(from, faceAt(0), easeInOut(clamp01(u / 0.8)));
    return p.copyWith({
      Pose.dx: from[Pose.dx] - _docOut * seg(u, 0, 0.5, easeInto),
      Pose.da: 1 - seg(u, 0.34, 0.5),
      Pose.pry: 90 * seg(u, 0.05, 0.8),
      Pose.sel: seg(u, 0.4, 0.75),
      Pose.hx: _headFar + (headX - _headFar) * seg(u, 0.3, 1, easeOut),
      Pose.ha: seg(u, 0.3, 0.42),
      Pose.hok: 0,
      Pose.bo: 0,
      Pose.ro: 0,
      Pose.glow: 0,
      Pose.beam: 0,
      Pose.fok: 0,
      Pose.ok: 1,
      Pose.p: 1,
      Pose.sb: 0,
    });
  }

  /// Where the turned device's screen is in the picture at [p] (its front
  /// towards [Pose.pry]): its middle, the zoom, and its two axes.
  ({Offset middle, double zoom, Offset ex, Offset ey}) faceScreenAt(
    StagePose p,
  ) {
    final c = math.cos(p[Pose.pry] * degree),
        sn = math.sin(p[Pose.pry] * degree);
    final o = _stageProject(
      p[Pose.yaw],
      p[Pose.pitch],
      p[Pose.px] + thickness / 2 * sn - p[Pose.fx],
      p[Pose.py] - p[Pose.fy],
      p[Pose.pz] + thickness / 2 * c - p[Pose.fz],
    );
    return (
      middle: viewMiddle + o * p[Pose.zoom],
      zoom: p[Pose.zoom],
      ex: _stageProject(p[Pose.yaw], p[Pose.pitch], c, 0, -sn),
      ey: _stageProject(p[Pose.yaw], p[Pose.pitch], 0, 1, 0),
    );
  }

  // Where things are in the picture.

  /// The middle of [fitArea], where a view's focus lands.
  Offset get viewMiddle => fitArea.center;

  /// Where the device's screen is in the picture at [p]: its middle, the
  /// zoom, and its two axes (the view has no perspective, so the screen is a
  /// parallelogram).
  ({Offset middle, double zoom, Offset ex, Offset ey}) screenAt(StagePose p) {
    final cs = math.cos(p[Pose.prx] * degree),
        sn = math.sin(p[Pose.prx] * degree);
    final o = _stageProject(
      p[Pose.yaw],
      p[Pose.pitch],
      p[Pose.px] - p[Pose.fx],
      p[Pose.py] - thickness / 2 * sn - p[Pose.fy],
      p[Pose.pz] + thickness / 2 * cs - p[Pose.fz],
    );
    return (
      middle: viewMiddle + o * p[Pose.zoom],
      zoom: p[Pose.zoom],
      ex: _stageProject(p[Pose.yaw], p[Pose.pitch], 1, 0, 0),
      ey: _stageProject(p[Pose.yaw], p[Pose.pitch], 0, cs, sn),
    );
  }

  /// Where the ring on the standing device's screen is at [p], floating
  /// [float] up or down, and how wide it is.
  ({Offset middle, double diameter}) ringAt(StagePose p, [double float = 0]) {
    final o = _stageProject(
      p[Pose.yaw],
      p[Pose.pitch],
      p[Pose.px] - p[Pose.fx],
      p[Pose.py] + float + spotY + (tapToStart ? 14 : 0) - p[Pose.fy],
      p[Pose.pz] + thickness / 2 - p[Pose.fz],
    );
    return (middle: viewMiddle + o * p[Pose.zoom], diameter: 46 * p[Pose.zoom]);
  }

  /// The stage as [view] sees it: from the stage's own space to the
  /// picture.
  Matrix4 seenFrom(StageView view) => Matrix4.identity()
    ..translateByDouble(viewMiddle.dx, viewMiddle.dy, 0, 1)
    ..scaleByDouble(view.zoom, view.zoom, view.zoom, 1)
    ..rotateX(-view.pitch * degree)
    ..rotateY(view.yaw * degree)
    ..translateByDouble(-view.fx, -view.fy, -view.fz, 1);

  /// Where the device's body is in the picture at [p]: the box around its
  /// eight corners.
  Rect deviceBounds(StagePose p) {
    final m = seenFrom(p.view)
      ..translateByDouble(p[Pose.px], p[Pose.py], p[Pose.pz], 1)
      ..rotateZ(p[Pose.prz] * degree)
      ..rotateY(p[Pose.pry] * degree)
      ..rotateX(p[Pose.prx] * degree);
    return _bounds(m, _box(0, 0, 0, deviceWidth, deviceHeight, thickness));
  }

  /// Where the document is in the picture at [p]: the box around its
  /// corners, open where it is open.
  Rect documentBounds(StagePose p) {
    final m = seenFrom(p.view)
      ..translateByDouble(p[Pose.dx], p[Pose.dy], p[Pose.dz], 1)
      ..rotateX(p[Pose.drx] * degree);
    final w = document.opens
        ? document.standWidth +
              (document.size.width - document.standWidth) * p[Pose.turn]
        : document.standWidth;
    final h = document.opens
        ? document.standHeight +
              (document.size.height / 2 - document.standHeight) * p[Pose.turn] +
              document.size.height / 2 * p[Pose.open] / 180
        : document.standHeight;
    return _bounds(m, _box(0, 0, 0, w, h, document.thick));
  }

  static Rect _bounds(Matrix4 m, List<List<double>> points) {
    final s = m.storage;
    var l = double.infinity,
        t = double.infinity,
        r = -double.infinity,
        b = -double.infinity;
    for (final q in points) {
      final x = s[0] * q[0] + s[4] * q[1] + s[8] * q[2] + s[12];
      final y = s[1] * q[0] + s[5] * q[1] + s[9] * q[2] + s[13];
      l = math.min(l, x);
      r = math.max(r, x);
      t = math.min(t, y);
      b = math.max(b, y);
    }
    return Rect.fromLTRB(l, t, r, b);
  }
}

/// The face check's person: one drawing in profile, nose to the left, on a
/// 156 by 200 grid, redrawn for how far the view has come round behind
/// them ([t]: 0 from the side, 1 from over their shoulder). Seen more from
/// behind, the face's front stands out less, the hair comes forward over
/// the cheek, the ear moves towards the face, and the eye and the mouth go
/// out of sight. So the head turns; it never changes into another picture.
@immutable
class HeadShape {
  const HeadShape(this.t);

  final double t;

  /// A point of the face's front, drawn in from the side as the view comes
  /// round.
  double f(double x) => 50 + (x - 50) * (1 - 0.5 * t);

  /// A point of the hair's edge or the ear, coming forward.
  double g(double x, double a) => x - a * t;

  /// The nose's tip and the chin.
  Offset get noseTip => Offset(f(31), 91);
  Offset get chin => Offset(f(44), 128);

  /// The hair's edge over the cheek.
  Offset get hairEdge => Offset(g(99, 34), 72);

  /// The ear's middle, and the mouth's length.
  double get earX => g(106, 38);
  double get mouthLength => 8 * (1 - 0.6 * t);

  /// The face's outline, from the hairline over the nose to the chin.
  Path get profile => _profile(Path());

  Path _profile(Path path) => path
    ..moveTo(f(58), 30)
    ..cubicTo(f(50), 40, f(45), 52, f(44), 63)
    ..lineTo(f(43), 71)
    ..lineTo(f(31), 91)
    ..quadraticBezierTo(f(29), 96, f(36), 97)
    ..lineTo(f(39), 98)
    ..quadraticBezierTo(f(36), 102, f(38), 105)
    ..quadraticBezierTo(f(35), 109, f(38), 112)
    ..quadraticBezierTo(f(37), 122, f(44), 128);

  /// The skin: the profile, the neck and the shoulders, and the back of the
  /// head.
  Path get skin => _profile(Path())
    ..quadraticBezierTo(52, 135, 62, 134)
    ..lineTo(64, 152)
    ..quadraticBezierTo(44, 160, 34, 176)
    ..quadraticBezierTo(28, 188, 27, 200)
    ..lineTo(156, 200)
    ..quadraticBezierTo(155, 180, 142, 170)
    ..quadraticBezierTo(128, 162, 112, 156)
    ..lineTo(111, 140)
    ..quadraticBezierTo(134, 124, 138, 92)
    ..cubicTo(142, 50, 118, 20, 88, 19)
    ..cubicTo(76, 18, 65, 22, f(58), 30)
    ..close();

  /// The hair.
  Path get hair => Path()
    ..moveTo(f(58), 30)
    ..cubicTo(65, 22, 76, 18, 88, 19)
    ..cubicTo(118, 20, 142, 50, 138, 92)
    ..quadraticBezierTo(136, 112, 124, 128)
    ..quadraticBezierTo(g(117, 20), 114, g(118, 26), 98)
    ..quadraticBezierTo(g(103, 32), 92, g(99, 34), 72)
    ..quadraticBezierTo(g(83, 28), 63, g(75, 22), 45)
    ..quadraticBezierTo(g(65, 12), 40, g(55, 3), 45)
    ..quadraticBezierTo(f(52), 38, f(58), 30)
    ..close();

  /// The top the person wears: the same in every view.
  static final Path top = Path()
    ..moveTo(64, 152)
    ..quadraticBezierTo(44, 160, 34, 176)
    ..quadraticBezierTo(28, 188, 27, 200)
    ..lineTo(156, 200)
    ..quadraticBezierTo(155, 180, 142, 170)
    ..quadraticBezierTo(128, 162, 112, 156)
    ..quadraticBezierTo(88, 170, 64, 152)
    ..close();
}

import "dart:math" as math;
import "dart:typed_data";
import "dart:ui" as ui;

import "package:material_ui/material_ui.dart";

import "../../../../theme/yivi_palette.dart";
import "document_colors.dart";
import "document_face.dart";
import "document_stage_scene.dart";
import "scene_motion.dart";

/// Up to this opacity something on the stage is not drawn: it would not be
/// seen.
const double stageInvisible = 0.004;

/// The same for a soft shape, by its colour's opacity.
const double _noColor = 0.003;

/// The shadows and the floor of the stage, in one place so they can be
/// tuned in a minute. The canvas's defaults (its sliders under "The chip
/// page, in its sheet").
abstract final class _StageShadows {
  /// How dark a shadow is at its middle, in light mode; dark mode doubles
  /// it on black.
  static const double strength = 0.22;
  static const double darkStrength = 0.45;

  /// How soft a shadow's edge is (a blur, in stage units).
  static const double softness = 8;

  /// How wide and how deep a shadow is, as a share of what throws it.
  static const double width = 1;
  static const double depth = 1;

  /// Where the light comes from: 0 straight above; positive moves the
  /// shadows to the right.
  static const double lightSide = 0;

  /// How strong the floor pool is, and how large.
  static const double floorStrength = 1;
  static const double floorSize = 1;
}

/// A soft edge without a blur. A blur costs the GPU a layer of its own and
/// passes over it each frame, and one whose size changes cannot be kept;
/// these are plain fills. The shape is drawn once per step, grown (or
/// shrunk) by that many sigmas, each adding an equal share of [color], so
/// its edge falls off as a blur's does: the steps are the normal
/// distribution's quantiles.
void _paintSoftly(
  Canvas canvas,
  Color color,
  List<double> steps,
  void Function(double grow, Paint paint) draw,
) {
  final a = color.a;
  if (a <= _noColor) return;
  final n = steps.length;
  final paint = Paint();
  for (var k = 1; k <= n; k++) {
    final before = 1 - a * (k - 1) / n, after = 1 - a * k / n;
    paint.color = color.withValues(alpha: 1 - after / before);
    draw(steps[k - 1], paint);
  }
}

/// [_paintSoftly]'s steps for a large soft edge (the shadows), and for a
/// small one.
const _softSteps = <double>[
  1.96, 1.4395, 1.1503, 0.9346, 0.7554, 0.5978, 0.4538, 0.3186, 0.1891, //
  0.0627, -0.0627, -0.1891, -0.3186, -0.4538, -0.5978, -0.7554, -0.9346,
  -1.1503, -1.4395, -1.96,
];
const _fineSteps = <double>[1.383, 0.6745, 0.2104, -0.2104, -0.6745, -1.383];

/// A filled shape with a soft edge, as [_paintSoftly] gives one, but each
/// pixel drawn once: the rings between one step's shape ([at], null where
/// it has shrunk to nothing) and the next, each with as much of [color] as
/// the steps over it add up to. Many faint layers one over the other would
/// each be rounded to the screen's colours on their own, and their errors
/// add up: a faint shadow turns blue.
void _paintSoftShape(
  Canvas canvas,
  Color color,
  List<double> steps,
  RRect? Function(double grow) at,
) {
  final a = color.a;
  if (a <= _noColor) return;
  final n = steps.length;
  // Rings that share their edges: no edge softening, or each shared edge
  // would show as a faint line.
  final paint = Paint()..isAntiAlias = false;
  var outer = at(steps.first);
  for (var k = 1; k <= n && outer != null; k++) {
    final inner = k < n ? at(steps[k]) : null;
    paint.color = color.withValues(alpha: a * k / n);
    if (inner == null) {
      canvas.drawRRect(outer, paint);
    } else {
      canvas.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRRect(outer)
          ..addRRect(inner),
        paint,
      );
    }
    outer = inner;
  }
}

/// A disc at [c] of [radius], its edge softened by [sigma].
void _paintSoftCircle(
  Canvas canvas,
  Offset c,
  double radius,
  Color color,
  double sigma,
) => _paintSoftShape(canvas, color, _fineSteps, (k) {
  final r = radius + k * sigma;
  return r > 0
      ? RRect.fromRectXY(Rect.fromCircle(center: c, radius: r), r, r)
      : null;
});

/// What the stage's look depends on outside its motion: the theme and the
/// words on the drawn device.
@immutable
class StageLook {
  const StageLook({
    required this.dark,
    required this.font,
    required this.labelFont,
    required this.startLabel,
    required this.sheetTitle,
    required this.sheetCancel,
    this.coverWord = "",
    this.spinner = const Color(0xFF2E6BB0),
  });

  factory StageLook.of(
    YiviPalette palette, {
    required String startLabel,
    required String sheetTitle,
    required String sheetCancel,
    String coverWord = "",
  }) => StageLook(
    dark: palette.isDark,
    font: palette.body(8),
    labelFont: palette.display(8, weight: FontWeight.w700),
    startLabel: startLabel,
    sheetTitle: sheetTitle,
    sheetCancel: sheetCancel,
    coverWord: coverWord,
    spinner: palette.link,
  );

  final bool dark;

  /// The arc that turns round the ring while the read waits for NFC.
  final Color spinner;

  /// The font of the words on the drawn device, and of its Start label.
  final TextStyle font;
  final TextStyle labelFont;

  final String startLabel;
  final String sheetTitle;
  final String sheetCancel;

  /// The word on the passport's cover: its name in the app's language, in
  /// capitals.
  final String coverWord;

  /// The floor pool: on the canvas's blue in light mode; a shade lighter
  /// than the sheet in dark mode.
  Color get floor => dark ? const Color(0x1AFFFFFF) : const Color(0x6696B9D7);

  /// What shadows are made of.
  Color get shadow => dark
      ? const Color(0xFF000000).withValues(alpha: _StageShadows.darkStrength)
      : const Color(0xFF142846).withValues(alpha: _StageShadows.strength);

  /// The track of the ring on the drawn screen, and its ink.
  Color get track => dark ? const Color(0xFF1B2A3A) : const Color(0xFFDCEAF6);
  Color get ink => dark ? const Color(0xFFFFFFFF) : const Color(0xFF1B2027);

  @override
  bool operator ==(Object other) =>
      other is StageLook &&
      other.dark == dark &&
      other.font == font &&
      other.labelFont == labelFont &&
      other.startLabel == startLabel &&
      other.sheetTitle == sheetTitle &&
      other.sheetCancel == sheetCancel &&
      other.coverWord == coverWord &&
      other.spinner == spinner;

  @override
  int get hashCode => Object.hash(
    dark,
    font,
    labelFont,
    startLabel,
    sheetTitle,
    sheetCancel,
    coverWord,
    spinner,
  );
}

/// Paints a [StageScene] at a [StagePose], in a picture as large as the
/// scene's size in points. [pose] and [now] (the float's clock, in ms) are
/// read each frame; [repaint] says when.
///
/// Orthographic: each layer's transform is flattened to 2D and the layers
/// are painted back to front; a leaf that turns has two sides, and only the
/// one facing the viewer is drawn.
class DocumentStagePainter extends CustomPainter {
  DocumentStagePainter({
    required this.scene,
    required this.pose,
    required this.look,
    this.now,
    this.drop,
    this.hideCamera = false,
    this.hideRing = false,
    this.hideSelfie = false,
    super.repaint,
  });

  final StageScene scene;
  final StagePose Function() pose;
  final StageLook look;

  /// The float's clock, in ms; no float without it.
  final double Function()? now;

  /// How far the whole picture is moved down now, in points.
  final double Function()? drop;

  /// The camera screen's picture is out in the sheet (the camera panel), and
  /// the ring on the screen is (the large ring): not drawn here then.
  final bool hideCamera;
  final bool hideRing;

  /// The selfie camera's picture, its oval and its check have left the
  /// drawn screen (Start: they grow into the face check's cover).
  final bool hideSelfie;

  static const _white = Color(0xFFFFFFFF);
  static const _black = Color(0xFF000000);
  static const _blue = DocumentColors.scanBlue;
  static const _green = DocumentColors.scanGreen;
  static const _startButton = Color(0xFFBA3354);

  /// The words, laid out once.
  final Map<(String, double, bool, Color), TextPainter> _texts = {};

  @override
  void paint(Canvas canvas, Size size) {
    final p = pose();
    canvas.save();
    final down = drop?.call() ?? 0;
    if (down != 0) canvas.translate(0, down);
    canvas.scale(1 / StageScene.unitsPerPoint);
    final m = scene.seenFrom(p.view);
    final t = now?.call() ?? 0;
    final float = now == null ? 0.0 : floatAt(t, p[Pose.flt]);
    final docFloat = now == null
        ? 0.0
        : (floatAt(t, p[Pose.flt], 1.4) - float) * (1 - clamp01(p[Pose.press]));

    _paintFloor(canvas, m, p, size);
    _paintDocumentShadow(canvas, m, p);
    // The device's shadow falls on the document while both lie flat, one
    // over the other; otherwise on the floor, under the document. In between
    // it moves over from one to the other (drawn on both, each a share), so
    // it never pops out from under the document or onto it.
    final onDocument = seg(
      math.sin(p[Pose.prx] * degree) * math.sin(p[Pose.drx] * degree),
      0.35,
      0.65,
    );
    if (onDocument < 1) _paintDeviceShadow(canvas, m, p, 1 - onDocument);
    _paintRings(canvas, m, p);
    _paintDocument(canvas, m, p, float + docFloat);
    if (onDocument > 0) _paintDeviceShadow(canvas, m, p, onDocument);
    _paintSightLines(canvas, m, p, float);
    _paintDevice(canvas, m, p, float);
    _paintFace(
      canvas,
      m,
      p,
      float,
      now == null ? 0.0 : floatAt(t, p[Pose.flt], 2.3),
    );
    canvas.restore();
  }

  /// The round floor pool, a soft-edged disc in the floor's plane. However
  /// close the view is, the pool fades out before the picture's sides: it
  /// is made smaller and moved in rather than cut off.
  void _paintFloor(Canvas canvas, Matrix4 m, StagePose p, Size size) {
    final plane = m.clone()
      ..translateByDouble(StageScene.floorX + p[Pose.flx], 0, 0, 1)
      ..rotateX(90 * degree);
    final s = plane.storage;
    final width = size.width * StageScene.unitsPerPoint;
    final radius = 190 * p[Pose.fls] * _StageShadows.floorSize;
    // Half its width in the picture. A pool wider than the picture is made
    // as wide as the picture; one that would run over a side is moved in
    // from that side, so a close view of one end of the stage still has the
    // whole pool under it rather than the half that happens to be in view.
    final half = radius * math.sqrt(s[0] * s[0] + s[1] * s[1]);
    final most = width / 2 - 24;
    final fits = half <= 0 ? 1.0 : (most / half).clamp(0.3, 1.0);
    final side = 24 + half * fits;
    if (width > 2 * side) {
      s[12] = s[12].clamp(side, width - side);
    } else {
      s[12] = width / 2;
    }
    enterPlane(
      canvas,
      plane..scaleByDouble(radius * fits, 170 / 190 * radius * fits, 1, 1),
    );
    final color = look.floor.withValues(
      alpha: look.floor.a * _StageShadows.floorStrength,
    );
    canvas.drawCircle(
      Offset.zero,
      1,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          1,
          [color, color, color.withValues(alpha: 0)],
          [0, p[Pose.fle] / 100, 1],
        ),
    );
    canvas.restore();
  }

  /// Fills [shape], laid out in [plane], softened by [sigma] stage units
  /// in the picture. The softness is in the picture, not in the plane: a
  /// plane seen nearly edge-on (the floor from the front, a leaf standing
  /// up) would squash a softness in its own units to nothing, or stretch it,
  /// and make it flicker as the view moves. So each step grows the shape in
  /// the plane by as much as gives [sigma] in the picture along each side.
  void _soft(
    Canvas canvas,
    Matrix4 plane,
    RRect shape,
    Color color,
    double sigma,
  ) {
    if (color.a <= _noColor) return;
    final m = plane.storage;
    final su = sigma / math.max(0.05, math.sqrt(m[0] * m[0] + m[1] * m[1]));
    final sv = sigma / math.max(0.05, math.sqrt(m[4] * m[4] + m[5] * m[5]));
    final r = shape.outerRect;
    final rx = shape.tlRadiusX, ry = shape.tlRadiusY;
    enterPlane(canvas, plane);
    _paintSoftShape(canvas, color, sigma > 0.05 ? _softSteps : const [0], (k) {
      final du = k * su, dv = k * sv;
      if (r.width + 2 * du <= 0 || r.height + 2 * dv <= 0) return null;
      return RRect.fromRectXY(
        Rect.fromLTRB(r.left - du, r.top - dv, r.right + du, r.bottom + dv),
        math.max(0, rx + du),
        math.max(0, ry + dv),
      );
    });
    canvas.restore();
  }

  /// An oval shadow [w] by 48 around the origin of [plane], [round] (0.5 an
  /// ellipse, less a rounded rectangle).
  void _shadow(
    Canvas canvas,
    Matrix4 plane,
    double w,
    double round,
    double opacity,
    double sigma,
  ) {
    final shadow = look.shadow;
    _soft(
      canvas,
      plane,
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w, height: 48),
        Radius.elliptical(round * w, round * 48),
      ),
      shadow.withValues(alpha: shadow.a * clamp01(opacity)),
      sigma,
    );
  }

  /// The document's shadow, straight under it. Standing, a soft oval on the
  /// floor at its foot; lying, as large as the document itself.
  void _paintDocumentShadow(Canvas canvas, Matrix4 m, StagePose p) {
    final doc = scene.document;
    final cw = doc.standWidth, ch = doc.standHeight, q = doc.quarter;
    final sD = math.sin(p[Pose.drx] * degree);
    const sx = _StageShadows.lightSide,
        sw = _StageShadows.width,
        sd = _StageShadows.depth;

    // As wide as it is in the floor's plane now.
    double fw, fdp, off = 0;
    if (doc.opens) {
      final k = p[Pose.open] / 180;
      fw = cw + (doc.size.width - cw) * p[Pose.turn];
      fdp =
          doc.size.width + (2 * q - doc.size.width) * p[Pose.turn] + 2 * q * k;
      off = -q * p[Pose.turn] * (1 - k);
    } else {
      // A card turning over is as wide as its shadow: never quite nothing.
      final flat = math.max(0.1, math.cos(p[Pose.flip] * degree).abs());
      fw = cw * (1 - (1 - flat) * sD);
      fdp = ch;
    }
    final across = sw * (fw / cw + ((fw + 18) / (cw * 1.1) - fw / cw) * sD);
    _shadow(
      canvas,
      m.clone()
        ..translateByDouble(
          p[Pose.dx] + sx,
          0,
          p[Pose.dz] + 6 * (1 - sD) + (off - 3) * sD,
          1,
        )
        ..rotateX(90 * degree)
        ..scaleByDouble(across, sd * (1 + ((fdp + 18) / 48 - 1) * sD), 1, 1),
      cw * 1.1,
      0.5 - 0.38 * sD,
      // Pressed against the device's back and lying under its shadow in
      // the picture, the two throw one shadow: the device's, as wide as the
      // pair (see [_paintDeviceShadow]).
      clamp01(p[Pose.da]) * (1 - _pairShadow(m, p)),
      _StageShadows.softness * p[Pose.zoom] * across,
    );
  }

  /// How far the document, pressed against the device's back, throws its
  /// shadow into the device's in the picture (0 to 1): from the side the
  /// two lie apart, seen from the front one behind the other. Then the
  /// pair throws one shadow, so the two never add up into a darker patch
  /// that changes as the view turns. It follows the view, which turns
  /// slowly, not the press, which comes on in a few frames.
  double _pairShadow(Matrix4 m, StagePose p) {
    final press = clamp01(p[Pose.press]);
    if (press <= 0) return 0;
    final s = m.storage;
    final dx = p[Pose.dx] - p[Pose.px], dz = p[Pose.dz] - p[Pose.pz];
    final apart = math.sqrt(
      math.pow(s[0] * dx + s[8] * dz, 2) + math.pow(s[1] * dx + s[9] * dz, 2),
    );
    final size = scene.deviceWidth * 0.6 * p[Pose.zoom];
    return press * (1 - seg(apart, 0.15 * size, size));
  }

  /// The device's shadow: a device lying high in the air throws a wider,
  /// softer and lighter one.
  void _paintDeviceShadow(Canvas canvas, Matrix4 m, StagePose p, double share) {
    if (p[Pose.pa] * share <= stageInvisible) return;
    final sP = math.sin(p[Pose.prx] * degree),
        sD = math.sin(p[Pose.drx] * degree);
    const sx = _StageShadows.lightSide,
        sw = _StageShadows.width,
        sd = _StageShadows.depth;
    final hz = scene.hoverHeight;
    final high = 1 + sP * clamp01((-p[Pose.py] - hz) / hz) * 1.1;
    // With the document pressed against its back: the pair's one shadow,
    // as wide as the wider of the two.
    final own = scene.deviceWidth * 1.2;
    final pair =
        _pairShadow(m, p) *
        clamp01(p[Pose.da]) *
        math.max(0.0, scene.document.standWidth * 1.1 - own);
    _shadow(
      canvas,
      m.clone()
        ..translateByDouble(
          p[Pose.px] + sx,
          -(scene.document.thick + 1) * sD * sP,
          p[Pose.pz] + 6 * (1 - sP),
          1,
        )
        ..rotateY(p[Pose.pry] * degree)
        ..rotateX(90 * degree)
        ..scaleByDouble(
          sw * high,
          sd * (1 + (scene.deviceHeight * 1.04 / 48 - 1) * sP) * high,
          1,
          1,
        ),
      own + pair,
      0.5 - 0.3 * sP,
      clamp01(p[Pose.pa]) * share / (high * high),
      _StageShadows.softness * high * sw * high * p[Pose.zoom],
    );
  }

  /// The two rings that go out from the spot that reads, facing the viewer,
  /// behind the document.
  void _paintRings(Canvas canvas, Matrix4 m, StagePose p) {
    final pulse = p[Pose.pulse];
    if (pulse < 0) return;
    final times = scene.chip;
    final spot = projector(m)(
      p[Pose.px],
      p[Pose.py] + scene.spotY,
      p[Pose.pz] - StageScene.thickness / 2 - scene.document.thick / 2,
    );
    final color = Color.lerp(_blue, _green, clamp01(p[Pose.ok]))!;
    for (var i = 0; i < 2; i++) {
      final f = (pulse - i * times.ringGap) / times.ringDuration;
      if (f < 0 || f > 1) continue;
      final scale = (0.3 + 0.9 * f) * p[Pose.zoom];
      canvas.drawCircle(
        spot,
        (52 - 1.25) * scale,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * scale
          ..color = color.withValues(alpha: 0.8 * (1 - f)),
      );
    }
  }

  /// Whether a layer laid out with [m] shows its front to the viewer.
  static bool facesViewer(Matrix4 m) => m.storage[10] > 0;

  /// The zone on the faces: blue while the camera looks, sweeping once,
  /// green once read.
  ScanZoneLook _zone(StagePose p) {
    final okc = clamp01(p[Pose.okc]);
    final sweep = p[Pose.sweep];
    final smooth = clamp01(sweep);
    return ScanZoneLook(
      color: Color.lerp(_blue, _green, okc)!,
      tint: 0.08 + 0.2 * okc,
      bandAt: -0.22 + 1.22 * smooth * smooth * (3 - 2 * smooth),
      bandOpacity: sweep > 0 && sweep < 1
          ? math.min(1, math.min(sweep / 0.15, (1 - sweep) / 0.15)) * 0.75
          : 0,
    );
  }

  /// A rounded slab filling [rect].
  static void _slab(Canvas canvas, Rect rect, double radius, Color color) =>
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(radius)),
        Paint()..color = color,
      );

  /// The shadow a leaf throws on what lies under it while it is off the
  /// floor, [rect] in [plane].
  void _leafShadow(
    Canvas canvas,
    Matrix4 plane,
    Rect rect,
    double opacity,
    double zoom,
  ) {
    if (opacity <= 0.01) return;
    final shadow = look.shadow;
    _soft(
      canvas,
      plane,
      RRect.fromRectAndRadius(rect, const Radius.circular(10)),
      shadow.withValues(alpha: math.min(1, shadow.a * 1.6) * opacity),
      _StageShadows.softness * 0.6 * zoom,
    );
  }

  void _paintDocument(Canvas canvas, Matrix4 m, StagePose p, double float) {
    final da = clamp01(p[Pose.da]);
    if (da <= stageInvisible) return;
    final d = m.clone()
      ..translateByDouble(p[Pose.dx], p[Pose.dy] + float, p[Pose.dz], 1)
      ..rotateX(p[Pose.drx] * degree);
    final doc = scene.document.size;
    paintFaded(
      canvas,
      // Open, it is two pages wide.
      _around(
        d,
        math.sqrt(4 * doc.width * doc.width + doc.height * doc.height),
      ),
      da,
      () => scene.document.opens
          ? _paintPassport(canvas, d, p)
          : _paintCard(canvas, d, p),
    );
  }

  /// A card: one leaf with two faces and its edge, turned over sideways
  /// (round its short axis) and lifted while it turns.
  void _paintCard(Canvas canvas, Matrix4 d, StagePose p) {
    final doc = scene.document;
    final cw = doc.standWidth, ch = doc.standHeight, thick = doc.thick;
    final sD = math.sin(p[Pose.drx] * degree);
    final flip = p[Pose.flip];
    final up = math.sin(flip * degree).abs();
    final flat = math.max(0.1, math.cos(flip * degree).abs());
    final rect = Rect.fromCenter(center: Offset.zero, width: cw, height: ch);

    _leafShadow(
      canvas,
      d.clone()
        ..translateByDouble(0, 0, -0.6, 1)
        ..scaleByDouble(flat, 1, 1, 1),
      rect,
      up * sD,
      p[Pose.zoom],
    );

    final card = d.clone()
      ..translateByDouble(0, 0, up * 34 * sD, 1)
      ..rotateY(flip * degree);
    final front = card.clone()..translateByDouble(0, 0, thick / 2, 1);
    final back = card.clone()
      ..rotateY(180 * degree)
      ..translateByDouble(0, 0, thick / 2, 1);
    final zone = _zone(p);
    final frontKind = doc.turnsOver ? DocumentFaceKind.idCardFront : doc.face;
    void face(Matrix4 at, DocumentFaceKind kind) {
      if (!facesViewer(at)) return;
      enterPlane(canvas, at..translateByDouble(-cw / 2, -ch / 2, 0, 1));
      canvas.scale(cw / kind.size.width);
      DocumentFaces.paint(canvas, kind, zone: zone);
      canvas.restore();
    }

    void edge(double z) {
      enterPlane(canvas, card.clone()..translateByDouble(0, 0, z, 1));
      _slab(canvas, rect, 10, doc.edge);
      canvas.restore();
    }

    if (facesViewer(front)) {
      edge(-0.4);
      edge(0.4);
      face(front, frontKind);
    } else {
      edge(0.4);
      edge(-0.4);
      face(back, doc.face);
    }
  }

  /// The passport as a booklet: its back cover, the block of pages, a
  /// nearly empty page on top, and the front cover hinged at the spine, with
  /// its outside and its inside (the photo page) as two faces. Lying, its
  /// spine is in the middle with the pages beyond it, and the cover opens
  /// towards the viewer.
  void _paintPassport(Canvas canvas, Matrix4 d, StagePose p) {
    final doc = scene.document;
    final q = doc.quarter, w = doc.size.width, thick = doc.thick;
    final x = -w / 2;
    final o = p[Pose.open], k = o / 180;
    final sD = math.sin(p[Pose.drx] * degree);
    final scale = w / DocumentFaces.passportHalf.width;
    final half = Rect.fromLTWH(x, -q, w, 2 * q);
    final book = d.clone()
      ..translateByDouble(0, -q * p[Pose.turn], 0, 1)
      ..rotateZ(-90 * (1 + p[Pose.turn]) * degree);
    final zone = _zone(p);

    void flat(double z, void Function() draw) {
      enterPlane(canvas, book.clone()..translateByDouble(0, 0, z, 1));
      draw();
      canvas.restore();
    }

    void halfFace(Matrix4 at, void Function(Canvas) draw) {
      enterPlane(canvas, at);
      canvas.translate(x, 0);
      canvas.scale(scale);
      draw(canvas);
      canvas.restore();
    }

    final cover = book.clone()
      ..translateByDouble(0, -q, thick / 2 - thick * k, 1)
      ..rotateX(o * degree);
    final outside = cover.clone();
    final inside = cover.clone()
      ..translateByDouble(0, 0, -0.9, 1)
      ..rotateX(180 * degree)
      ..translateByDouble(0, -2 * q, 0, 1);

    void paintCover() {
      void slab() {
        enterPlane(canvas, cover.clone()..translateByDouble(0, 0, -0.45, 1));
        canvas.drawRRect(
          RRect.fromLTRBAndCorners(
            x,
            0,
            x + w,
            2 * q,
            topLeft: const Radius.circular(3),
            topRight: const Radius.circular(3),
            bottomLeft: const Radius.circular(10),
            bottomRight: const Radius.circular(10),
          ),
          Paint()..color = DocumentColors.passportBack,
        );
        canvas.restore();
      }

      if (facesViewer(outside)) {
        slab();
        halfFace(
          outside,
          (c) => DocumentFaces.paintPassportCoverHalf(c, word: look.coverWord),
        );
      } else {
        slab();
        if (facesViewer(inside)) {
          // The booklet lies with its spine towards the viewer, so the
          // photo page is drawn turned round to read the right way up.
          halfFace(inside, (c) {
            c.translate(
              DocumentFaces.passportHalf.width,
              DocumentFaces.passportHalf.height,
            );
            c.rotate(math.pi);
            DocumentFaces.paintPassportDataHalf(c, zone: zone);
          });
        }
      }
    }

    final top = book.clone()..translateByDouble(0, 0, 1.5, 1);
    if (!facesViewer(top)) {
      // From behind: the cover first, the back cover last.
      paintCover();
      flat(
        0.4,
        () => _slab(
          canvas,
          half.deflate(2.5),
          7,
          DocumentColors.passportPagesUpper,
        ),
      );
      flat(
        -0.9,
        () => _slab(
          canvas,
          half.deflate(2.5),
          7,
          DocumentColors.passportPagesLower,
        ),
      );
      flat(-2, () => _slab(canvas, half, 9, DocumentColors.passportBack));
      final bk = book.clone()
        ..rotateY(180 * degree)
        ..translateByDouble(0, 0, thick / 2, 1);
      if (facesViewer(bk)) {
        enterPlane(canvas, bk);
        _slab(canvas, half, 9, DocumentColors.passportCover);
        canvas.restore();
      }
      return;
    }
    flat(-2, () => _slab(canvas, half, 9, DocumentColors.passportBack));
    flat(
      -0.9,
      () => _slab(
        canvas,
        half.deflate(2.5),
        7,
        DocumentColors.passportPagesLower,
      ),
    );
    flat(
      0.4,
      () => _slab(
        canvas,
        half.deflate(2.5),
        7,
        DocumentColors.passportPagesUpper,
      ),
    );
    enterPlane(canvas, top..translateByDouble(0, -q, 0, 1));
    canvas.translate(x, 0);
    canvas.scale(scale);
    DocumentFaces.paintPassportInsideHalf(canvas);
    canvas.restore();
    // Straight under the cover: it shortens as the cover stands up, and
    // falls on the other side once it is past upright.
    _leafShadow(
      canvas,
      book.clone()
        ..translateByDouble(0, -q, o < 90 ? 1.8 : -2.2, 1)
        ..scaleByDouble(1, math.cos(o * degree), 1, 1)
        ..translateByDouble(0, q, 0, 1),
      half,
      math.sin(o * degree) * sD,
      p[Pose.zoom],
    );
    paintCover();
  }

  /// A square in the picture round the origin of [at], wide enough for
  /// something [size] across (its diagonal) in any turn: a fading layer's
  /// bounds, so it is no larger than what fades.
  static Rect _around(Matrix4 at, double size) {
    final s = at.storage;
    final scale = math.sqrt(s[0] * s[0] + s[1] * s[1] + s[2] * s[2]);
    return Rect.fromCircle(
      center: Offset(s[12], s[13]),
      radius: size / 2 * scale + 12,
    );
  }

  Matrix4 _deviceAt(Matrix4 m, StagePose p, double float) => m.clone()
    ..translateByDouble(p[Pose.px], p[Pose.py] + float, p[Pose.pz], 1)
    ..rotateZ(p[Pose.prz] * degree)
    ..rotateY(p[Pose.pry] * degree)
    ..rotateX(p[Pose.prx] * degree);

  /// The device's outline, round its corners (five short runs each), as
  /// the canvas builds its side: the points in order, clockwise.
  late final List<Offset> _outline = () {
    final w = scene.deviceWidth, h = scene.deviceHeight;
    final r = math.min(scene.deviceRadius, math.min(w / 2, h / 2));
    final points = <Offset>[];
    void arc(double cx, double cy, double a0) {
      for (var i = 0; i <= 5; i++) {
        final a = (a0 + i * 18) * degree;
        points.add(Offset(cx + r * math.cos(a), cy + r * math.sin(a)));
      }
    }

    arc(w / 2 - r, -h / 2 + r, -90);
    arc(w / 2 - r, h / 2 - r, 0);
    arc(-w / 2 + r, h / 2 - r, 90);
    arc(-w / 2 + r, -h / 2 + r, 180);
    return points;
  }();

  /// The device's side: a wall round its outline, each run a flat quad,
  /// lighter where it faces up. Only the runs facing the viewer are drawn;
  /// the device is convex, so they never overlap. Seen exactly from its
  /// side it is one dark bar with straight ends.
  void _paintWalls(Canvas canvas, Matrix4 device) {
    const t = StageScene.thickness;
    final s = device.storage;
    final at = projector(device);
    final points = _outline;
    final paint = Paint();
    for (var i = 0; i < points.length; i++) {
      final a = points[i], b = points[(i + 1) % points.length];
      final d = b - a;
      final len = d.distance;
      if (len < 1e-6) continue;
      final u = d / len;
      // Outward, in the device's own plane: towards the viewer?
      final nx = u.dy, ny = -u.dx;
      if (s[2] * nx + s[6] * ny <= 0) continue;
      // A little longer at both ends, so neighbouring runs leave no seam.
      final a0 = a - u * 0.3, b0 = b + u * 0.3;
      final path = Path()
        ..moveTo(at(a0.dx, a0.dy, -t / 2).dx, at(a0.dx, a0.dy, -t / 2).dy)
        ..lineTo(at(b0.dx, b0.dy, -t / 2).dx, at(b0.dx, b0.dy, -t / 2).dy)
        ..lineTo(at(b0.dx, b0.dy, t / 2).dx, at(b0.dx, b0.dy, t / 2).dy)
        ..lineTo(at(a0.dx, a0.dy, t / 2).dx, at(a0.dx, a0.dy, t / 2).dy)
        ..close();
      final up = -u.dx;
      canvas.drawPath(
        path,
        paint
          ..color = HSLColor.fromAHSL(
            1,
            217,
            0.13,
            (21 + 7 * up) / 100,
          ).toColor(),
      );
    }
  }

  void _paintDevice(Canvas canvas, Matrix4 m, StagePose p, double float) {
    final pa = clamp01(p[Pose.pa]);
    if (pa <= stageInvisible) return;
    final w = scene.deviceWidth, h = scene.deviceHeight;
    const t = StageScene.thickness;
    final device = _deviceAt(m, p, float);
    final front = device.clone()..translateByDouble(0, 0, t / 2, 1);
    final back = device.clone()
      ..rotateY(180 * degree)
      ..translateByDouble(0, 0, t / 2, 1);
    paintFaded(canvas, _around(device, math.sqrt(w * w + h * h)), pa, () {
      _paintWalls(canvas, device);
      if (facesViewer(front)) {
        enterPlane(canvas, front..translateByDouble(-w / 2, -h / 2, 0, 1));
        _paintFront(canvas, p);
        canvas.restore();
      } else if (facesViewer(back)) {
        enterPlane(canvas, back..translateByDouble(-w / 2, -h / 2, 0, 1));
        _paintBack(canvas);
        canvas.restore();
      }
    });
  }

  /// The camera's look at the document in the camera introduction: four
  /// lines from the lens, under the lying device, to the corners of what it
  /// reads. Only while the device lies flat above it showing the camera.
  void _paintSightLines(Canvas canvas, Matrix4 m, StagePose p, double float) {
    final a =
        clamp01(p[Pose.cam]) *
        clamp01(p[Pose.framed]) *
        clamp01(p[Pose.ray]) *
        clamp01(1 - (90 - p[Pose.prx]) / 12) *
        clamp01(p[Pose.pa]);
    if (a <= stageInvisible) return;
    final at = projector(m);
    const t = StageScene.thickness;
    final lens = at(
      p[Pose.px] + scene.lens.dx,
      p[Pose.py] + float + t / 2 + 1,
      p[Pose.pz] + scene.lens.dy,
    );
    final aim = scene.aim;
    final y = -scene.document.thick - 1;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3 * p[Pose.zoom]
      ..color = Color.lerp(
        _blue,
        _green,
        clamp01(p[Pose.okc]),
      )!.withValues(alpha: 0.88 * a);
    for (final (i, j) in const [(-1, -1), (1, -1), (1, 1), (-1, 1)]) {
      canvas.drawLine(
        lens,
        at(StageScene.floorX + i * aim.width / 2, y, j * aim.height / 2),
        paint,
      );
    }
  }

  /// The back: dark, with the camera bump in its corner.
  void _paintBack(Canvas canvas) {
    final w = scene.deviceWidth, h = scene.deviceHeight, r = scene.deviceRadius;
    final shape = RRect.fromRectAndRadius(
      Offset.zero & Size(w, h),
      Radius.circular(r),
    );
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(w * 0.34, h), const [
          Color(0xFF2A2F37),
          Color(0xFF1B1F25),
        ]),
    );
    canvas.drawRRect(
      shape.deflate(0.75),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFF0C0D10),
    );
    _slab(
      canvas,
      const Rect.fromLTWH(8, 8, 40, 40),
      12,
      DocumentColors.phoneBody,
    );
    for (final c in const [Offset(20, 20), Offset(36, 36)]) {
      canvas.drawCircle(c, 7, Paint()..color = DocumentColors.phoneEdge);
      canvas.drawCircle(
        c,
        6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFF2F353E),
      );
    }
  }

  /// The front, from its top left corner: the body, and the screen with
  /// the app on it (the ring, Start, the system's sheet) and, over that, the
  /// camera.
  void _paintFront(Canvas canvas, StagePose p) {
    final w = scene.deviceWidth, h = scene.deviceHeight, r = scene.deviceRadius;
    final inset = scene.screenInset;
    final shape = RRect.fromRectAndRadius(
      Offset.zero & Size(w, h),
      Radius.circular(r),
    );
    canvas.drawRRect(shape, Paint()..color = DocumentColors.phoneBody);
    if (look.dark) {
      // A thin light rim, so the device does not sink into the background.
      canvas.drawRRect(
        shape.deflate(0.5),
        Paint()
          ..color = const Color(0x2EFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
    final tablet = scene.device == StageDevice.tablet;
    if (tablet) {
      canvas.drawCircle(
        Offset(w / 2, inset / 2),
        3,
        Paint()..color = const Color(0xFF05060A),
      );
    }
    final screen = Size(w - 2 * inset, h - 2 * inset);
    canvas.save();
    canvas.translate(inset, inset);
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        Offset.zero & screen,
        Radius.circular(scene.screenRadius),
      ),
    );
    canvas.drawRect(
      Offset.zero & screen,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, screen.height),
          _phoneScreen,
        ),
    );
    final tap = scene.tapToStart && !tablet;
    if (!hideRing) {
      final top = tablet
          ? h / 2 - inset - 23 - 6
          : (tap ? 29.0 : h / 2 - 4 - 23 - 6);
      canvas.save();
      canvas.translate(screen.width / 2 - 23, top);
      _paintRing(canvas, p);
      canvas.restore();
    }
    if (tap) _paintStart(canvas, p, screen);
    final cam = clamp01(p[Pose.cam]);
    if (cam > stageInvisible) {
      paintFaded(
        canvas,
        Offset.zero & screen,
        cam,
        () => _paintCamera(canvas, p, screen),
      );
    }
    final sel = clamp01(p[Pose.sel]);
    if (sel > stageInvisible) {
      paintFaded(
        canvas,
        Offset.zero & screen,
        sel,
        () => _paintSelfie(canvas, p, screen),
      );
    }
    final fok = clamp01(p[Pose.fok]);
    if (fok > stageInvisible) {
      paintFaded(canvas, Offset.zero & screen, fok, () {
        _paintSuccess(canvas, screen);
      });
    }
    if (!tablet) {
      final black = Paint()..color = _black;
      if (tap) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(screen.width / 2 - 13.5, 5, 27, 8.5),
            const Radius.circular(4.25),
          ),
          black,
        );
      } else {
        canvas.drawCircle(Offset(screen.width / 2, 9), 4, black);
      }
    }
    canvas.restore();
  }

  /// The drawn phone's screen from top to bottom: dark in dark mode.
  List<Color> get _phoneScreen => look.dark
      ? const [DocumentColors.phoneScreenTop, DocumentColors.phoneScreenBottom]
      : const [Color(0xFFFBFCFD), Color(0xFFEEF1F5)];

  /// The colour of the face check's marks: blue, turning green with
  /// [Pose.hok].
  static Color _faceColor(StagePose p) =>
      Color.lerp(_blue, _green, clamp01(p[Pose.hok]))!;

  /// The selfie camera on the screen: the person from the front in an oval,
  /// white turning green, the check under it. The picture slides in from
  /// the side as the device turns towards the person, so a device not
  /// pointed at them does not show them.
  void _paintSelfie(Canvas canvas, StagePose p, Size screen) {
    final box = Offset.zero & screen;
    canvas.drawRect(
      box,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, screen.height),
          _selfieScreen,
        ),
    );
    if (hideSelfie) return;
    final hok = clamp01(p[Pose.hok]);
    canvas.save();
    canvas.clipRect(box);
    canvas.translate(0.92 * screen.width * clamp01((90 - p[Pose.pry]) / 76), 0);
    // The drawing filling the screen, cut to it.
    _paintSelfieFilling(canvas, screen);
    canvas.restore();
    _paintSelfieOval(canvas, box, Color.lerp(_white, _green, hok)!);
    if (hok > 0) {
      canvas.save();
      canvas.translate(screen.width / 2, 0.84 * screen.height);
      canvas.scale(checkPop(hok));
      paintCheckBadge(canvas, checkBadgeRadius, hok);
      canvas.restore();
    }
  }

  /// The success screen: light, the app's green check ring in its middle.
  void _paintSuccess(Canvas canvas, Size screen) {
    canvas.drawRect(
      Offset.zero & screen,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, screen.height),
          _phoneScreen,
        ),
    );
    canvas.save();
    canvas.translate(screen.width / 2 - 23, screen.height / 2 - 23);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = YiviPalette.successMark;
    canvas.drawCircle(const Offset(23, 23), 19, stroke);
    canvas.drawPath(_ringTick, stroke);
    canvas.restore();
  }

  /// The face check between the device and the person: the fan of light
  /// from the selfie camera over the face, the line to the band, and the
  /// person with the band going down the face and the outline glowing.
  void _paintFace(
    Canvas canvas,
    Matrix4 m,
    StagePose p,
    double float,
    double headFloat,
  ) {
    final ha = clamp01(p[Pose.ha]);
    if (ha <= stageInvisible) return;
    final hw = scene.headWidth, hh = scene.headHeight, sb = scene.headScale;
    final color = _faceColor(p);
    final ox = p[Pose.hx] - hw / 2, oy = scene.headY + headFloat - hh / 2;
    final bo = clamp01(p[Pose.bo]), ro = clamp01(p[Pose.ro]);
    // Where the band is on the face: along the track, by how far down it
    // has come.
    const track = StageScene.faceTrack;
    final k = clamp01(p[Pose.beam]) * (track.length - 1);
    final n = math.min(track.length - 2, k.floor());
    final band = Offset.lerp(track[n], track[n + 1], k - n)!;
    if (bo > stageInvisible || ro > stageInvisible) {
      // The selfie camera, on the leaning device.
      const t = StageScene.thickness;
      final z = p[Pose.prz] * degree;
      final cx0 = (t / 2 + 0.5) * math.sin(p[Pose.pry] * degree);
      final cy0 = -scene.deviceHeight / 2 + scene.selfieY;
      final camera = Offset(
        p[Pose.px] + cx0 * math.cos(z) - cy0 * math.sin(z),
        p[Pose.py] + float + cx0 * math.sin(z) + cy0 * math.cos(z),
      );
      if (bo > stageInvisible) {
        final front = ox + 44 * sb;
        final y0 = oy + track.first.dy * sb, y1 = oy + track.last.dy * sb;
        enterPlane(canvas, m.clone()..translateByDouble(0, 0, 0.5, 1));
        canvas.drawPath(
          Path()
            ..moveTo(camera.dx, camera.dy)
            ..lineTo(front, y0)
            ..lineTo(front, y1)
            ..close(),
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(camera.dx, 0),
              Offset(math.max(front, camera.dx + 1), 0),
              [
                color.withValues(alpha: 0.30 * bo),
                color.withValues(alpha: 0.10 * bo),
                color.withValues(alpha: 0),
              ],
              const [0, 0.55, 1],
            ),
        );
        canvas.restore();
      }
      if (ro > stageInvisible) {
        enterPlane(canvas, m.clone()..translateByDouble(0, 0, 1, 1));
        canvas.drawLine(
          camera,
          Offset(ox + band.dx * sb, oy + band.dy * sb),
          Paint()
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round
            ..color = color.withValues(alpha: 0.7 * ro),
        );
        canvas.restore();
      }
    }

    // The person: a flat picture always facing the viewer, at their place,
    // narrowing a little from over the shoulder, the chin lifting about a
    // point under the jaw.
    final kv = clamp01(p[Pose.yaw] / StageScene.overYaw);
    final pivot = Offset(-hw / 2 + 0.62 * hw, -hh / 2 + 0.8 * hh);
    enterPlane(
      canvas,
      m.clone()
        ..translateByDouble(p[Pose.hx], scene.headY + headFloat, 0, 1)
        ..rotateY(-p[Pose.yaw] * degree)
        ..translateByDouble(pivot.dx, pivot.dy, 0, 1)
        ..rotateZ(2.6 * p[Pose.chin] * degree)
        ..scaleByDouble(1 - 0.06 * kv, 1, 1, 1)
        ..translateByDouble(-pivot.dx - hw / 2, -pivot.dy - hh / 2, 0, 1)
        ..scaleByDouble(sb, sb, 1, 1),
    );
    _paintFacePerson(
      canvas,
      // Redrawn in 60 steps of the turn, as the canvas does; each step's
      // outlines are made once.
      HeadShape((kv * 60).round() / 60),
      opacity: ha,
      blink: clamp01(p[Pose.blink]),
      band: band.dy,
      bandOpacity: 0.42 * ro,
      glow: clamp01(p[Pose.glow]),
      color: color,
    );
    canvas.restore();
  }

  /// The camera on the screen: the document between corner marks, and the
  /// check once read.
  void _paintCamera(Canvas canvas, StagePose p, Size screen) {
    canvas.drawRect(
      Offset.zero & screen,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, screen.height),
          const [
            DocumentColors.phoneScreenTop,
            DocumentColors.phoneScreenBottom,
          ],
        ),
    );
    if (hideCamera) return;
    final doc = scene.document;
    final s = scene.previewScale;
    canvas.save();
    canvas.translate(screen.width / 2, screen.height / 2);
    canvas.save();
    canvas.translate(p[Pose.pvx], p[Pose.pvy]);
    canvas.scale(s * doc.faceScale);
    canvas.translate(-doc.face.size.width / 2, -doc.face.size.height / 2);
    DocumentFaces.paint(canvas, doc.face, zone: _zone(p));
    canvas.restore();
    final framed = clamp01(p[Pose.framed]);
    if (framed > 0) {
      canvas.save();
      canvas.scale(1.25 - 0.25 * framed);
      paintCornerMarks(
        canvas,
        Size(doc.size.width * s + 10, doc.size.height * s + 10),
        Color.lerp(
          _white,
          _green,
          clamp01(p[Pose.okc]),
        )!.withValues(alpha: framed),
      );
      canvas.restore();
    }
    final chk = clamp01(p[Pose.chk]);
    if (chk > 0) {
      final okc = clamp01(p[Pose.okc]);
      canvas.scale(checkPop(okc));
      paintCheckBadge(canvas, checkBadgeRadius, chk);
    }
    canvas.restore();
  }

  /// The app's progress ring on its 46 grid: green on a soft blue track; in
  /// it the waves while waiting, the percentage while reading, the check
  /// when done.
  void _paintRing(Canvas canvas, StagePose p) {
    final fill = ringFill(p);
    _paintProgressRing(
      canvas,
      progress: clamp01(p[Pose.p]),
      done: clamp01(p[Pose.ok]),
      waves: fill.waves,
      percent: fill.percent,
      track: look.track,
      ink: look.ink,
      write: (text, opacity) => _write(
        canvas,
        text,
        const Offset(23, 23.4),
        size: 11,
        color: look.ink,
        opacity: opacity,
      ),
    );
  }

  /// Start, the touch mark on it, and the system's sheet over the lower
  /// part of the screen.
  void _paintStart(Canvas canvas, StagePose p, Size screen) {
    final down = p[Pose.down];
    final sb = clamp01(p[Pose.sb]);
    if (sb > 0) {
      const button = Rect.fromLTWH(8, 159, 72, 21);
      canvas.save();
      canvas.translate(screen.width / 2, button.center.dy);
      canvas.scale(1 - 0.05 * down);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: screen.width - 16,
            height: 21,
          ),
          const Radius.circular(4.5),
        ),
        Paint()
          ..color = Color.lerp(
            _startButton,
            _black,
            0.14 * down,
          )!.withValues(alpha: sb),
      );
      _write(
        canvas,
        look.startLabel,
        Offset.zero,
        size: 7.5,
        color: _white,
        opacity: sb,
        label: true,
      );
      canvas.restore();
    }
    final touch = p[Pose.tch];
    if (touch > 0) {
      final at = Offset(screen.width / 2, screen.height - 21);
      final r = 14 * (1.25 - 0.4 * down);
      _paintSoftCircle(
        canvas,
        at.translate(0, 2),
        r,
        _black.withValues(alpha: 0.25 * touch),
        3,
      );
      canvas.drawCircle(
        at,
        r,
        Paint()..color = _white.withValues(alpha: 0.6 * touch),
      );
      canvas.drawCircle(
        at,
        r + 0.75,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = _black.withValues(alpha: 0.28 * touch),
      );
    }
    final sheet = p[Pose.sheet];
    if (sheet > 0) _paintSheet(canvas, p, screen, sheet);
  }

  /// The system's scan sheet, the app dimmed behind it.
  void _paintSheet(Canvas canvas, StagePose p, Size screen, double up) {
    final dark = look.dark;
    final middle = screen.width / 2;
    canvas.drawRect(
      Offset.zero & screen,
      Paint()..color = _black.withValues(alpha: 0.28 * clamp01(up)),
    );
    const height = 96.0;
    final top = screen.height - 3 - height + (1 - up) * height * 1.08;
    canvas.save();
    canvas.translate(0, top);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(3, 0, screen.width - 6, height),
        const Radius.circular(14),
      ),
      Paint()..color = dark ? const Color(0xFF2A2D33) : _white,
    );
    _write(
      canvas,
      look.sheetTitle,
      Offset(middle, 12.75),
      size: 7.5,
      weight: FontWeight.w600,
      color: dark ? const Color(0xFFA3ACB8) : const Color(0xFF6B7280),
    );
    final icon = dark ? const Color(0xFF7FB0FF) : _blue;
    final done = clamp01(p[Pose.ok]);
    canvas.save();
    canvas.translate(middle - 19, 21.5);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawCircle(const Offset(19, 19), 16.5, stroke..color = icon);
    if (done < 1) {
      canvas.drawPath(
        _sheetGlyph,
        stroke..color = icon.withValues(alpha: 1 - done),
      );
    }
    if (done > 0) {
      canvas.drawPath(
        _sheetTick,
        stroke
          ..strokeWidth = 2.6
          ..color = YiviPalette.successMark.withValues(alpha: done),
      );
    }
    canvas.restore();
    canvas.translate(middle, 73.25);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 66, height: 17.5),
        const Radius.circular(6),
      ),
      Paint()..color = dark ? const Color(0xFF3C4048) : const Color(0xFFE9EBEF),
    );
    _write(
      canvas,
      look.sheetCancel,
      Offset.zero,
      size: 7.5,
      weight: FontWeight.w600,
      color: look.ink,
    );
    canvas.restore();
  }

  /// The sheet's symbol (a phone between waves) and its check, on a 38
  /// grid.
  static final Path _sheetGlyph = Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(14.5, 10, 9, 18),
        const Radius.circular(2),
      ),
    )
    ..moveTo(27, 14.5)
    ..relativeArcToPoint(const Offset(0, 9), radius: const Radius.circular(6.5))
    ..moveTo(11, 14.5)
    ..relativeArcToPoint(
      const Offset(0, 9),
      radius: const Radius.circular(6.5),
      clockwise: false,
    );
  static final Path _sheetTick = Path()
    ..moveTo(12.5, 19.5)
    ..relativeLineTo(4.5, 4.5)
    ..relativeLineTo(8.5, -9);

  /// Draws [text] with its middle at [at]. Only words at full strength are
  /// kept: the others are on their way in or out.
  void _write(
    Canvas canvas,
    String text,
    Offset at, {
    required double size,
    required Color color,
    FontWeight weight = FontWeight.w700,
    double opacity = 1,
    bool label = false,
  }) {
    if (opacity <= 0) return;
    TextPainter make(Color c) => TextPainter(
      text: TextSpan(
        text: text,
        style: (label ? look.labelFont : look.font).copyWith(
          fontSize: size,
          fontWeight: weight,
          height: 1,
          color: c,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final painter = opacity >= 1
        ? _texts.putIfAbsent((text, size, label, color), () => make(color))
        : make(color.withValues(alpha: color.a * opacity));
    painter.paint(canvas, at - painter.size.center(Offset.zero));
    if (opacity < 1) painter.dispose();
  }

  @override
  bool shouldRepaint(DocumentStagePainter old) =>
      old.scene != scene ||
      old.look != look ||
      old.hideCamera != hideCamera ||
      old.hideRing != hideRing ||
      old.hideSelfie != hideSelfie ||
      old.pose != pose;
}

/// The arms of the drawn camera screen's corner marks, and the radius of
/// its check badge, before the scale of the screen.
const double cornerMarkArm = 11;
const double checkBadgeRadius = 13;

/// Four corner marks at the corners of a box of [size] around the origin:
/// arms of [cornerMarkArm], 2 wide, rounded 3 (the drawn camera screen's).
void paintCornerMarks(
  Canvas canvas,
  Size size,
  Color color, {
  double arm = cornerMarkArm,
  double width = 2,
  double radius = 3,
}) {
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;
  final w = size.width / 2 - width / 2;
  final h = size.height / 2 - width / 2;
  final path = Path();
  for (final (dx, dy) in const [
    (1.0, 1.0),
    (-1.0, 1.0),
    (1.0, -1.0),
    (-1.0, -1.0),
  ]) {
    final x = -dx * w;
    final y = -dy * h;
    path
      ..moveTo(x, y + dy * (arm - width / 2))
      ..lineTo(x, y + dy * radius)
      ..quadraticBezierTo(x, y, x + dx * radius, y)
      ..lineTo(x + dx * (arm - width / 2), y);
  }
  canvas.drawPath(path, paint);
}

final Path _badgeTick = Path()
  ..moveTo(-4, 0.4)
  ..relativeLineTo(2.7, 2.7)
  ..lineTo(4, -2.4);

/// The green badge with a white check, [radius] around the origin (the tick
/// drawn for [checkBadgeRadius] and scaled).
void paintCheckBadge(Canvas canvas, double radius, double opacity) {
  _paintSoftCircle(
    canvas,
    Offset(0, 2 * radius / checkBadgeRadius),
    radius,
    const Color(0xFF000000).withValues(alpha: 0.3 * opacity),
    3 * radius / checkBadgeRadius,
  );
  canvas.drawCircle(
    Offset.zero,
    radius,
    Paint()..color = DocumentColors.scanGreen.withValues(alpha: opacity),
  );
  canvas.save();
  canvas.scale(radius / checkBadgeRadius);
  canvas.drawPath(
    _badgeTick,
    Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );
  canvas.restore();
}

/// The NFC waves in the ring, on the ring's 46 grid.
final Path _waves = Path()
  ..moveTo(20, 20)
  ..relativeArcToPoint(const Offset(0, 6), radius: const Radius.circular(4.2))
  ..moveTo(23.5, 17.3)
  ..relativeArcToPoint(const Offset(0, 11.4), radius: const Radius.circular(8))
  ..moveTo(27, 14.8)
  ..relativeArcToPoint(
    const Offset(0, 16.4),
    radius: const Radius.circular(11.6),
  );

/// The share of the ring the spinner's arc covers.
const _spinnerArc = 0.22;

/// The check in the ring, on the ring's 46 grid.
final Path _ringTick = Path()
  ..moveTo(15.5, 23.6)
  ..relativeLineTo(5, 5)
  ..lineTo(31, 18);

/// The app's progress ring on its 46 grid, from its top left: the track,
/// the green arc at [progress], the waves (opacity [waves]), the percentage
/// ([write], opacity [percent]) and the check ([done]). [stroke] is the
/// width of the track and the arc. With [spin] the green arc gives way to a
/// short [spinner] arc at [turn] (0–1 of a full turn): waiting for NFC.
void _paintProgressRing(
  Canvas canvas, {
  required double progress,
  required double done,
  required double waves,
  required double percent,
  required Color track,
  required Color ink,
  required void Function(String text, double opacity) write,
  double stroke = 3.5,
  double spin = 0,
  double turn = 0,
  Color spinner = const Color(0x00000000),
}) {
  const middle = Offset(23, 23);
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  canvas.drawCircle(
    middle,
    19,
    paint
      ..strokeWidth = stroke
      ..color = track,
  );
  final arc = 1 - clamp01(spin);
  if (progress > stageInvisible && arc > 0) {
    canvas.drawArc(
      Rect.fromCircle(center: middle, radius: 19),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      paint..color = YiviPalette.successMark.withValues(alpha: arc),
    );
  }
  if (spin > 0) {
    canvas.drawArc(
      Rect.fromCircle(center: middle, radius: 19),
      -math.pi / 2 + 2 * math.pi * turn,
      2 * math.pi * _spinnerArc,
      false,
      paint..color = spinner.withValues(alpha: clamp01(spin)),
    );
  }
  if (waves > 0) {
    canvas.drawPath(
      _waves,
      paint
        ..strokeWidth = 2
        ..color = ink.withValues(alpha: clamp01(waves)),
    );
  }
  if (percent > 0) write("${(progress * 100).round()}%", clamp01(percent));
  if (done > 0) {
    canvas.drawPath(
      _ringTick,
      paint
        ..strokeWidth = 3
        ..color = YiviPalette.successMark.withValues(alpha: clamp01(done)),
    );
  }
}

/// The stage, drawn at [pose] (read each frame), as large as it is given.
/// Purely decorative: it has no semantics.
class DocumentStage extends StatelessWidget {
  const DocumentStage({
    required this.scene,
    required this.pose,
    required this.look,
    this.now,
    this.drop,
    this.repaint,
    this.hideCamera = false,
    this.hideRing = false,
    this.hideSelfie = false,
    super.key,
  });

  final StageScene scene;
  final StagePose Function() pose;
  final StageLook look;
  final double Function()? now;
  final double Function()? drop;
  final Listenable? repaint;
  final bool hideCamera;
  final bool hideRing;

  /// The selfie camera's picture, its oval and its check have left the
  /// drawn screen (Start: they grow into the face check's cover).
  final bool hideSelfie;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: DocumentStagePainter(
          scene: scene,
          pose: pose,
          look: look,
          now: now,
          drop: drop,
          hideCamera: hideCamera,
          hideRing: hideRing,
          hideSelfie: hideSelfie,
          repaint: repaint,
        ),
      ),
    ),
  );
}

/// What the progress ring shows of the read at [p]: the waves while it
/// waits, the percentage while it reads.
({double waves, double percent}) ringFill(StagePose p) {
  final reading = p[Pose.rd] > 0.5;
  final ok = p[Pose.ok];
  return (
    waves: reading || ok > 0 ? 0.0 : 1.0,
    percent: reading ? clamp01(1 - ok * 2) : 0.0,
  );
}

/// The progress ring at a moment: on the drawn screen, on its way out, or
/// large in the sheet while the chip is read. In the page's points.
@immutable
class StageRing {
  const StageRing({
    required this.middle,
    required this.diameter,
    required this.stroke,
    required this.fontSize,
    required this.progress,
    required this.done,
    required this.waves,
    required this.percent,
    this.opacity = 1,
    this.spin = 0,
    this.turn = 0,
  });

  final Offset middle;
  final double diameter;

  /// The width of the track and the arc, and the size of the percentage,
  /// on the ring's 46 grid.
  final double stroke;
  final double fontSize;

  /// As [_paintProgressRing].
  final double progress;
  final double done;
  final double waves;
  final double percent;

  /// The whole ring: less than 1 while it fades in at its place.
  final double opacity;

  /// As [_paintProgressRing]: the spinner instead of the green arc (1)
  /// while the read waits for NFC, and where it is.
  final double spin;
  final double turn;
}

/// Paints the [StageRing] [ring] gives, if any.
class StageRingPainter extends CustomPainter {
  StageRingPainter(this.ring, {required this.look, super.repaint});

  final StageRing? Function() ring;
  final StageLook look;

  @override
  void paint(Canvas canvas, Size size) {
    final r = ring();
    if (r == null || r.opacity <= 0) return;
    canvas.save();
    if (r.opacity < 1) {
      canvas.saveLayer(
        null,
        Paint()..color = Color.fromRGBO(0, 0, 0, clamp01(r.opacity)),
      );
    }
    canvas.translate(
      r.middle.dx - r.diameter / 2,
      r.middle.dy - r.diameter / 2,
    );
    canvas.scale(r.diameter / 46);
    _paintProgressRing(
      canvas,
      progress: r.progress,
      done: r.done,
      waves: r.waves,
      percent: r.percent,
      track: look.track,
      ink: look.ink,
      stroke: r.stroke,
      spin: r.spin,
      turn: r.turn,
      spinner: look.spinner,
      write: (text, opacity) {
        final painter = TextPainter(
          text: TextSpan(
            text: text,
            style: look.labelFont.copyWith(
              fontSize: r.fontSize,
              height: 1,
              color: look.ink.withValues(alpha: opacity),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        painter.paint(
          canvas,
          const Offset(23, 23) - painter.size.center(Offset.zero),
        );
        painter.dispose();
      },
    );
    if (r.opacity < 1) canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(StageRingPainter old) =>
      old.ring != ring || old.look != look;
}

/// The outlines of a [HeadShape], made once per step of the turn.
class _HeadPaths {
  _HeadPaths(HeadShape shape)
    : profile = shape.profile,
      skin = shape.skin,
      hair = shape.hair,
      neck = Path.combine(
        PathOperation.intersect,
        shape.skin,
        Path()..addRect(const Rect.fromLTRB(-8, -8, 164, 164)),
      );

  final Path profile;
  final Path skin;
  final Path hair;

  /// The skin above the chest: under the top, it ends where the fade
  /// towards the chest starts (so the two never show through each other).
  final Path neck;

  static final _made = <double, _HeadPaths>{};
  static _HeadPaths of(HeadShape shape) =>
      _made.putIfAbsent(shape.t, () => _HeadPaths(shape));
}

/// The face check's person in profile on the 156 by 200 grid of
/// [HeadShape], at [opacity], fading out towards the chest: skin, top,
/// hair, ear, the eye (closing with [blink]) and brow, the mouth, the band
/// at [band] (clipped to the head) and the face's outline glowing at
/// [glow], both in [color].
///
/// Without a layer: the fade towards the chest is in the fills of the two
/// things there, the skin (cut off under the top) and the top; only a
/// person not fully there yet ([opacity] under 1) takes one.
void _paintFacePerson(
  Canvas canvas,
  HeadShape shape, {
  required double opacity,
  required double blink,
  required double band,
  required double bandOpacity,
  required double glow,
  required Color color,
}) {
  const box = Rect.fromLTWH(0, 0, 156, 200);
  final t = shape.t;
  final paths = _HeadPaths.of(shape);
  final layer = opacity < 0.999;
  if (layer) {
    canvas.saveLayer(
      box.inflate(8),
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: opacity),
    );
  }
  // Fading out towards the chest: solid to 80% of the way down, gone by
  // 99%.
  Paint fading(Color c) => Paint()
    ..shader = ui.Gradient.linear(
      Offset.zero,
      const Offset(0, 200),
      [c, c, c.withValues(alpha: 0)],
      const [0, 0.8, 0.99],
    );
  canvas.drawPath(paths.neck, fading(DocumentColors.personLightest));
  canvas.drawPath(HeadShape.top, fading(DocumentColors.personMid));
  canvas.drawPath(paths.hair, Paint()..color = DocumentColors.personDark);
  canvas.drawOval(
    Rect.fromCenter(center: Offset(shape.earX, 90), width: 12, height: 19),
    Paint()..color = DocumentColors.personLight,
  );
  final features = clamp01(1 - 1.5 * t);
  if (features > 0) {
    canvas.save();
    canvas.translate(-3 * t, 0);
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(53.5, 71),
        width: 5.4,
        height: 6.8 * (1 - 0.88 * blink),
      ),
      Paint()..color = DocumentColors.personDarkest.withValues(alpha: features),
    );
    canvas.drawPath(
      _brow,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..color = DocumentColors.personDark.withValues(alpha: features),
    );
    canvas.restore();
  }
  final mouth = clamp01(1 - 1.2 * t);
  if (mouth > 0) {
    final x = shape.f(39);
    canvas.drawLine(
      Offset(x, 111),
      Offset(x + shape.mouthLength, 111),
      Paint()
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..color = DocumentColors.personMouth.withValues(alpha: mouth),
    );
  }
  if (bandOpacity > stageInvisible) {
    // The soft band, 76 by 20 softened by 3, cut to the head.
    canvas.save();
    canvas.clipPath(paths.skin);
    _paintSoftShape(canvas, color.withValues(alpha: bandOpacity), _softSteps, (
      k,
    ) {
      final g = 3 * k;
      if (20 + 2 * g <= 0) return null;
      return RRect.fromLTRBR(
        -g,
        band - 10 - g,
        76 + g,
        band + 10 + g,
        Radius.zero,
      );
    });
    canvas.restore();
  }
  if (glow > stageInvisible) {
    final line = paths.profile;
    // The glow: the outline 3.2 wide softened by 2.5 (as a blur of it
    // falls off: at most 48% strong, on the line), then the line itself.
    _paintSoftly(canvas, color.withValues(alpha: 0.9 * 0.478 * glow), _glow, (
      width,
      paint,
    ) {
      canvas.drawPath(
        line,
        paint
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = width,
      );
    });
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 3.2
        ..color = color.withValues(alpha: glow),
    );
  }
  if (layer) canvas.restore();
}

/// The widths of the glow's strokes, widest first: where a 3.2 wide line
/// softened by 2.5 has fallen to each twelfth of its strength.
const _glow = <double>[
  13.43,
  10.88,
  9.46,
  8.39,
  7.49,
  6.68,
  5.93,
  5.19,
  4.45,
  3.66,
  2.77,
  1.56,
];

/// The person's brow, on [HeadShape]'s grid.
final Path _brow = Path()
  ..moveTo(48, 63.5)
  ..quadraticBezierTo(53, 60.5, 58, 63);

/// The selfie camera's dark screen, from top to bottom.
const _selfieScreen = [Color(0xFF39424E), Color(0xFF262D36)];

/// The person of [_paintSelfiePerson] (88 by 190) filling [size], centred,
/// from the canvas's origin.
void _paintSelfieFilling(Canvas canvas, Size size) {
  final scale = math.max(size.width / 88, size.height / 190);
  canvas.translate(
    (size.width - 88 * scale) / 2,
    (size.height - 190 * scale) / 2,
  );
  canvas.scale(scale);
  _paintSelfiePerson(canvas);
}

/// The oval the face goes in, on the selfie camera's screen [box].
void _paintSelfieOval(Canvas canvas, Rect box, Color color) => canvas.drawOval(
  Rect.fromLTWH(
    box.left + 0.14 * box.width,
    box.top + 0.17 * box.height,
    0.72 * box.width,
    0.47 * box.height,
  ),
  Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..color = color,
);

/// The selfie camera's picture of the person from the front, on an 88 by
/// 190 grid.
void _paintSelfiePerson(Canvas canvas) {
  Paint fill(Color c) => Paint()..color = c;
  Paint line(Color c, double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..color = c;
  canvas.drawPath(
    Path()
      ..moveTo(2, 190)
      ..quadraticBezierTo(2, 140, 34, 131)
      ..lineTo(54, 131)
      ..quadraticBezierTo(86, 140, 86, 190)
      ..close(),
    fill(DocumentColors.personMid),
  );
  canvas.drawPath(
    Path()
      ..moveTo(34, 100)
      ..lineTo(54, 100)
      ..lineTo(54, 130)
      ..quadraticBezierTo(44, 139, 34, 130)
      ..close(),
    fill(DocumentColors.personLight),
  );
  for (final x in const [19.5, 68.5]) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, 82), width: 8, height: 14),
      fill(DocumentColors.personLight),
    );
  }
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(44, 79), width: 48, height: 60),
    fill(DocumentColors.personLightest),
  );
  canvas.drawPath(
    Path()
      ..moveTo(19, 78)
      ..quadraticBezierTo(15, 44, 44, 42)
      ..quadraticBezierTo(73, 44, 69, 78)
      ..quadraticBezierTo(66, 60, 54, 57)
      ..quadraticBezierTo(40, 62, 28, 57)
      ..quadraticBezierTo(21, 62, 19, 78)
      ..close(),
    fill(DocumentColors.personDark),
  );
  for (final x in const [35.5, 52.5]) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, 80), width: 5.2, height: 6.4),
      fill(DocumentColors.personDarkest),
    );
  }
  canvas.drawPath(
    Path()
      ..moveTo(31, 73.5)
      ..quadraticBezierTo(35.5, 71, 40, 73.5)
      ..moveTo(48, 73.5)
      ..quadraticBezierTo(52.5, 71, 57, 73.5),
    line(DocumentColors.personDark, 2),
  );
  canvas.drawLine(
    const Offset(44, 82),
    const Offset(44, 90),
    line(DocumentColors.personLight, 2),
  );
  canvas.drawLine(
    const Offset(39, 97),
    const Offset(49, 97),
    line(DocumentColors.personMouth, 2.2),
  );
}

/// The face check's dark cover at a moment: the drawn screen of the turned
/// device, lifted off and growing over the sheet. In the page's points.
@immutable
class StageCover {
  const StageCover({
    required this.middle,
    required this.size,
    required this.radius,
    required this.ex,
    required this.ey,
    required this.picture,
    required this.shift,
  });

  /// Its middle, size, corners and two axes (the screen's slant; straight
  /// once it covers the sheet).
  final Offset middle;
  final Size size;
  final double radius;
  final Offset ex;
  final Offset ey;

  /// The selfie camera's picture and oval on it: their opacity, and how far
  /// the picture is slid aside (a share of the width).
  final double picture;
  final double shift;
}

/// Paints the [StageCover] [cover] gives, if any.
class StageCoverPainter extends CustomPainter {
  StageCoverPainter(this.cover, {super.repaint});

  final StageCover? Function() cover;

  @override
  void paint(Canvas canvas, Size size) {
    final c = cover();
    if (c == null) return;
    final box = Rect.fromCenter(
      center: Offset.zero,
      width: c.size.width,
      height: c.size.height,
    );
    canvas.save();
    canvas.translate(c.middle.dx, c.middle.dy);
    canvas.transform(
      Float64List.fromList([
        c.ex.dx, c.ex.dy, 0, 0, //
        c.ey.dx, c.ey.dy, 0, 0,
        0, 0, 1, 0,
        0, 0, 0, 1,
      ]),
    );
    canvas.clipRRect(RRect.fromRectAndRadius(box, Radius.circular(c.radius)));
    canvas.drawRect(
      box,
      Paint()
        ..shader = ui.Gradient.linear(
          box.topCenter,
          box.bottomCenter,
          _selfieScreen,
        ),
    );
    if (c.picture > stageInvisible) {
      canvas.saveLayer(
        box,
        Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: c.picture),
      );
      canvas.save();
      canvas.translate(box.left + c.shift * box.width, box.top);
      _paintSelfieFilling(canvas, box.size);
      canvas.restore();
      _paintSelfieOval(canvas, box, const Color(0xFFFFFFFF));
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(StageCoverPainter old) => old.cover != cover;
}

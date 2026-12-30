part of "../document_stage_painter.dart";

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
    canvas.transform(slantedPlane(c.middle, c.ex, c.ey).storage);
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

part of "../document_stage_painter.dart";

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

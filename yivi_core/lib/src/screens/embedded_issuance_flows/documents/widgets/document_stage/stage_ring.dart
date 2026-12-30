part of "../document_stage_painter.dart";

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
    paintFaded(canvas, null, clamp01(r.opacity), () {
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
    });
    canvas.restore();
  }

  @override
  bool shouldRepaint(StageRingPainter old) =>
      old.ring != ring || old.look != look;
}

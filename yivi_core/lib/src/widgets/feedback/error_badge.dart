import "dart:math" as math;

import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../util/test_detection.dart";

/// The picture of an error: a red circle with a white exclamation mark. It
/// pops in, the mark shakes once, and thin rings ripple out of it three
/// times before it rests, so the screen settles (and tests can wait for
/// it). It stands still when the platform asks for less motion and during
/// integration tests.
class ErrorBadge extends StatefulWidget {
  const ErrorBadge({super.key});

  /// The box it is drawn in, the size of a status screen's disc.
  static const double size = 140;

  @override
  State<ErrorBadge> createState() => _ErrorBadgeState();
}

class _ErrorBadgeState extends State<ErrorBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: _ErrorBadgePainter.total,
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (motionStill(context)) {
      _clock.value = 1;
    } else if (!_started) {
      _started = true;
      _clock.forward();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        key: const Key("error_badge"),
        size: const Size.square(ErrorBadge.size),
        painter: _ErrorBadgePainter(
          clock: _clock,
          fill: YiviPalette.of(context).dangerFill,
        ),
      ),
    ),
  );
}

class _ErrorBadgePainter extends CustomPainter {
  final Animation<double> clock;
  final Color fill;

  _ErrorBadgePainter({required this.clock, required this.fill})
    : super(repaint: clock);

  // In milliseconds from the start.
  static const double _pop = 500;
  static const double _shakeFrom = 450;
  static const double _shake = 600;
  static const double _ripplesFrom = 1000;
  static const double _ripple = 2400;
  static const double _secondRing = 1200;
  static const int _ripples = 3;
  static const total = Duration(milliseconds: 1000 + 2400 * _ripples + 1200);

  static const _popCurve = Cubic(0.3, 1.5, 0.5, 1);

  /// The mark's turn in degrees over the shake: left, right, and back to
  /// rest in ever smaller swings.
  static final _turn = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0, end: -10), weight: 20),
    TweenSequenceItem(tween: Tween(begin: -10, end: 9), weight: 25),
    TweenSequenceItem(tween: Tween(begin: 9, end: -5), weight: 25),
    TweenSequenceItem(tween: Tween(begin: -5, end: 2), weight: 18),
    TweenSequenceItem(tween: Tween(begin: 2, end: 0), weight: 12),
  ]);

  @override
  void paint(Canvas canvas, Size size) {
    final ms = clock.value * total.inMilliseconds;
    // Drawn on a 120 grid: the circle 36 around the middle.
    final unit = size.shortestSide / 120;
    canvas.scale(unit);
    const centre = Offset(60, 60);
    const radius = 36.0;

    void ring(double startedAt) {
      final t = (ms - startedAt) / _ripple;
      if (t <= 0 || t >= _ripples) return;
      final p = Curves.easeOut.transform(t % 1);
      canvas.drawCircle(
        centre,
        radius * (1 + 0.6 * p),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = fill.withValues(alpha: 0.6 * (1 - p)),
      );
    }

    ring(_ripplesFrom);
    ring(_ripplesFrom + _secondRing);

    final pop = (ms / _pop).clamp(0.0, 1.0);
    final scale = 0.4 + 0.6 * _popCurve.transform(pop);
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    canvas.scale(scale);
    canvas.translate(-centre.dx, -centre.dy);
    final alpha = Curves.easeOut.transform(pop);
    canvas.drawCircle(
      centre,
      radius,
      Paint()..color = fill.withValues(alpha: alpha),
    );

    final shake = ((ms - _shakeFrom) / _shake).clamp(0.0, 1.0);
    final turn = _turn.transform(Curves.easeInOut.transform(shake));
    // Around the foot of the mark.
    const foot = Offset(60, 80.8);
    canvas.translate(foot.dx, foot.dy);
    canvas.rotate(turn * math.pi / 180);
    canvas.translate(-foot.dx, -foot.dy);
    final white = Colors.white.withValues(alpha: alpha);
    canvas.drawLine(
      const Offset(60, 42),
      const Offset(60, 63),
      Paint()
        ..color = white
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(const Offset(60, 76.5), 4.3, Paint()..color = white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ErrorBadgePainter old) => old.fill != fill;
}

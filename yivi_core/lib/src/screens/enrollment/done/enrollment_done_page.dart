import "dart:async";
import "dart:math";
import "dart:ui" show lerpDouble;

import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_corners.dart";
import "../../../theme/yivi_motion.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/after_frame.dart";
import "../../../util/haptics.dart";
import "../widgets/enrollment_actions.dart";
import "../widgets/enrollment_layout.dart";
import "../widgets/enrollment_page.dart";
import "../widgets/enrollment_tile_page.dart";

/// Between the lock and the text under it, at the lock's own size: clear of
/// the ripple.
const _rippleRoom = 80.0;

/// The lock the PIN goes into: the dots of the PIN entered again fly into it
/// as the done page comes in ([enrollmentLockHero]).
const enrollmentLockHeroTag = "enrollment_lock";

/// The same lock when the done page comes in over the Face ID step: that
/// step's tile turns into it ([enrollmentBiometricTile]). A tag of its own,
/// so the dots of the PIN don't fly into the tile when that step comes in.
const enrollmentBiometricHeroTag = "enrollment_biometric";

/// How long the done page takes to fade in over the last step.
const enrollmentDoneFadeDuration = Duration(milliseconds: 560);

/// The last page: the app is set up, then done. The lock from the PIN is in
/// the middle and its own ring is the progress: an arc fills it while the
/// app sets up ("Setting up your app"). Once [ready], the arc closes, the
/// circle fills green, a check draws itself where the lock was and one ring
/// ripples out; the title turns into "You're all set" and [actions]
/// (Continue) goes on into the app.
class EnrollmentDonePage extends StatefulWidget {
  final bool ready;
  final EnrollmentStepActions? actions;

  /// What flies into the lock as the page comes in: the dots of the PIN
  /// ([enrollmentLockHeroTag]) or the tile of the Face ID step
  /// ([enrollmentBiometricHeroTag]).
  final Object heroTag;

  /// The page says "You're all set": the moment for Continue to come in.
  final VoidCallback? onRevealed;

  const EnrollmentDonePage({
    super.key,
    required this.ready,
    this.actions,
    this.heroTag = enrollmentLockHeroTag,
    this.onRevealed,
  });

  @override
  State<EnrollmentDonePage> createState() => _EnrollmentDonePageState();
}

class _EnrollmentDonePageState extends State<EnrollmentDonePage>
    with TickerProviderStateMixin {
  /// The arc around the lock: 0 empty, 1 closed.
  late final _progress = AnimationController(vsync: this);

  /// The way to done: the fill, the check, the ripple and the text.
  late final _reveal = AnimationController(
    vsync: this,
    duration: _revealDuration,
  );
  static const _revealDuration = Duration(milliseconds: 1300);

  /// While the account is set up, the ring fills on [_progressCurve] to
  /// [_progressHold] over [_progressDuration]; once it is, it closes in
  /// [_closeDuration].
  static const _progressHold = 0.86;
  static const _progressDuration = Duration(milliseconds: 1700);
  static const _progressCurve = Cubic(0.25, 0.6, 0.3, 1);
  static const _closeDuration = Duration(milliseconds: 220);

  /// Where in [_reveal] the line under "You're all set" comes in, and
  /// Continue with it.
  static const _leadStart = 0.5;

  var _finishing = false;

  /// The ring fills at least this far before it closes, so a quick account
  /// still shows the progress.
  static const _least = 0.55;

  @override
  void initState() {
    super.initState();
    // Fast at first, then slower: how long it takes isn't known, so it
    // never quite closes on its own.
    unawaited(
      _progress.animateTo(
        _progressHold,
        duration: _progressDuration,
        curve: _progressCurve,
      ),
    );
    // Already set up (during Face ID): done once the page is there.
    if (widget.ready) {
      afterFrame(_finish);
    }
  }

  @override
  void didUpdateWidget(EnrollmentDonePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ready && !oldWidget.ready) _finish();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _progress.value = 1;
      _reveal.value = 1;
      widget.onRevealed?.call();
      return;
    }
    if (_progress.value < _least) {
      final there = Completer<void>();
      void check() {
        if (_progress.value >= _least && !there.isCompleted) there.complete();
      }

      _progress.addListener(check);
      await there.future;
      _progress.removeListener(check);
    }
    if (!mounted) return;
    await _progress.animateTo(
      1,
      duration: _closeDuration,
      curve: Curves.easeOut,
    );
    if (!mounted) return;
    Haptics.success();
    // Continue comes in with the line under "You're all set".
    void said() {
      if (_reveal.value < _leadStart) return;
      _reveal.removeListener(said);
      widget.onRevealed?.call();
    }

    _reveal.addListener(said);
    await _reveal.forward();
  }

  @override
  void dispose() {
    _progress.dispose();
    _reveal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final layout = EnrollmentLayout.of(context);
    final sideways = layout.sideways;
    // The title on the left on a phone held sideways, centred as upright;
    // the lead with the button on the right.
    final titleAlign = layout == EnrollmentLayout.tabletSideways
        ? TextAlign.start
        : TextAlign.center;
    final align = sideways ? TextAlign.start : TextAlign.center;
    final actions = widget.actions;
    // Half as large again on a tablet.
    final lockSize = layout.tablet
        ? EnrollmentLock.size * 1.5
        : EnrollmentLock.size;

    final lock = Center(
      child: enrollmentLockHero(
        SizedBox.square(
          dimension: lockSize,
          child: FittedBox(
            child: AnimatedBuilder(
              animation: Listenable.merge([_progress, _reveal]),
              builder: (context, _) => EnrollmentLock(
                progress: _progress.value,
                reveal: _reveal.value,
              ),
            ),
          ),
        ),
        tag: widget.heroTag,
      ),
    );

    final title = AnimatedBuilder(
      animation: _reveal,
      builder: (context, _) {
        final done = _reveal.value > 0.3;
        return Semantics(
          liveRegion: true,
          child: AnimatedSwitcher(
            duration: YiviMotion.duration(context, YiviMotion.standard),
            layoutBuilder: (current, previous) => Stack(
              alignment: titleAlign == TextAlign.start
                  ? Alignment.topLeft
                  : Alignment.center,
              children: [...previous, ?current],
            ),
            child: EnrollmentTitle(
              done ? "enrollment.done.title" : "enrollment.setting_up",
              key: ValueKey(done),
              textAlign: titleAlign,
            ),
          ),
        );
      },
    );

    final lead = AnimatedBuilder(
      animation: _reveal,
      builder: (context, _) {
        final shown = const Interval(
          _leadStart,
          1,
          curve: YiviMotion.ease,
        ).transform(_reveal.value);
        return Opacity(
          opacity: shown,
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - shown)),
            child: ExcludeSemantics(
              excluding: shown == 0,
              child: EnrollmentLead("enrollment.done.body", textAlign: align),
            ),
          ),
        );
      },
    );

    Widget text(CrossAxisAlignment alignment, List<Widget> children) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: alignment,
      children: children,
    );

    final buttons = EnrollmentStepButtons(actions: actions);
    final Widget about;
    final Widget action;
    switch (layout) {
      case EnrollmentLayout.uprightPhone || EnrollmentLayout.uprightTablet:
        // The ripple reaches about 1.15 times the lock's width past its
        // edge: the text starts below it.
        about = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            lock,
            SizedBox(height: _rippleRoom * lockSize / EnrollmentLock.size),
            text(CrossAxisAlignment.center, [
              title,
              const SizedBox(height: YiviSpace.x8),
              lead,
            ]),
          ],
        );
        action = buttons;
      case EnrollmentLayout.phoneSideways:
        // The lock and the title on the left, as every step held sideways;
        // the title below the ripple, as upright.
        about = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            lock,
            const SizedBox(height: _rippleRoom),
            title,
          ],
        );
        // The button where every step has it, the lead in the middle of
        // the room above.
        action = EnrollmentSidewaysAction(
          content: lead,
          buttons: buttons,
          gap: YiviSpace.x24,
        );
      case EnrollmentLayout.tabletSideways:
        about = lock;
        action = text(CrossAxisAlignment.stretch, [
          text(CrossAxisAlignment.start, [
            title,
            const SizedBox(height: YiviSpace.x8),
            lead,
          ]),
          const SizedBox(height: enrollmentTabletGap),
          buttons,
        ]);
    }
    return ColoredBox(
      color: palette.background,
      child: EnrollmentPage(
        about: about,
        action: action,
        fillAction: layout == EnrollmentLayout.phoneSideways,
      ),
    );
  }
}

/// [child] as the lock's hero: the dots of the PIN entered again fly into
/// it, shrinking together while the lock grows out of them.
///
/// With [enrollmentBiometricHeroTag] the tile of the Face ID step flies in
/// instead, and turns into the lock on the way ([_tileToLock]).
Widget enrollmentLockHero(Widget child, {Object tag = enrollmentLockHeroTag}) {
  final fromTile = tag == enrollmentBiometricHeroTag;
  return Hero(
    tag: tag,
    createRectTween: (begin, end) => fromTile
        ? _EasedRectTween(begin: begin, end: end)
        : RectTween(begin: begin, end: end),
    flightShuttleBuilder: (context, animation, direction, from, to) {
      final flying = (from.widget as Hero).child;
      return fromTile
          ? _tileToLock(animation, flying)
          : _dotsToLock(animation, flying);
    },
    child: child,
  );
}

/// The dots of the PIN entered again on their way to the lock: they shrink
/// together while the lock grows out of them.
Widget _dotsToLock(Animation<double> animation, Widget dots) => AnimatedBuilder(
  animation: animation,
  builder: (context, _) {
    final t = animation.value;
    final out = const Interval(0, 0.45).transform(t);
    final grow = const Interval(
      0.25,
      1,
      curve: YiviMotion.overshoot,
    ).transform(t);
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        Opacity(
          opacity: 1 - out,
          child: FittedBox(fit: BoxFit.scaleDown, child: dots),
        ),
        Opacity(
          opacity: const Interval(0.25, 0.6).transform(t),
          child: Transform.scale(
            scale: lerpDouble(0.4, 1, grow)!,
            child: const FittedBox(
              child: EnrollmentLock(progress: 0, reveal: 0),
            ),
          ),
        ),
      ],
    );
  },
);

/// The tile of the Face ID step, as what turns into the lock when the done
/// page comes in over it.
Widget enrollmentBiometricTile(Widget tile) =>
    Hero(tag: enrollmentBiometricHeroTag, child: tile);

/// The tile on its way to the lock: its corners round off until it is the
/// lock's circle, its glyph goes, and the lock comes up in it. One shape the
/// whole way, never two pictures over each other.
Widget _tileToLock(Animation<double> animation, Widget tile) => AnimatedBuilder(
  animation: animation,
  builder: (context, _) {
    final t = animation.value;
    final round = const Interval(0, 0.6, curve: YiviMotion.ease).transform(t);
    final tileGone = const Interval(0.2, 0.55).transform(t);
    final lockIn = const Interval(0.45, 0.85).transform(t);
    final lockGrow = const Interval(
      0.45,
      1,
      curve: YiviMotion.overshoot,
    ).transform(t);
    return LayoutBuilder(
      builder: (context, box) {
        final side = box.biggest.shortestSide;
        // The tile's own corners at the size it has now, then a circle.
        final corner = lerpDouble(
          YiviCorners.iconTile * side / enrollmentPhoneTileSize,
          side / 2,
          round,
        )!;
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            // The lock's white circle under the tile: it is what is left
            // when the tile has gone.
            Opacity(
              opacity: const Interval(0.2, 0.5).transform(t),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: YiviPalette.of(context).surface,
                  borderRadius: BorderRadius.circular(corner),
                ),
              ),
            ),
            Opacity(
              opacity: 1 - tileGone,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(corner),
                child: FittedBox(child: tile),
              ),
            ),
            Opacity(
              opacity: lockIn,
              child: Transform.scale(
                scale: lerpDouble(0.7, 1, lockGrow)!,
                child: const FittedBox(
                  child: EnrollmentLock(progress: 0, reveal: 0),
                ),
              ),
            ),
          ],
        );
      },
    );
  },
);

/// From one place to the other with an ease, where the route itself runs
/// evenly.
class _EasedRectTween extends RectTween {
  _EasedRectTween({super.begin, super.end});

  @override
  Rect? lerp(double t) => super.lerp(YiviMotion.ease.transform(t));
}

/// The lock in its circle, 96 across, with its ring as progress ([progress]
/// 0 to 1), and the way to done ([reveal] 0 to 1): the green fill, the lock
/// giving way to a check that draws itself, and one ring rippling out.
class EnrollmentLock extends StatelessWidget {
  final double progress;
  final double reveal;

  const EnrollmentLock({
    super.key,
    required this.progress,
    required this.reveal,
  });

  static const size = 96.0;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final green = palette.successInk;
    final fill = const Interval(
      0.17,
      0.55,
      curve: YiviMotion.overshoot,
    ).transform(reveal);
    final lockGone = const Interval(0.17, 0.32).transform(reveal);
    final check = const Interval(
      0.45,
      0.75,
      curve: Cubic(0.6, 0, 0.3, 1),
    ).transform(reveal);
    final ripple = const Interval(
      0.48,
      1,
      curve: Cubic(0.2, 0.6, 0.4, 1),
    ).transform(reveal);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (ripple > 0 && ripple < 1)
              Positioned.fill(
                child: Transform.scale(
                  scale: lerpDouble(1, 2.3, ripple)!,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: green.withValues(alpha: 0.5 * (1 - ripple)),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.surface,
                  boxShadow: [
                    BoxShadow(
                      color: green.withValues(alpha: 0.14),
                      blurRadius: 30,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _RingPainter(
                  track: green.withValues(alpha: 0.18),
                  arc: green,
                  progress: progress,
                ),
              ),
            ),
            // Over the ring too, so no edge of the white shows through.
            Positioned(
              left: -4,
              top: -4,
              right: -4,
              bottom: -4,
              child: Transform.scale(
                scale: fill,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: green,
                  ),
                ),
              ),
            ),
            Center(
              child: Opacity(
                opacity: 1 - lockGone,
                child: Transform.scale(
                  scale: 1 - 0.4 * lockGone,
                  child: Icon(
                    Icons.lock_outline_rounded,
                    size: 40,
                    color: green,
                  ),
                ),
              ),
            ),
            if (check > 0)
              Center(
                child: CustomPaint(
                  size: const Size.square(52),
                  painter: _CheckPainter(color: palette.surface, drawn: check),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final Color track;
  final Color arc;
  final double progress;

  _RingPainter({
    required this.track,
    required this.arc,
    required this.progress,
  });

  static const _width = 3.7;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_width / 2 - 4);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _width;
    canvas.drawOval(rect, paint..color = track);
    if (progress <= 0) return;
    canvas.drawArc(
      rect,
      -pi / 2,
      2 * pi * progress.clamp(0, 1),
      false,
      paint
        ..color = arc
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.track != track || old.arc != arc;
}

/// A check, drawn up to [drawn] (0 to 1) of its length.
class _CheckPainter extends CustomPainter {
  final Color color;
  final double drawn;

  _CheckPainter({required this.color, required this.drawn});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final path = Path()
      ..moveTo(5 * s, 12.5 * s)
      ..lineTo(9.5 * s, 17 * s)
      ..lineTo(19 * s, 7.5 * s);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final metric = path.computeMetrics().first;
    canvas.drawPath(metric.extractPath(0, metric.length * drawn), paint);
  }

  @override
  bool shouldRepaint(_CheckPainter old) =>
      old.drawn != drawn || old.color != color;
}

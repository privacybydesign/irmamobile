import "dart:async";
import "dart:ui";

import "package:flutter/scheduler.dart";
import "package:lottie/lottie.dart";
import "package:material_ui/material_ui.dart";

import "../../../../../package_name.dart";
import "../../../../sentry/sentry.dart";

const _smooth = FrameRate(60);

/// The frame rate for the opening animation on a phone where frames cost
/// [sortedCosts], or null if the phone is too slow to play it at all.
FrameRate? _openingFrameRate(List<Duration> sortedCosts, FrameRate current) {
  // More than a frame lasts at the composition's own 25 fps. The median,
  // because a phone that slow draws the animation anew in every frame, and a
  // phone that only stutters while the app starts must not skip it.
  if (sortedCosts[sortedCosts.length ~/ 2] > const Duration(milliseconds: 40)) {
    return null;
  }

  // Not the median here: on a 120 Hz screen only one in five frames draws the
  // animation anew, and the others cost next to nothing. Not the maximum
  // either, so that one hiccup does not count.
  final cost = sortedCosts[(sortedCosts.length * 0.9).floor()];
  // Half of what a frame lasts at 60 fps, so there is room to spare.
  if (cost <= const Duration(milliseconds: 8)) return _smooth;
  // At 60 fps already, and just fast enough: no switching back and forth.
  if (cost <= const Duration(milliseconds: 16)) return current;
  return FrameRate.composition;
}

class IntroductionAnimationWrapper extends StatefulWidget {
  /// The box in [child] that shows introduction_1.svg. The ball at the end of
  /// the animation lands exactly on the light blue circle in that picture.
  final GlobalKey pictureKey;
  final Widget child;

  const IntroductionAnimationWrapper({
    super.key,
    required this.pictureKey,
    required this.child,
  });

  @override
  State<IntroductionAnimationWrapper> createState() =>
      _IntroductionAnimationWrapperState();
}

class _IntroductionAnimationWrapperState
    extends State<IntroductionAnimationWrapper>
    with SingleTickerProviderStateMixin {
  // Safety net: if the animation fails to load, or a slow device takes too
  // long to load it, we skip straight to the content instead of leaving the
  // user stuck on the onboarding intro.
  static const _maxWaitDuration = Duration(seconds: 10);

  late final AnimationController _lottieController;
  Timer? _timeoutTimer;
  bool _reportedLoadError = false;

  // Older phones have trouble with this animation, so it starts at its own
  // frame rate and only gets smoother once the phone has shown that it can.
  FrameRate _frameRate = FrameRate.composition;
  final List<FrameTiming> _timings = [];
  bool lottieIsCompleted = false;
  Rect? _landingRect;
  bool alignIsCompleted = false;
  bool animationFullyCompleted = false;

  @override
  void initState() {
    super.initState();
    _lottieController = AnimationController(vsync: this);
    _lottieController.addStatusListener((status) async {
      if (status == AnimationStatus.completed) {
        _skipToContent();
      }
    });
    _timeoutTimer = Timer(_maxWaitDuration, _skipToContent);
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  void _onTimings(List<FrameTiming> timings) {
    if (!mounted || !_lottieController.isAnimating) return;

    _timings.addAll(timings);
    int start(FrameTiming t) =>
        t.timestampInMicroseconds(FramePhase.buildStart);
    final measured = start(_timings.last) - start(_timings.first);
    if (_timings.length < 10 ||
        measured < Duration.microsecondsPerSecond ~/ 2) {
      return;
    }

    // The UI and the raster thread work side by side: the slowest one counts.
    final costs = [
      for (final t in _timings)
        t.buildDuration > t.rasterDuration ? t.buildDuration : t.rasterDuration,
    ]..sort();
    _timings.clear();

    final frameRate = _openingFrameRate(costs, _frameRate);
    if (frameRate == null) {
      // The end of the animation leads to the content.
      _lottieController.value = 1;
    } else if (frameRate != _frameRate) {
      setState(() => _frameRate = frameRate);
    }
  }

  void _skipToContent() {
    _timeoutTimer?.cancel();
    if (mounted && !lottieIsCompleted) {
      setState(() {
        lottieIsCompleted = true;
        _landingRect = _findLandingRect();
        // Nowhere to land: no landing to wait for.
        if (_landingRect == null) alignIsCompleted = true;
      });
    }
  }

  /// Where the animation has to be for its ball to cover the circle in the
  /// picture. Measured, because the size of the picture depends on the phone
  /// and on the length of the text below it.
  Rect? _findLandingRect() {
    final picture = widget.pictureKey.currentContext?.findRenderObject();
    if (picture is! RenderBox || !picture.hasSize || picture.size.isEmpty) {
      return null;
    }

    // introduction_1.svg: 520 by 500, with a circle of radius 200 around
    // (260, 300). onboarding.json: 520 by 520, and its ball ends with that
    // same radius, in the middle.
    const pictureSize = Size(520, 500);
    const circleCenter = Offset(260, 300);
    const animationSize = 520.0;

    final fitted = applyBoxFit(BoxFit.contain, pictureSize, picture.size);
    final shown = Alignment.center.inscribe(
      fitted.destination,
      Offset.zero & picture.size,
    );
    final scale = shown.width / pictureSize.width;
    return Rect.fromCenter(
      center: picture.localToGlobal(
        shown.topLeft + circleCenter * scale,
        ancestor: context.findRenderObject(),
      ),
      width: animationSize * scale,
      height: animationSize * scale,
    );
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _timeoutTimer?.cancel();
    _lottieController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const crossFadeDuration = Duration(seconds: 1);
    const alignDuration = Duration(seconds: 1);

    final lottieWidget = Lottie.asset(
      yiviAsset("non-free/onboarding.json"),
      frameRate: _frameRate,
      repeat: false,
      // By default it only scales down, and the circle on a tablet is bigger.
      fit: BoxFit.contain,
      controller: _lottieController,
      onLoaded: (composition) {
        _lottieController.duration = composition.duration;
        _lottieController.forward();
      },
      // If the animation fails to load, skip straight to the content
      // instead of getting stuck. Lottie replays this same error on every
      // rebuild (e.g. orientation change), so guard the report to Sentry
      // the same way _skipToContent guards against repeat setState.
      errorBuilder: (context, error, stackTrace) {
        if (!_reportedLoadError) {
          _reportedLoadError = true;
          reportError(error, stackTrace);
        }
        WidgetsBinding.instance.addPostFrameCallback((_) => _skipToContent());
        return const SizedBox.shrink();
      },
    );

    Widget landingLottieWidget(Size size) => AnimatedPositioned.fromRect(
      duration: alignDuration,
      curve: Curves.fastOutSlowIn,
      rect:
          _landingRect ??
          Rect.fromCenter(
            center: size.center(Offset.zero),
            // The size of the composition: no bigger until it lands.
            width: size.shortestSide.clamp(0, 520),
            height: size.shortestSide.clamp(0, 520),
          ),
      child: lottieWidget,
      onEnd: () {
        // A turn of the phone moves the animation as well.
        if (!lottieIsCompleted) return;
        setState(() => alignIsCompleted = true);

        // By adding a callback for the duration of the
        // last part of the animation we know when we are fully done
        Future.delayed(crossFadeDuration, () {
          animationFullyCompleted = true;
        });
      },
    );

    // The size of this widget and not of the screen: with the status bar
    // counted in, the picture would move at the handover.
    return LayoutBuilder(
      builder: (context, constraints) => AnimatedCrossFade(
        duration:
            // When the animation is fully done we shorten the duration
            // so that rebuilding (e.g changing device orientation) doesn't
            // animate in a weird way
            animationFullyCompleted
            ? const Duration(milliseconds: 50)
            : crossFadeDuration,
        reverseDuration: const Duration(seconds: 10),
        // The ball stays until the picture covers it, so that the circle does not
        // turn pale halfway.
        firstCurve: const Interval(0.9, 1),
        crossFadeState: alignIsCompleted
            ? CrossFadeState.showSecond
            : CrossFadeState.showFirst,
        firstChild: SizedBox.fromSize(
          size: constraints.biggest,
          child: Stack(children: [landingLottieWidget(constraints.biggest)]),
        ),
        secondChild: SizedBox(
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          // Already laid out under the animation: no tap may reach a checkbox
          // that is not on the screen yet.
          child: IgnorePointer(
            ignoring: !alignIsCompleted,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

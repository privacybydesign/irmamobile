import "dart:ui";

import "package:flutter_test/flutter_test.dart";
import "package:lottie/lottie.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/screens/enrollment/introduction/widgets/introduction_animation_wrapper.dart";

// Apart from introduction_animation_wrapper_test.dart: a load that a test
// there leaves unfinished stays pending in the cache of Lottie.

CrossFadeState _crossFadeState(WidgetTester tester) => tester
    .widget<AnimatedCrossFade>(find.byType(AnimatedCrossFade))
    .crossFadeState;

FrameRate? _frameRate(WidgetTester tester) =>
    tester.widget<LottieBuilder>(find.byType(LottieBuilder)).frameRate;

/// Reports a second of [count] frames, as the engine does. On a 120 Hz screen
/// one in five draws the animation and costs [cost], the others cost nothing.
void _reportSecond(
  WidgetTester tester,
  Duration cost, {
  Duration? hiccup,
  int count = 120,
  int drawsOneIn = 5,
}) {
  FrameTiming frame(int start, Duration raster) => FrameTiming(
    vsyncStart: start,
    buildStart: start,
    buildFinish: start,
    rasterStart: start,
    rasterFinish: start + raster.inMicroseconds,
    rasterFinishWallTime: start + raster.inMicroseconds,
  );

  tester.platformDispatcher.onReportTimings!([
    for (var i = 0; i < count; i++)
      frame(
        i * Duration.microsecondsPerSecond ~/ count,
        i == count ~/ 2 && hiccup != null
            ? hiccup
            : i % drawsOneIn == 0
            ? cost
            : Duration.zero,
      ),
  ]);
}

void main() {
  Future<void> play(WidgetTester tester) async {
    // Loaded with real IO, which the fake clock of the tester does not drive.
    await tester.runAsync(
      () => AssetLottie(
        "packages/yivi_core/assets/non-free/onboarding.json",
      ).load(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: IntroductionAnimationWrapper(
          pictureKey: GlobalKey(),
          child: const Text("Content"),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets("goes up on a fast phone, whatever one hiccup costs", (
    tester,
  ) async {
    await play(tester);
    expect(_frameRate(tester), FrameRate.composition);

    _reportSecond(
      tester,
      const Duration(milliseconds: 4),
      hiccup: const Duration(milliseconds: 300),
    );
    await tester.pump();
    expect(_frameRate(tester), const FrameRate(60));

    // And down again when the phone cannot keep up.
    _reportSecond(tester, const Duration(milliseconds: 25));
    await tester.pump();
    expect(_frameRate(tester), FrameRate.composition);
    expect(_crossFadeState(tester), CrossFadeState.showFirst);

    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets("stays low on a phone with no room to spare", (tester) async {
    await play(tester);

    _reportSecond(tester, const Duration(milliseconds: 12));
    await tester.pump();
    expect(_frameRate(tester), FrameRate.composition);

    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets("keeps playing when the app stutters while it starts", (
    tester,
  ) async {
    await play(tester);

    for (final count in [6, 12]) {
      _reportSecond(
        tester,
        const Duration(milliseconds: 2),
        hiccup: const Duration(milliseconds: 290),
        count: count,
      );
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.pump(const Duration(milliseconds: 1100));
      expect(_crossFadeState(tester), CrossFadeState.showFirst);
    }

    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets("skips to the content on a phone that is too slow", (
    tester,
  ) async {
    await play(tester);

    // Late with every frame, so every frame draws the animation.
    _reportSecond(
      tester,
      const Duration(milliseconds: 60),
      count: 16,
      drawsOneIn: 1,
    );
    // Only the handover is left, not the six seconds of the animation.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump();
    expect(_crossFadeState(tester), CrossFadeState.showSecond);

    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });
}

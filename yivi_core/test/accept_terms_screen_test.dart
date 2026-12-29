import "dart:math" as math;

import "package:flutter_i18n/flutter_i18n_delegate.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_svg/svg.dart";
import "package:flutter_test/flutter_test.dart";
import "package:lottie/lottie.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:yivi_core/src/data/irma_bridge.dart";
import "package:yivi_core/src/data/irma_preferences.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/event.dart";
import "package:yivi_core/src/providers/irma_repository_provider.dart";
import "package:yivi_core/src/providers/preferences_provider.dart";
import "package:yivi_core/src/screens/enrollment/accept_terms/accept_terms_screen.dart";
import "package:yivi_core/src/screens/enrollment/introduction/widgets/introduction_animation_wrapper.dart";
import "package:yivi_core/src/theme/theme.dart";

import "helpers/open_sans.dart";
import "helpers/test_translation_loader.dart";

class _SilentBridge extends IrmaBridge {
  @override
  void dispatch(Event event) {}
}

/// What is on the screen now, as a function from a place to its color.
Future<Color Function(Offset)> _pixels(WidgetTester tester) async {
  final bytes = await tester.runAsync(() async {
    final image = await captureImage(tester.element(find.byType(MaterialApp)));
    final data = await image.toByteData();
    return (data!, image.width);
  });
  final (data, width) = bytes!;
  return (place) {
    final i = (place.dy.round() * width + place.dx.round()) * 4;
    return Color.fromARGB(
      255,
      data.getUint8(i),
      data.getUint8(i + 1),
      data.getUint8(i + 2),
    );
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadOpenSans);

  final termsCheckBox = find.byKey(const Key("accept_terms_checkbox"));
  final errorCheckBox = find.byKey(const Key("error_reporting_checkbox"));
  final privacyLink = find.byKey(const Key("enrollment_privacy_policy_link"));

  Future<void> pumpScreen(
    WidgetTester tester, {
    required bool isAccepted,
    String language = "en",
    Size size = const Size(390, 844),
    void Function(bool)? onToggleAccepted,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final preferences = await IrmaPreferences.fromInstance(
      mostRecentTermsUrlNl: "",
      mostRecentTermsUrlEn: "",
    );
    final repo = IrmaRepository(
      client: _SilentBridge(),
      preferences: preferences,
    );

    // The locale files are read with real IO, which the fake clock of the
    // tester does not drive.
    await tester.runAsync(() async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [preferencesProvider.overrideWithValue(preferences)],
          child: IrmaRepositoryProvider(
            repository: repo,
            child: IrmaTheme(
              builder: (context) => MaterialApp(
                theme: IrmaTheme.of(context).themeData,
                localizationsDelegates: [
                  FlutterI18nDelegate(
                    translationLoader: TestTranslationLoader(
                      basePath: "assets/locales",
                      forcedLocale: Locale(language),
                    ),
                  ),
                  ...GlobalMaterialLocalizations.delegates,
                ],
                home: AcceptTermsScreen(
                  isAccepted: isAccepted,
                  onToggleAccepted: onToggleAccepted ?? (_) {},
                  onContinue: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
  }

  // The button to go on only works once the terms are accepted, so nobody may
  // have to discover that there is something to scroll to.
  for (final language in ["en", "nl", "de", "fr"]) {
    testWidgets("everything fits on a small phone in $language", (
      tester,
    ) async {
      await pumpScreen(
        tester,
        isAccepted: true,
        language: language,
        size: const Size(360, 640),
      );

      for (final finder in [termsCheckBox, errorCheckBox, privacyLink]) {
        expect(finder.hitTestable(), findsOneWidget);
      }
      final position = tester.state<ScrollableState>(find.byType(Scrollable));
      expect(position.position.maxScrollExtent, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets("does not overflow in landscape", (tester) async {
    await pumpScreen(tester, isAccepted: true, size: const Size(640, 360));

    expect(termsCheckBox, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("a tap during the animation does not accept the terms", (
    tester,
  ) async {
    final toggled = <bool>[];
    await pumpScreen(tester, isAccepted: false, onToggleAccepted: toggled.add);
    expect(find.byType(IntroductionAnimationWrapper), findsOneWidget);

    await tester.tap(termsCheckBox, warnIfMissed: false);
    expect(toggled, isEmpty);

    // Past the time the animation gets at most, and its handover.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(termsCheckBox);
    expect(toggled, [true]);
  });

  testWidgets("does not repeat the animation when coming back", (tester) async {
    await pumpScreen(tester, isAccepted: true);

    expect(find.byType(IntroductionAnimationWrapper), findsNothing);
  });

  for (final (name, size, topInset) in [
    ("a tall phone", const Size(412, 923), 58.0),
    ("a small phone", const Size(360, 640), 24.0),
    ("landscape", const Size(740, 360), 0.0),
    ("a tablet", const Size(800, 1180), 24.0),
  ]) {
    testWidgets("the ball lands on the circle of the picture on $name", (
      tester,
    ) async {
      tester.view.padding = FakeViewPadding(top: topInset);
      // Loaded with real IO, which the fake clock of the tester does not drive.
      await tester.runAsync(
        () => AssetLottie(
          "packages/yivi_core/assets/non-free/onboarding.json",
        ).load(),
      );
      await pumpScreen(tester, isAccepted: false, size: size);

      // The six seconds of the animation, and the landing.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 6100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1000));
      final ball = tester.getRect(find.byType(LottieBuilder));
      final painted = await _pixels(tester);

      // Compared with the picture where it is after the handover.
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      final box = tester.getRect(find.byType(SvgPicture).first);
      final scale = math.min(box.width / 520, box.height / 500);
      final circle = box.center + Offset(0, 50 * scale);
      expect(ball.width, moreOrLessEquals(520 * scale, epsilon: 0.5));
      expect(ball.center.dx, moreOrLessEquals(circle.dx, epsilon: 0.5));
      expect(ball.center.dy, moreOrLessEquals(circle.dy, epsilon: 0.5));

      // And the ball that is painted fills that box: blue just inside the
      // circle, and not just outside.
      final radius = 200 * scale;
      for (final direction in const [Offset(0, 1), Offset(-1, 0)]) {
        final inside = painted(circle + direction * (radius - 3));
        final outside = painted(circle + direction * (radius + 3));
        expect(inside, const Color(0xFFCCE1EC));
        expect(outside, isNot(inside));
      }

      await tester.pump(const Duration(seconds: 1));
    });
  }
}

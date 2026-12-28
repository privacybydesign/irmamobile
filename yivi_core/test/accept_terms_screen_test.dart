import "package:flutter_i18n/flutter_i18n_delegate.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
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
}

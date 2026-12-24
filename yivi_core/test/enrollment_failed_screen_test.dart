import "dart:convert";
import "dart:io";

import "package:flutter/services.dart";
import "package:flutter_i18n/flutter_i18n_delegate.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/session.dart";
import "package:yivi_core/src/screens/enrollment/enrollment_failed_screen.dart";
import "package:yivi_core/src/theme/theme.dart";

import "helpers/test_translation_loader.dart";

// Registering the app needs the Yivi server. Without internet it failed with
// "Something went wrong", which told the user nothing about the cause or about
// what to do next.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The font of the app, in place of the test font whose letters are all one
  // square wide: the tests below measure whether the text fits.
  setUpAll(() async {
    for (final family in ["Open Sans", "packages/yivi_core/Open Sans"]) {
      final loader = FontLoader(family);
      for (final weight in ["Regular", "SemiBold", "Bold"]) {
        final file = File("fonts/open-sans/OpenSans-$weight.ttf");
        loader.addFont(
          Future.value(ByteData.view(file.readAsBytesSync().buffer)),
        );
      }
      await loader.load();
    }
  });

  // What irmago reports when a request got no answer.
  final noConnection = SessionError(errorType: "transport", info: "");
  // The server answered, with an error.
  final serverError = SessionError(errorType: "serverResponse", info: "");

  // The texts of the screen in [language], from its locale file.
  Map<String, dynamic> noInternetTexts(String language) {
    final file = File("assets/locales/$language.json");
    final all = json.decode(file.readAsStringSync()) as Map<String, dynamic>;
    return (all["enrollment"] as Map<String, dynamic>)["no_internet"]
        as Map<String, dynamic>;
  }

  final whyLink = find.byKey(const Key("enrollment_why_internet_link"));
  final whyAnswer = find.byKey(const Key("enrollment_why_internet_answer"));
  final retryButton = find.byKey(const Key("bottom_bar_primary"));
  final backButton = find.byKey(const Key("irma_app_bar_leading"));

  Future<void> pumpScreen(
    WidgetTester tester, {
    required SessionError error,
    Locale locale = const Locale("en", "US"),
    VoidCallback? onPrevious,
    VoidCallback? onRetry,
  }) async {
    final widget = IrmaTheme(
      builder: (_) => MaterialApp(
        localizationsDelegates: [
          FlutterI18nDelegate(
            translationLoader: TestTranslationLoader(
              basePath: "assets/locales",
              forcedLocale: locale,
            ),
          ),
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: EnrollmentFailedScreen(
          error: error,
          onPrevious: onPrevious ?? () {},
          onRetryEnrollment: onRetry ?? () {},
        ),
      ),
    );

    // The locale files are read with real IO, which the fake clock of the
    // tester does not drive.
    await tester.runAsync(() async {
      await tester.pumpWidget(widget);
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
  }

  testWidgets("says there is no internet when the server was not reached", (
    tester,
  ) async {
    await pumpScreen(tester, error: noConnection);

    expect(find.text("No internet"), findsOneWidget);
    expect(find.text("Yivi can't connect"), findsOneWidget);
    expect(
      find.text(
        "Turn on Wi-Fi or mobile data and try again. "
        "You don't have to enter anything again.",
      ),
      findsOneWidget,
    );
    expect(find.text("Why do I need internet?"), findsOneWidget);
    expect(find.textContaining("Something went wrong"), findsNothing);
  });

  testWidgets("explains behind the question why internet is needed", (
    tester,
  ) async {
    await pumpScreen(tester, error: noConnection);
    expect(whyAnswer, findsNothing);

    await tester.tap(whyLink);
    await tester.pumpAndSettle();

    expect(whyAnswer, findsOneWidget);
    expect(find.textContaining("registers it with Yivi's server"), findsOne);
    // The question is on the screen and is the title of the sheet.
    expect(find.text("Why do I need internet?"), findsNWidgets(2));
  });

  testWidgets("tries again with the PIN that was entered", (tester) async {
    var retried = 0;
    await pumpScreen(tester, error: noConnection, onRetry: () => retried++);

    await tester.tap(retryButton);

    expect(retried, 1);
  });

  testWidgets("goes back to the step before", (tester) async {
    var wentBack = 0;
    await pumpScreen(tester, error: noConnection, onPrevious: () => wentBack++);

    await tester.tap(backButton);

    expect(wentBack, 1);
  });

  testWidgets("keeps the general message for another failure", (tester) async {
    var retried = 0;
    await pumpScreen(tester, error: serverError, onRetry: () => retried++);

    expect(find.text("Something went wrong"), findsOneWidget);
    expect(find.text("No internet"), findsNothing);
    expect(whyLink, findsNothing);

    await tester.tap(retryButton);
    expect(retried, 1);
  });

  // The illustration shrinks and the question is below the part that scrolls,
  // so what to do and the question are both on the screen of a small phone.
  for (final language in ["en", "nl", "de", "fr"]) {
    testWidgets("fits a small phone without scrolling in $language", (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await pumpScreen(tester, error: noConnection, locale: Locale(language));

      final texts = noInternetTexts(language);
      final title = tester.getRect(find.text(texts["title"] as String));
      final explanation = tester.getRect(
        find.text(texts["explanation"] as String),
      );
      final link = tester.getRect(whyLink);
      expect(title.top, greaterThan(tester.getRect(backButton).bottom));
      expect(explanation.bottom, lessThanOrEqualTo(link.top));
      expect(link.bottom, lessThan(tester.getRect(retryButton).top));
    });
  }

  // A small phone with the largest text: the screen and the sheet have to
  // scroll, not overflow.
  for (final language in ["en", "nl", "de", "fr"]) {
    testWidgets("fits a small screen with large text in $language", (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpScreen(tester, error: noConnection, locale: Locale(language));
      expect(tester.takeException(), isNull);

      final link = tester.getRect(whyLink);
      expect(link.bottom, lessThan(tester.getRect(retryButton).top));

      await tester.tap(whyLink);
      await tester.pumpAndSettle();

      expect(whyAnswer, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

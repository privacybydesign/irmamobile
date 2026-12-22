import "package:flutter_i18n/flutter_i18n_delegate.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/theme/theme.dart";
import "package:yivi_core/src/widgets/yivi_bottom_sheet.dart";

import "helpers/test_translation_loader.dart";

// The sheet runs to the bottom edge of the screen. A phone with navigation
// buttons draws them over that edge, so what the sheet shows has to end above
// them.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const screen = Size(360, 640);
  // The height of the bar with the three navigation buttons of Android.
  const navigationBar = 48.0;

  final content = find.byKey(const Key("sheet_content"));

  Future<void> openSheet(
    WidgetTester tester, {
    required double contentHeight,
  }) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: navigationBar);
    tester.view.viewPadding = const FakeViewPadding(bottom: navigationBar);
    addTearDown(tester.view.reset);

    final widget = IrmaTheme(
      builder: (_) => MaterialApp(
        localizationsDelegates: [
          FlutterI18nDelegate(
            translationLoader: TestTranslationLoader(
              basePath: "assets/locales",
              forcedLocale: const Locale("en", "US"),
            ),
          ),
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showYiviBottomSheet(
                context: context,
                titleKey: "enrollment.no_internet.why.question",
                child: SizedBox(
                  key: const Key("sheet_content"),
                  height: contentHeight,
                  width: double.infinity,
                ),
              ),
              child: const Text("open"),
            ),
          ),
        ),
      ),
    );

    // The locale file is read with real IO, which the fake clock of the tester
    // does not drive.
    await tester.runAsync(() async {
      await tester.pumpWidget(widget);
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();

    await tester.tap(find.text("open"));
    await tester.pumpAndSettle();
  }

  testWidgets("ends its content above the navigation buttons of the phone", (
    tester,
  ) async {
    await openSheet(tester, contentHeight: 400);

    expect(
      tester.getRect(content).bottom,
      lessThanOrEqualTo(screen.height - navigationBar),
    );
  });

  testWidgets("scrolls the end of long content above the navigation buttons", (
    tester,
  ) async {
    await openSheet(tester, contentHeight: 900);

    await tester.drag(content, const Offset(0, -2000));
    await tester.pumpAndSettle();

    expect(
      tester.getRect(content).bottom,
      lessThanOrEqualTo(screen.height - navigationBar),
    );
  });
}

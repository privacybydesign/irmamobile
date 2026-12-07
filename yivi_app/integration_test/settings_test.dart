import "package:cupertino_ui/cupertino_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:integration_test/integration_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/app.dart";
import "package:yivi_core/src/screens/change_language/change_language_screen.dart";
import "package:yivi_core/src/screens/enrollment/enrollment_screen.dart";
import "package:yivi_core/src/screens/home/home_screen.dart";
import "package:yivi_core/src/screens/settings/settings_screen.dart";
import "package:yivi_core/src/widgets/bars/app_bar.dart";
import "package:yivi_core/src/widgets/feedback/dialog.dart";

import "helpers/helpers.dart";
import "irma_binding.dart";
import "util.dart";

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final irmaBinding = IntegrationTestIrmaBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;

  Future<void> initAndNavToSettingsScreen(WidgetTester tester) async {
    await pumpAndUnlockApp(tester, irmaBinding.repository);

    //Navigate to more tab
    await tester.tapAndSettle(find.byKey(const Key("nav_button_more")));

    //Open settings screen.
    await tester.tapAndSettle(
      find.byKey(const Key("open_settings_screen_button")),
    );
  }

  group("settings", () {
    // Initialize the app's repository for integration tests (enable developer mode, etc.)
    setUp(() => irmaBinding.setUp());
    tearDown(() => irmaBinding.tearDown());

    Future<void> testToggle(
      WidgetTester tester,
      String key,
      bool defaultValue,
      Stream<bool> valueStream,
    ) async {
      var toggleFinder = find.byKey(Key(key));
      await tester.scrollUntilVisible(toggleFinder.hitTestable(), 50);
      // scrollUntilVisible ends with Scrollable.ensureVisible, which puts the
      // row's top at the top of the scroll view: under the app bar that
      // floats over the page, where a tap on its centre may hit the bar.
      // Bring the row to the middle of the page instead.
      await Scrollable.ensureVisible(
        tester.element(toggleFinder),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();

      // Find the actual Switch in the ToggleTile
      var switchFinder = find.descendant(
        of: toggleFinder,
        matching: find.byType(CupertinoSwitch),
      );

      // Check default value
      expect(
        (switchFinder.evaluate().single.widget as CupertinoSwitch).value,
        defaultValue,
      );

      // Toggle it
      await tester.tapAndSettle(toggleFinder);

      // Check switch tile is toggled
      expect(
        (switchFinder.evaluate().single.widget as CupertinoSwitch).value,
        !defaultValue,
      );

      // Check if value in repo is toggled
      expect(await valueStream.first, !defaultValue);
    }

    testWidgets("reach", (tester) async {
      await initAndNavToSettingsScreen(tester);
      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    testWidgets("toggles", (tester) async {
      final repo = irmaBinding.repository;
      await initAndNavToSettingsScreen(tester);

      // ! Note: there is no test to toggle the scanner on startup
      // ! because it will ask for camera permissions

      await testToggle(
        tester,
        "report_toggle",
        false,
        repo.preferences.reportErrors.stream,
      );
      await testToggle(
        tester,
        "screenshot_toggle",
        true,
        repo.preferences.screenshotsEnabled.stream,
      );

      // Dev mode is enabled by default in the test binding
      // so the toggle should be visible.
      await testToggle(
        tester,
        "dev_mode_toggle",
        true,
        repo.getDeveloperMode(),
      );

      // Now go back and return to settings again
      await tester.tapAndSettle(find.byKey(const Key("irma_app_bar_leading")));
      await tester.tapAndSettle(
        find.byKey(const Key("open_settings_screen_button")),
      );

      // Dev mode toggle should be gone now
      expect(find.byKey(const Key("dev_mode_toggle")), findsNothing);
    });

    testWidgets("change-pin", (tester) async {
      await initAndNavToSettingsScreen(tester);

      final changePinButtonFinder = find.text("Change PIN").hitTestable();
      await tester.scrollUntilVisible(changePinButtonFinder, 50);
      await tester.tapAndSettle(
        changePinButtonFinder,
        duration: const Duration(milliseconds: 750),
      );

      // Enter current pin
      const shortPin = "12345";
      await enterPin(tester, shortPin);

      // Press the "Prefer a longer pin" link
      final longerPinLinkFinder = find
          .text("Prefer a longer PIN?")
          .hitTestable();
      await tester.tapAndSettle(longerPinLinkFinder);

      // Enter a longer pin
      const longPin = "123434567890";
      await enterPin(tester, longPin);

      // Next button
      final nextButtonFinder = find.byKey(const Key("pin_next")).hitTestable();

      await tester.waitFor(nextButtonFinder);
      await tester.ensureVisible(nextButtonFinder);
      await tester.tapAndSettle(
        nextButtonFinder,
        duration: const Duration(milliseconds: 750),
      );

      // Enter new PIN again, on the same page: once every slot is filled it
      // checks itself (there is no Next button).
      await enterPin(tester, longPin);

      // Expect confirm change pin dialog
      final confirmPinResetDialogFinder = find.byType(YiviDialog);
      await tester.waitFor(confirmPinResetDialogFinder);

      // Confirm it
      await tester.tapAndSettle(find.byKey(const Key("dialog_confirm_button")));

      // Expect snack bar
      var snackBarFinder = find.byType(SnackBar);
      await tester.waitFor(
        snackBarFinder,
        timeout: const Duration(seconds: 15),
      );

      // Check text in snackbar
      expect(
        find.descendant(
          of: snackBarFinder,
          matching: find.text("Success! Your new PIN has been saved"),
        ),
        findsOneWidget,
      );

      // Wait for snackbar to disappear
      await tester.waitUntilDisappeared(
        snackBarFinder,
        timeout: const Duration(seconds: 5),
      );

      // Go back to MoreTab
      final backButtonFinder = find.byKey(const Key("irma_app_bar_leading"));
      await tester.tapAndSettle(backButtonFinder);

      // Log out
      final logoutButtonFinder = find
          .byKey(const Key("log_out_button"))
          .hitTestable();
      await tester.scrollUntilVisible(logoutButtonFinder, 100);
      await tester.tapAndSettle(logoutButtonFinder);

      // Log back in with new pin
      await enterPin(tester, longPin);

      // Press button with next
      await tester.tapAndSettle(nextButtonFinder);

      // Go back to more tab
      await tester.tapAndSettle(find.byKey(const Key("nav_button_more")));

      // Open settings screen again
      await tester.tapAndSettle(
        find.byKey(const Key("open_settings_screen_button")),
      );

      // Scroll to and press change pin button
      await tester.scrollUntilVisible(changePinButtonFinder, 50);
      await tester.tapAndSettle(changePinButtonFinder);

      // Enter old pin
      await enterPin(tester, longPin);

      // Press next button
      await tester.tapAndSettle(
        nextButtonFinder,
        duration: const Duration(milliseconds: 750),
      );

      // Press prefer shorter pin link
      final shorterPinLinkFinder = find
          .text("Prefer a shorter PIN?")
          .hitTestable();
      await tester.tapAndSettle(shorterPinLinkFinder);

      // Enter new pin and press next
      await enterPin(tester, shortPin);
      await tester.tapAndSettle(nextButtonFinder);

      // Re-enter new pin: it checks itself once full
      await enterPin(tester, shortPin);

      await tester.waitFor(confirmPinResetDialogFinder);

      // Confirm it
      await tester.tapAndSettle(find.byKey(const Key("dialog_confirm_button")));

      // Expect snack bar
      await tester.waitFor(
        snackBarFinder,
        timeout: const Duration(seconds: 15),
      );

      // Wait for snackbar to disappear
      await tester.waitUntilDisappeared(
        snackBarFinder,
        timeout: const Duration(seconds: 5),
      );

      // Go back to MoreTab
      await tester.tapAndSettle(backButtonFinder);

      // Log out
      await tester.scrollUntilVisible(logoutButtonFinder, 100);
      await tester.tapAndSettle(logoutButtonFinder);

      // Log back in with short pin
      await enterPin(tester, shortPin);

      // Expect home screen
      final homeScreenFinder = find.byType(HomeScreen);
      expect(homeScreenFinder, findsOneWidget);
    });

    testWidgets("reset-from-settings", (tester) async {
      await initAndNavToSettingsScreen(tester);

      var deleteFinder = find.byKey(const Key("delete_link"));

      // Tap on option to delete everything and start over
      await tester.scrollUntilVisible(deleteFinder, 75);
      await tester.tapAndSettle(deleteFinder);

      // Tap on the confirmation to delete all data
      await tester.tapAndSettle(find.text("Yes, delete everything"));

      // Check whether the enrollment screen is shown
      expect(find.byType(EnrollmentScreen), findsOneWidget);
    });

    testWidgets("change-language", (tester) async {
      await initAndNavToSettingsScreen(tester);

      final changeLanguageLinkFinder = find.byKey(
        const Key("change_language_link"),
      );

      // Tap on option to delete everything and start over
      await tester.scrollUntilVisible(changeLanguageLinkFinder, 75);
      await tester.tapAndSettle(changeLanguageLinkFinder);

      // Expect change language screen
      expect(find.byType(ChangeLanguageScreen), findsOneWidget);

      // Check the actual system app language
      final appFinder = find.byType(App);
      var appWidget = appFinder.evaluate().single.widget as App;
      expect(appWidget.forcedLocale?.languageCode, "en");

      // Expect the language toggle be visible
      final systemLanguageToggleFinder = find.byKey(
        const Key("use_system_language_toggle"),
      );
      expect(systemLanguageToggleFinder, findsOneWidget);

      // Find the actual toggle
      final systemLanguageSwitchFinder = find.descendant(
        of: systemLanguageToggleFinder,
        matching: find.byType(CupertinoSwitch),
      );

      // Expect the use system language toggle to be on
      expect(
        (systemLanguageSwitchFinder.evaluate().single.widget as CupertinoSwitch)
            .value,
        true,
      );

      // System language radio should not be visible
      final systemLanguageRadioFinder = find.byKey(
        const Key("language_select"),
      );
      expect(systemLanguageRadioFinder, findsNothing);

      // Tap on the toggle to turn off the use system language
      await tester.tapAndSettle(systemLanguageToggleFinder);

      // The system language radio should now be visible
      expect(systemLanguageRadioFinder, findsOneWidget);

      // Expect the use system language toggle to be off
      expect(
        (systemLanguageSwitchFinder.evaluate().single.widget as CupertinoSwitch)
            .value,
        false,
      );

      // Press the option for Dutch
      await tester.tapAndSettle(find.text("Nederlands"));
      await tester.pumpAndSettle();

      // Refresh app widget
      appWidget = appFinder.evaluate().single.widget as App;

      // Language of the app should now be Dutch
      expect(appWidget.forcedLocale?.languageCode, "nl");

      // This should be reflected in the app bar title. Re-translating is
      // asynchronous — Localizations reloads its delegates and keeps serving the
      // old locale until they resolve — and no frame is scheduled meanwhile, so
      // pumpAndSettle can return while the title still reads English.
      final appBarFinder = find.byType(YiviAppBar);
      final dutchTitleFinder = find.descendant(
        of: appBarFinder,
        matching: find.text("Taal"),
      );
      await tester.waitFor(dutchTitleFinder);
      expect(dutchTitleFinder, findsOneWidget);

      // Toggle the use system language again
      await tester.tapAndSettle(systemLanguageToggleFinder);

      // Refresh app widget
      appWidget = appFinder.evaluate().single.widget as App;

      // Language of the app should now be English again
      expect(appWidget.forcedLocale?.languageCode, "en");

      // This should be reflected in the app bar title
      final englishTitleFinder = find.descendant(
        of: appBarFinder,
        matching: find.text("Language"),
      );
      await tester.waitFor(englishTitleFinder);
      expect(englishTitleFinder, findsOneWidget);
    });
  });
}

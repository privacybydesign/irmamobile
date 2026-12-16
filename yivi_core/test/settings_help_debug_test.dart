import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/client_preferences.dart";
import "package:yivi_core/src/models/event.dart";
import "package:yivi_core/src/screens/change_language/change_language_screen.dart";
import "package:yivi_core/src/screens/need_help/need_help_screen.dart";
import "package:yivi_core/src/screens/settings/settings_screen.dart";
import "package:yivi_core/src/widgets/feedback/dialog.dart";
import "package:yivi_core/src/widgets/surfaces/inset_group.dart";

import "support/onboarding_v2_harness.dart";

class _Bridge extends RecordingBridge {
  void send(Event event) => addEvent(event);
}

void main() {
  late IrmaRepository repo;

  setUp(() async {
    final bridge = _Bridge();
    repo = IrmaRepository(
      client: bridge,
      preferences: await freshPreferences(),
    );
    // What the Go core sends at start-up; Settings reads the developer mode
    // from it.
    bridge.send(
      ClientPreferencesEvent(
        clientPreferences: ClientPreferences(developerMode: false),
      ),
    );
  });
  tearDown(() => repo.close());

  void phone(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1600);
    addTearDown(tester.view.reset);
  }

  group("settings", () {
    testWidgets("switches with their explanation, Appearance, then Other", (
      tester,
    ) async {
      phone(tester);
      await pumpHome(tester, repo: repo, home: SettingsScreen());
      await settle(tester);
      await tester.pumpAndSettle();

      // Switches, Appearance (light / dark / system), Other.
      expect(find.byType(InsetGroup), findsNWidgets(3));
      expect(find.text("Appearance"), findsOneWidget);
      // The explanation sits in the row, under the label.
      final label = tester.getRect(find.text("Error and app status reporting"));
      final explanation = tester.getRect(
        find.textContaining("Yivi never gets your data"),
      );
      expect(explanation.top, greaterThan(label.top));
      expect(explanation.left, label.left);

      expect(find.text("Other"), findsOneWidget);
      expect(find.text("English"), findsOneWidget, reason: "current language");
      expect(find.byKey(const Key("delete_link")), findsOneWidget);
    });

    testWidgets("delete asks with a red, destructive dialog", (tester) async {
      phone(tester);
      await pumpHome(tester, repo: repo, home: SettingsScreen());
      await settle(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key("delete_link")));
      await tester.pumpAndSettle();

      expect(find.byType(ToneDisc), findsOneWidget);
      expect(find.text("Yes, delete everything"), findsOneWidget);
      await tester.tap(find.byKey(const Key("dialog_cancel_button")));
      await tester.pumpAndSettle();
    });
  });

  testWidgets("language: the options as a group with a tick", (tester) async {
    phone(tester);
    await repo.preferences.preferredLanguageCode.set("en");
    await pumpHome(tester, repo: repo, home: ChangeLanguageScreen());
    await settle(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key("language_select")), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  testWidgets("Need help: the problems in groups, and something else", (
    tester,
  ) async {
    phone(tester);
    await pumpHome(tester, repo: repo, home: const NeedHelpScreen());
    await tester.pumpAndSettle();

    // On the page and, until it scrolls under, hidden in the bar.
    expect(find.text("What are you running into?"), findsNWidgets(2));
    expect(find.text("With an organization"), findsOneWidget);
    expect(find.text("Your data"), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key("need_help_problem_other")),
      300,
    );
    expect(find.text("The Yivi app"), findsOneWidget);
  });
}

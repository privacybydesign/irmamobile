import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_preferences.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/providers/email_linking_provider.dart";
import "package:yivi_core/src/providers/irma_repository_provider.dart";
import "package:yivi_core/src/providers/preferences_provider.dart";
import "package:yivi_core/src/screens/settings/settings_screen.dart";

import "support/onboarding_v2_harness.dart";
import "support/test_app.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late IrmaPreferences prefs;

  /// Whether the keyshare server's link endpoint is known.
  var linkingOffered = false;

  setUp(() async {
    prefs = await freshPreferences();
    linkingOffered = false;
  });

  Future<void> pumpSettings(WidgetTester tester) async {
    final widget = testApp(
      SettingsScreen(),
      overrides: [
        preferencesProvider.overrideWithValue(prefs),
        irmaRepositoryProvider.overrideWithValue(
          IrmaRepository(client: RecordingBridge(), preferences: prefs),
        ),
        emailLinkingOfferedProvider.overrideWithValue(linkingOffered),
      ],
    );

    await tester.runAsync(() async {
      await tester.pumpWidget(widget);
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets("has no e-mail entry when linking is not offered", (
    tester,
  ) async {
    await pumpSettings(tester);

    expect(find.byKey(const Key("link_email_link")), findsNothing);
    expect(find.text("Link email address"), findsNothing);
  });

  testWidgets("offers to link an e-mail address when offered", (tester) async {
    linkingOffered = true;
    await pumpSettings(tester);

    expect(find.byKey(const Key("link_email_link")), findsOneWidget);
    expect(find.text("Link email address"), findsOneWidget);
  });

  testWidgets("drops the entry once an address is linked", (tester) async {
    linkingOffered = true;
    await prefs.emailLinked.set(true);
    await pumpSettings(tester);

    expect(find.byKey(const Key("link_email_link")), findsNothing);
  });
}

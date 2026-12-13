import "package:flutter_test/flutter_test.dart";
import "package:integration_test/integration_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/screens/activity/activity_detail_screen.dart";
import "package:yivi_core/src/screens/activity/widgets/activity_detail_parts.dart";
import "package:yivi_core/src/screens/session/result/issuance_success_screen.dart";

import "helpers/helpers.dart";
import "helpers/issuance_helpers.dart";
import "irma_binding.dart";
import "util.dart";

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final irmaBinding = IntegrationTestIrmaBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;

  group("activity", () {
    // Initialize the app's repository for integration tests (enable developer mode, etc.)
    setUp(() => irmaBinding.setUp());
    tearDown(() => irmaBinding.tearDown());

    testWidgets("issuance", (tester) async {
      await pumpAndUnlockApp(tester, irmaBinding.repository);

      await tester.tap(find.byKey(const Key("nav_button_activity")));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text("There are no logged activities yet"), findsOneWidget);

      await issueMunicipalityPersonalData(tester, irmaBinding);
      await tester.pumpAndSettle();

      expect(find.byType(IssuanceSuccessScreen), findsOneWidget);
      await tester.tapAndSettle(find.text("OK"));

      await tester.tap(find.byKey(const Key("nav_button_activity")));
      await tester.pump(const Duration(seconds: 1));

      // Tap on the Demo Municipality card
      // The entry is named after who gave the card: its issuer.
      await tester.tapAndSettle(find.text("Demo Municipality").first);

      // Check if the correct detail screen is rendered
      expect(find.byType(ActivityDetailsScreen), findsOneWidget);
      expect(find.byType(ActivityHeroHeader), findsOneWidget);

      expect(find.text("You got 1 card from"), findsOneWidget);
      // The hero: who, and when in two pills, e.g. "Sunday, October 18,
      // 2026" and "2:32 PM".
      expect(
        find.descendant(
          of: find.byKey(const Key("activity_hero_date")),
          matching: find.textContaining(
            RegExp(r"^[A-Z][a-z]+, [A-Z][a-z]+ \d{1,2}, \d{4}$"),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key("activity_hero_time")),
          matching: find.textContaining(RegExp(r"^\d{1,2}:\d{2}")),
        ),
        findsOneWidget,
      );

      // Find the activity card and check the content
      final activityCardFinder = find.byType(ActivityCredentialTile).first;
      await evaluateCredentialCard(
        tester,
        activityCardFinder,
        credentialName: "Demo Personal data",
        issuerName: "Demo Municipality",
        attributes: [
          ("Full name", "W.L. de Bruijn"),
          ("Initials", "W.L."),
          ("First names", "Willeke Liselotte"),
          ("Prefix", "de"),
          ("Surname", "de Bruijn"),
          ("Family name", "Bruijn"),
          ("Gender", "V"),
          ("Date of birth", "10-04-1965"),
          // A card lists every overNN attribute as a row of its own; only a
          // disclosure and a document issuance fold them into one age row.
          ("Over 12", "Yes"),
          ("Over 16", "Yes"),
          ("Over 18", "Yes"),
          ("Over 21", "Yes"),
          ("Over 65", "No"),
          ("Dutch nationality", "Yes"),
          ("City of birth", "Arnhem"),
          ("Country of birth", "Arnhem"),
          ("BSN", "999999990"),
          ("Assurance level", "Substantieel"),
        ],
      );
    });
  });
}

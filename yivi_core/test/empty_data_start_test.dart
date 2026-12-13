import "package:flutter_test/flutter_test.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/screens/data/empty_data_start.dart";

import "support/devices.dart";
import "support/onboarding_v2_harness.dart";

void main() {
  late IrmaRepository repo;

  setUp(() async {
    repo = IrmaRepository(
      client: RecordingBridge(),
      preferences: await freshPreferences(),
    );
  });
  tearDown(() => repo.close());

  Future<void> pump(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = iphone14;
    addTearDown(tester.view.reset);
    // The pictures loop; standing still, the screen settles.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpRoutes(
      tester,
      repo: repo,
      initialLocation: "/",
      routes: [
        GoRoute(
          path: "/",
          builder: (_, _) => const Scaffold(body: EmptyDataStart()),
        ),
      ],
    );
    await tester.pump();
  }

  // What shows: the guide's steps also hold unseen copies of each other
  // (for one sheet size), which take no taps.
  Finder seen(String text) => find.text(text).hitTestable();

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets("quiet: no data yet, one sentence, one line for the unsure", (
    tester,
  ) async {
    await pump(tester);
    expect(find.text("No data yet"), findsOneWidget);
    expect(
      find.text("Scan a QR code or tap “Open Yivi app” on a website."),
      findsOneWidget,
    );
    expect(find.text("Not sure what to do next?"), findsOneWidget);
    // No buttons of its own: Scan and + are in the bar.
    expect(find.byKey(const Key("empty_guide_screen")), findsNothing);
  });

  testWidgets("the guide asks where a website asked, then one step", (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, "empty_data_unsure");
    expect(seen("Where did a website ask for Yivi?"), findsWidgets);
    expect(seen("On another screen"), findsOneWidget);
    expect(seen("On this phone"), findsOneWidget);
    expect(seen("Nowhere"), findsOneWidget);
    expect(seen("I downloaded the app myself"), findsOneWidget);

    await tap(tester, "empty_guide_screen");
    expect(find.byKey(const Key("empty_guide_screen_page")), findsOneWidget);
    expect(seen("Scan the QR code on the other device"), findsOneWidget);
    expect(
      seen("No QR code there any more? Reload the page there."),
      findsOneWidget,
    );
    expect(find.byKey(const Key("empty_guide_screen_go")), findsOneWidget);

    // Back to the question, and on to this phone: Got it closes the guide.
    await tester.tap(find.bySemanticsLabel("Go back").last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key("empty_guide_screen_page")), findsNothing);
    await tap(tester, "empty_guide_phone");
    expect(seen("Go back to the website"), findsOneWidget);
    await tap(tester, "empty_guide_phone_go");
    expect(seen("On another screen"), findsNothing);
    expect(seen("No data yet"), findsOneWidget);
  });

  testWidgets("nowhere: put your first data in, without a note", (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, "empty_data_unsure");
    await tap(tester, "empty_guide_self");
    expect(seen("Put your first data in the app"), findsOneWidget);
    expect(seen("Add data"), findsOneWidget);
  });
}

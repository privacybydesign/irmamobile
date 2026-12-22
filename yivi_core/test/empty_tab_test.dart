import "package:flutter_test/flutter_test.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/screens/data/empty_data_pictures.dart";
import "package:yivi_core/src/screens/home/widgets/empty_tab.dart";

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

  /// Where the picture ends and the heading starts, for a tab with [text]
  /// under its heading.
  Future<(double, double)> place(
    WidgetTester tester,
    EmptyPictureKind picture,
    String text,
  ) async {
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
          builder: (_, _) => Scaffold(
            body: EmptyTab(
              key: ValueKey(picture),
              picture: picture,
              words: EmptyTabWords(
                picture: picture,
                title: "Nothing yet",
                text: text,
              ),
            ),
          ),
        ),
      ],
    );
    await tester.pump();
    return (
      tester.getBottomLeft(find.byType(EmptyDataPicture)).dy,
      tester.getTopLeft(find.text("Nothing yet")).dy,
    );
  }

  testWidgets("the picture and the heading are at one place on every tab, "
      "however long the sentence", (tester) async {
    final short = await place(tester, EmptyPictureKind.activity, "Short.");
    final long = await place(
      tester,
      EmptyPictureKind.notifications,
      List.filled(12, "A much longer sentence.").join(" "),
    );
    expect(long, short);
    // The picture stands on the middle of the room between the bars.
    expect(short.$2 - short.$1, 20);
    expect(tester.getSize(find.byType(EmptyDataPicture)), const Size(240, 180));
  });
}

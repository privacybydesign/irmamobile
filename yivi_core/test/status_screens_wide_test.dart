import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/screens/error/error_screen.dart";
import "package:yivi_core/src/screens/error/no_internet_screen.dart";
import "package:yivi_core/src/screens/name_changed/name_changed_screen.dart";
import "package:yivi_core/src/widgets/layout/legacy_material_bridge.dart";

import "support/devices.dart";
import "support/onboarding_v2_harness.dart";

// The status screens on wide windows (wide-screens plan §12): sideways the
// picture left and the text right with the buttons under the text; a tablet
// upright one centred column of 440; on a tablet the disc half as large
// again. Upright on a phone the buttons stay in the bar at the bottom.

const _primary = Key("bottom_bar_primary");
const _secondary = Key("bottom_bar_secondary");

void main() {
  late IrmaRepository repo;

  setUp(() async {
    repo = IrmaRepository(
      client: RecordingBridge(),
      preferences: await freshPreferences(),
    );
  });
  tearDown(() => repo.close());

  Future<void> pump(WidgetTester tester, Size size, Widget home) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await pumpHome(
      tester,
      repo: repo,
      home: LegacyMaterialBridge(child: home),
    );
    await tester.pumpAndSettle();
  }

  Rect rectOf(WidgetTester tester, Finder f) => tester.getRect(f.first);

  /// The disc around the name-changed logo, as drawn (scaled on a tablet).
  Rect logoDisc(WidgetTester tester) => tester.getRect(
    find
        .ancestor(of: find.byType(Image), matching: find.byType(DecoratedBox))
        .first,
  );

  /// Buttons under the text, at most 360 wide together, and above the
  /// bottom of the window.
  void expectUnderText(
    WidgetTester tester, {
    required Size size,
    required Rect text,
    required bool centred,
  }) {
    final primary = rectOf(tester, find.byKey(_primary));
    final secondary = find.byKey(_secondary).evaluate().isEmpty
        ? null
        : rectOf(tester, find.byKey(_secondary));
    final group = secondary == null
        ? primary
        : primary.expandToInclude(secondary);
    expect(group.top, greaterThan(text.bottom));
    expect(group.width, lessThanOrEqualTo(360));
    if (centred) {
      expect(group.center.dx, moreOrLessEquals(text.center.dx, epsilon: 1));
    } else {
      expect(group.left, moreOrLessEquals(text.left, epsilon: 1));
    }
    if (secondary != null) {
      // Side by side, the main one at the end.
      expect(
        secondary.center.dy,
        moreOrLessEquals(primary.center.dy, epsilon: 1),
      );
      expect(secondary.right, lessThan(primary.left));
    }
  }

  group("name changed", () {
    Widget screen() => NameChangedScreen(onContinuePressed: () {});

    testWidgets("upright phone: the button in the bar at the bottom", (
      tester,
    ) async {
      await pump(tester, iphone16Pro, screen());
      final button = rectOf(tester, find.byKey(_primary));
      expect(button.bottom, greaterThan(iphone16Pro.height - 60));
      expect(button.width, greaterThan(360));
      expect(logoDisc(tester).width, moreOrLessEquals(140));
    });

    for (final (name, size, tablet) in [
      ("phone sideways", iphone16ProSideways, false),
      ("tablet sideways", ipadAirSideways, true),
    ]) {
      testWidgets("$name: logo left, text and the button right", (
        tester,
      ) async {
        await pump(tester, size, screen());
        final title = rectOf(
          tester,
          find.text("IRMA has a new name and a new look: Yivi"),
        );
        final disc = logoDisc(tester);
        expect(disc.right, lessThan(title.left));
        expect(disc.width, moreOrLessEquals(tablet ? 210 : 140));
        expectUnderText(tester, size: size, text: title, centred: false);
        // Not in a bar at the bottom: the scroll's own margin below it.
        expect(
          rectOf(tester, find.byKey(_primary)).bottom,
          lessThanOrEqualTo(size.height - 32),
        );
      });
    }

    testWidgets("tablet upright: one centred column of 440, the button "
        "under the text", (tester) async {
      await pump(tester, ipadAir, screen());
      final title = rectOf(
        tester,
        find.text("IRMA has a new name and a new look: Yivi"),
      );
      final disc = logoDisc(tester);
      expect(disc.width, moreOrLessEquals(210));
      expect(disc.bottom, lessThan(title.top));
      expect(title.width, lessThanOrEqualTo(440));
      expect(title.center.dx, moreOrLessEquals(ipadAir.width / 2, epsilon: 1));
      expectUnderText(tester, size: ipadAir, text: title, centred: true);
      expect(
        rectOf(tester, find.byKey(_primary)).bottom,
        lessThan(ipadAir.height - 200),
      );
    });
  });

  group("no internet", () {
    Widget screen() => NoInternetScreen(onTapClose: () {}, onTapRetry: () {});

    testWidgets("upright phone: both buttons in the bar at the bottom", (
      tester,
    ) async {
      await pump(tester, iphone16Pro, screen());
      final primary = rectOf(tester, find.byKey(_primary));
      final secondary = rectOf(tester, find.byKey(_secondary));
      expect(secondary.top, greaterThan(primary.bottom));
      expect(secondary.bottom, greaterThan(iphone16Pro.height - 60));
    });

    for (final (size, centred) in [
      (iphone16ProSideways, false),
      (ipadAir, true),
      (ipadAirSideways, false),
    ]) {
      testWidgets("$size: the two buttons side by side under the text", (
        tester,
      ) async {
        await pump(tester, size, screen());
        final message = rectOf(
          tester,
          find.text(
            "Please make sure your device has a functional internet "
            "connection.",
          ),
        );
        expectUnderText(tester, size: size, text: message, centred: centred);
      });
    }
  });

  group("error", () {
    Widget screen() =>
        ErrorScreen(onTapClose: () {}, details: "SessionError: transport");

    testWidgets("upright phone: the badge 140, the button at the bottom", (
      tester,
    ) async {
      await pump(tester, iphone16Pro, screen());
      expect(
        rectOf(tester, find.byKey(const Key("error_badge"))).width,
        moreOrLessEquals(140),
      );
      final ask = rectOf(tester, find.byKey(const Key("error_report_ask")));
      final link = rectOf(
        tester,
        find.byKey(const Key("error_details_toggle")),
      );
      expect(link.center.dx, moreOrLessEquals(ask.center.dx, epsilon: 1));
      expect(
        rectOf(tester, find.byKey(_primary)).bottom,
        greaterThan(iphone16Pro.height - 60),
      );
    });

    for (final (name, size, tablet, sideways) in [
      ("phone sideways", iphone16ProSideways, false, true),
      ("tablet upright", ipadAir, true, false),
      ("tablet sideways", ipadAirSideways, true, true),
    ]) {
      testWidgets("$name: the report, the link, then the button", (
        tester,
      ) async {
        await pump(tester, size, screen());
        final badge = rectOf(tester, find.byKey(const Key("error_badge")));
        expect(badge.width, moreOrLessEquals(tablet ? 210 : 140));
        final title = rectOf(tester, find.text("Sorry, something went wrong"));
        if (sideways) {
          expect(badge.right, lessThan(title.left));
        } else {
          expect(badge.bottom, lessThan(title.top));
        }
        final ask = rectOf(tester, find.byKey(const Key("error_report_ask")));
        final link = rectOf(
          tester,
          find.byKey(const Key("error_details_toggle")),
        );
        expect(ask.top, greaterThan(title.bottom));
        expect(link.top, greaterThan(ask.bottom));
        if (sideways) {
          // At the start of the text, as the report above it.
          expect(link.left, moreOrLessEquals(ask.left, epsilon: 1));
        } else {
          expect(ask.width, moreOrLessEquals(440));
          expect(link.center.dx, moreOrLessEquals(ask.center.dx, epsilon: 1));
        }
        expectUnderText(tester, size: size, text: link, centred: !sideways);
      });
    }
  });
}

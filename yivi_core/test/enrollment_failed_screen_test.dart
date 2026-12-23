import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/session.dart";
import "package:yivi_core/src/screens/enrollment/enrollment_failed_screen.dart";
import "package:yivi_core/src/widgets/bars/app_bar.dart";
import "package:yivi_core/src/widgets/feedback/error_badge.dart";
import "package:yivi_core/src/widgets/feedback/error_status_screen.dart";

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

  Future<void> pumpFailed(
    WidgetTester tester,
    SessionError error, {
    Size size = iphone14,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await pumpHome(
      tester,
      repo: repo,
      home: EnrollmentFailedScreen(
        error: error,
        onPrevious: () {},
        onRetryEnrollment: () {},
      ),
    );
    await settle(tester);
  }

  testWidgets("says why setting up failed, and shows the whole error", (
    tester,
  ) async {
    final error = SessionError(
      errorType: "serverResponse",
      info: "keyshare registration",
      wrappedError: "unexpected status 500",
      remoteStatus: 500,
      remoteError: RemoteError(
        status: 500,
        errorName: "EXCEPTION",
        description: "The keyshare server could not store the account",
      ),
    );
    await pumpFailed(tester, error);

    expect(
      find.text(
        "Yivi could not set up your app: "
        "The keyshare server could not store the account",
      ),
      findsOneWidget,
    );
    expect(find.text("Something went wrong."), findsNothing);

    await tester.tap(find.byKey(const Key("error_details_toggle")));
    // The details come up in a sheet.
    await tester.pumpAndSettle();
    expect(find.text(error.toString()), findsOneWidget);
  });

  testWidgets("without internet, says so", (tester) async {
    await pumpFailed(
      tester,
      SessionError(errorType: "transport", info: "dial tcp: no route"),
    );
    expect(find.text("No internet connection"), findsOneWidget);
  });

  final keyshareError = SessionError(
    errorType: "serverResponse",
    info: "keyshare registration",
    remoteError: RemoteError(
      description: "The keyshare server could not store the account",
    ),
  );
  const message =
      "Yivi could not set up your app: "
      "The keyshare server could not store the account";

  for (final (name, size) in [
    ("phone upright", iphone14),
    ("phone sideways", iphone16ProSideways),
  ]) {
    testWidgets("$name: Retry in the bar at the bottom, across the screen", (
      tester,
    ) async {
      await pumpFailed(tester, keyshareError, size: size);
      expect(find.byType(ErrorStatusScreen), findsOneWidget);
      expect(find.byType(YiviBackButton), findsOneWidget);
      expect(find.byKey(const Key("bottom_bar_primary")), findsOneWidget);
    });
  }

  for (final (name, size) in [
    ("tablet upright", ipadAir),
    ("tablet sideways", ipadAirSideways),
  ]) {
    testWidgets("$name: as the done page, Retry right under the text", (
      tester,
    ) async {
      await pumpFailed(tester, keyshareError, size: size);
      expect(find.byType(ErrorStatusScreen), findsNothing);
      // The bar with the back arrow stays.
      expect(find.byType(YiviBackButton), findsOneWidget);
      expect(find.text("Something went wrong"), findsOneWidget);

      final text = tester.getRect(find.text(message));
      final link = tester.getRect(
        find.byKey(const Key("error_details_toggle")),
      );
      final retry = tester.getRect(find.byKey(const Key("bottom_bar_primary")));
      final badge = tester.getRect(find.byType(ErrorBadge));
      // Under the text and the details, not at the bottom of the screen.
      expect(link.top, greaterThan(text.bottom));
      expect(retry.top, greaterThan(link.bottom));
      expect(retry.top - text.bottom, lessThan(140));
      expect(retry.bottom, lessThan(size.height - 100));
      if (size.width > size.height) {
        // The badge on the left, the text and Retry on the right, as wide
        // as their column.
        expect(badge.right, lessThan(size.width / 2));
        expect(text.left, greaterThan(size.width / 2));
        expect(retry.left, moreOrLessEquals(text.left, epsilon: 0.5));
      } else {
        // One centred column at the width of the done page's.
        expect(badge.center.dx, moreOrLessEquals(size.width / 2));
        expect(retry.center.dx, moreOrLessEquals(size.width / 2));
        expect(retry.width, 560);
      }

      await tester.tap(find.byKey(const Key("error_details_toggle")));
      await tester.pumpAndSettle();
      expect(find.text(keyshareError.toString()), findsOneWidget);
    });
  }

  test("the reason: the server's word first, then what lies underneath", () {
    expect(
      enrollmentFailureReason(
        SessionError(errorType: "x", info: "i", wrappedError: "w"),
      ),
      "w",
    );
    expect(
      enrollmentFailureReason(SessionError(errorType: "x", info: "i")),
      "i",
    );
    expect(
      enrollmentFailureReason(SessionError(errorType: "x", info: "")),
      "x",
    );
  });
}

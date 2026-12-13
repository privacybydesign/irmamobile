import "package:flutter_test/flutter_test.dart";

import "support/onboarding_v2_harness.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("review state starts at zero", () async {
    final prefs = await freshPreferences();
    expect(prefs.reviewSuccessCount.value, 0);
    expect(prefs.reviewTimesAsked.value, 0);
    expect(prefs.reviewLastAskEpochMs.value, 0);
    expect(prefs.reviewDone.value, isFalse);
  });

  test("incrementReviewSuccessCount adds one each call", () async {
    final prefs = await freshPreferences();
    await prefs.incrementReviewSuccessCount();
    await prefs.incrementReviewSuccessCount();
    expect(prefs.reviewSuccessCount.value, 2);
  });

  test("recordReviewAsked bumps the ask count and stamps the time", () async {
    final prefs = await freshPreferences();
    await prefs.recordReviewAsked(nowEpochMs: 1234);

    expect(prefs.reviewTimesAsked.value, 1);
    expect(prefs.reviewLastAskEpochMs.value, 1234);

    await prefs.recordReviewAsked(nowEpochMs: 5678);
    expect(prefs.reviewTimesAsked.value, 2);
    expect(prefs.reviewLastAskEpochMs.value, 5678);
  });

  test("setReviewDone persists", () async {
    final prefs = await freshPreferences();
    await prefs.reviewDone.set(true);
    expect(prefs.reviewDone.value, isTrue);
  });
}

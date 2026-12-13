import "package:flutter_test/flutter_test.dart";

/// Pumps [rounds] frames [step] apart, letting work on the real event loop
/// (preference writes, the repository's streams) run before each: it does not
/// run on the test's fake clock.
Future<void> pumpRealAsync(
  WidgetTester tester, {
  int rounds = 10,
  Duration step = const Duration(milliseconds: 50),
}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(step);
  }
}

/// A fixed number of frames: the pictures animate on, so pumpAndSettle
/// would not end.
Future<void> frames(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

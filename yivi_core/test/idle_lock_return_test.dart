import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/providers/idle_lock.dart";

/// Coming back from the background: the lock is decided at once, on the first
/// step back, and the platform's cover is let go once the app has drawn itself
/// as it is then.
void main() {
  void send(WidgetTester tester, List<AppLifecycleState> states) {
    for (final state in states) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  Future<void> background(WidgetTester tester) async {
    send(tester, [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);
    // On the real clock, the one the lock reads.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }

  late int locks;
  late int reveals;

  IdleLock idleLock({required Duration background}) {
    locks = 0;
    reveals = 0;
    final idle = IdleLock(
      background: background,
      foreground: const Duration(hours: 1),
      lock: () => locks++,
      reveal: () => reveals++,
    );
    return idle;
  }

  testWidgets("locks on the first step back, before the app is active", (
    tester,
  ) async {
    final idle = idleLock(background: Duration.zero);
    await background(tester);

    send(tester, [AppLifecycleState.hidden]);

    expect(locks, 1);
    send(tester, [AppLifecycleState.inactive, AppLifecycleState.resumed]);
    expect(locks, 1, reason: "one return, one lock");
    idle.dispose();
  });

  testWidgets("the cover is let go after two frames, also when the app never "
      "gets to active: a biometric prompt can be in front of it from the "
      "return on", (tester) async {
    final idle = idleLock(background: Duration.zero);
    await background(tester);

    send(tester, [AppLifecycleState.hidden, AppLifecycleState.inactive]);
    expect(reveals, 0);
    await tester.pump();
    expect(reveals, 0, reason: "the first frame has yet to reach the screen");
    await tester.pump();
    expect(reveals, 1);

    send(tester, [AppLifecycleState.resumed]);
    await tester.pump();
    await tester.pump();
    expect(reveals, 1, reason: "one return, one reveal");
    idle.dispose();
  });

  testWidgets("the cover also goes after a short time away, without a lock", (
    tester,
  ) async {
    final idle = idleLock(background: const Duration(hours: 1));
    await background(tester);

    send(tester, [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    await tester.pump();
    await tester.pump();

    expect(locks, 0);
    expect(reveals, 1);
    idle.dispose();
  });

  testWidgets("briefly inactive without a pause: no lock and no cover to let "
      "go", (tester) async {
    final idle = idleLock(background: Duration.zero);

    send(tester, [AppLifecycleState.inactive, AppLifecycleState.resumed]);
    await tester.pump();
    await tester.pump();

    expect(locks, 0);
    expect(reveals, 0);
    idle.dispose();
  });
}

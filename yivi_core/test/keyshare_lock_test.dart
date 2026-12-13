import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/delete_keyshare_tokens_event.dart";

import "support/onboarding_v2_harness.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("lock() drops the keyshare token so sessions require the PIN", () async {
    final bridge = RecordingBridge();
    final repo = IrmaRepository(
      client: bridge,
      preferences: await freshPreferences(),
    );
    addTearDown(repo.close);

    repo.appLock.lock();

    expect(
      bridge.dispatched.whereType<DeleteKeyshareTokensEvent>(),
      isNotEmpty,
      reason: "lock() must tell irmago to delete the keyshare tokens",
    );
  });
}

import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/util/nfc_tag_guard.dart";

const _guardChannel = MethodChannel("test/nfc_tag_guard");
const _nfcKitChannel = MethodChannel("flutter_nfc_kit/method");

/// A passport chip, as flutter_nfc_kit reports it after a poll.
const _passportTag =
    '{"type": "iso7816", "id": "01020304", "standard": "ISO 14443-4 (Type B)"}';

/// Lets the platform calls the guard queued go through.
Future<void> _settle() async {
  for (var i = 0; i < 3; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// The calls to the guard's channel and to flutter_nfc_kit, in the order the
  /// platform got them, and what the test's read did in between.
  late List<String> log;
  late NfcTagGuard guard;

  /// Holds back the answer to the next "stopIgnoringTags", when set.
  Completer<void>? stopIgnoringGate;

  setUp(() {
    log = [];
    stopIgnoringGate = null;
    guard = NfcTagGuard(channel: _guardChannel);
    messenger.setMockMethodCallHandler(_guardChannel, (call) async {
      log.add(call.method);
      if (call.method == "stopIgnoringTags") await stopIgnoringGate?.future;
      return null;
    });
    messenger.setMockMethodCallHandler(_nfcKitChannel, (call) async {
      log.add("nfc kit ${call.method}");
      return call.method == "poll" ? _passportTag : "";
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(_guardChannel, null);
    messenger.setMockMethodCallHandler(_nfcKitChannel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  group("NfcTagGuard", () {
    test("ignores tags from the hold until it is released", () async {
      final hold = guard.hold();
      await _settle();
      expect(log, ["ignoreTags"]);

      hold.release();
      await _settle();
      expect(log, ["ignoreTags", "stopIgnoringTags"]);
    });

    test("a read starts once the guard stepped aside, and tags are ignored "
        "again after it", () async {
      final hold = guard.hold();
      stopIgnoringGate = Completer();
      final readDone = Completer<String>();

      final result = hold.whileReading(() {
        log.add("read");
        return readDone.future;
      });
      await _settle();
      expect(log, ["ignoreTags", "stopIgnoringTags"]);

      stopIgnoringGate!.complete();
      await _settle();
      expect(log, ["ignoreTags", "stopIgnoringTags", "read"]);

      readDone.complete("document");
      expect(await result, "document");
      expect(log, ["ignoreTags", "stopIgnoringTags", "read", "ignoreTags"]);
    });

    test("a read that fails ignores tags again too", () async {
      final hold = guard.hold();

      await expectLater(
        hold.whileReading<void>(() async => throw Exception("tag lost")),
        throwsException,
      );
      expect(log, ["ignoreTags", "stopIgnoringTags", "ignoreTags"]);
    });

    test("with two reads running, as when a retry starts before the read "
        "before it ended, tags are ignored again after the last", () async {
      final hold = guard.hold();
      final first = Completer<void>();
      final second = Completer<void>();

      final firstRead = hold.whileReading(() => first.future);
      final secondRead = hold.whileReading(() => second.future);
      await _settle();
      first.complete();
      await firstRead;
      expect(log, ["ignoreTags", "stopIgnoringTags"]);

      second.complete();
      await secondRead;
      expect(log, ["ignoreTags", "stopIgnoringTags", "ignoreTags"]);
    });

    test("asks again when a finish turned reader mode off", () async {
      guard.hold();
      await _settle();

      await guard.readerModeTurnedOff();
      expect(log, ["ignoreTags", "ignoreTags"]);
    });

    test("leaves reader mode to a read that is running", () async {
      final hold = guard.hold();
      final read = Completer<void>();
      final reading = hold.whileReading(() => read.future);
      await _settle();

      // vcmrtd finishes before every poll of a read.
      await guard.readerModeTurnedOff();
      expect(log, ["ignoreTags", "stopIgnoringTags"]);

      read.complete();
      await reading;
      expect(log, ["ignoreTags", "stopIgnoringTags", "ignoreTags"]);
    });

    test("does nothing once the last hold is released", () async {
      guard.hold().release();
      await _settle();
      log.clear();

      await guard.readerModeTurnedOff();
      expect(log, isEmpty);
    });

    test("a read after the release runs without the guard", () async {
      final hold = guard.hold()..release();
      await _settle();
      log.clear();

      await hold.whileReading(() async => log.add("read"));
      await _settle();
      expect(log, ["read"]);
    });

    test("ignores tags while any hold has no read running", () async {
      final first = guard.hold();
      final second = guard.hold();
      first.release();
      await _settle();
      expect(log, ["ignoreTags"]);

      second.release();
      await _settle();
      expect(log, ["ignoreTags", "stopIgnoringTags"]);
    });

    test("is no error without the native side", () async {
      messenger.setMockMethodCallHandler(_guardChannel, null);
      final hold = guard.hold();

      await expectLater(hold.whileReading(() async => 1), completion(1));
      hold.release();
      await expectLater(guard.readerModeTurnedOff(), completes);
    });

    test("does not call the platform on iOS", () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final hold = guard.hold();
      await hold.whileReading(() async {});
      await guard.readerModeTurnedOff();
      hold.release();
      await _settle();

      expect(log, isEmpty);
    });
  });

  group("GuardedNfcProvider", () {
    test("forceCleanup finishes, and then tags are ignored again", () async {
      guard.hold();
      await _settle();

      await GuardedNfcProvider(guard).forceCleanup();
      await _settle();
      expect(log, ["ignoreTags", "nfc kit finish", "ignoreTags"]);
    });

    test(
      "disconnect after a poll finishes, and then tags are ignored again",
      () async {
        final nfc = GuardedNfcProvider(guard);
        await nfc.connect();
        guard.hold();
        await _settle();

        await nfc.disconnect();
        await _settle();
        expect(log, [
          "nfc kit poll",
          "ignoreTags",
          "nfc kit finish",
          "ignoreTags",
        ]);
      },
    );

    test("disconnect without a tag does not finish, and leaves the guard "
        "alone", () async {
      guard.hold();
      await _settle();

      await GuardedNfcProvider(guard).disconnect();
      await _settle();
      expect(log, ["ignoreTags"]);
    });
  });
}

import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

/// Answers for Android's side of the NfcTagGuard, until the test ends.
///
/// The NFC screen has Android ignore the document while no read runs, and
/// waits for that to be off before it reads. A channel without a handler gets
/// no answer in a widget test, so without this the read never starts.
void answerNfcTagGuardChannel() {
  const channel = MethodChannel("yivi.app/nfc_tag_guard");
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async => null);
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
}

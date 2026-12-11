import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:vcmrtd/vcmrtd.dart";

/// Keeps Android from reacting to a document that is near the phone while no
/// read runs, such as one that stays on the phone after it was read.
///
/// A read puts Android in reader mode (flutter_nfc_kit's poll), and vcmrtd
/// ends it with `FlutterNfcKit.finish()`, which turns reader mode off. To
/// Android, a document that is still on the phone is then an ordinary NFC
/// tag: it finds no app for it, so it sounds, vibrates and shows "No
/// supported application for this NFC tag", over and over while the document
/// stays. While held, the guard keeps reader mode on with a callback that
/// ignores the tag and without platform sounds (`NfcTagGuardPlugin`).
///
/// A read sets reader mode of its own, which replaces the guard's, so the
/// guard steps aside while one runs ([NfcTagHold.whileReading]). The finish
/// that ends a read, or that cleans up when a reader is dropped, turns the
/// guard's reader mode off as well; [GuardedNfcProvider] reports it, so the
/// guard asks for it again.
///
/// Android only; elsewhere it does nothing.
class NfcTagGuard {
  NfcTagGuard({MethodChannel channel = _channel}) : _platform = channel;

  static const _channel = MethodChannel("yivi.app/nfc_tag_guard");

  /// The app's guard, which the document readers report to.
  static final instance = NfcTagGuard();

  final MethodChannel _platform;
  final _holds = <NfcTagHold>{};

  /// Whether the guard's reader mode is on, as far as the guard knows.
  var _ignoring = false;

  /// The platform calls that have not been answered yet, one after the other.
  Future<void>? _calls;

  /// Ignores tags until [NfcTagHold.release], except while a read runs.
  NfcTagHold hold() {
    final hold = NfcTagHold._(this);
    _holds.add(hold);
    _update();
    return hold;
  }

  /// `FlutterNfcKit.finish()` turned reader mode off, the guard's included.
  /// Turns it on again when tags are still to be ignored.
  Future<void> readerModeTurnedOff() {
    _ignoring = false;
    return _update();
  }

  bool get _wanted =>
      _holds.isNotEmpty && _holds.every((hold) => hold._reads == 0);

  /// Asks the platform to ignore tags or to stop, when that changed. Completes
  /// once the platform has done all calls so far.
  Future<void> _update() {
    final wanted = _wanted;
    if (wanted != _ignoring) {
      _ignoring = wanted;
      final method = wanted ? "ignoreTags" : "stopIgnoringTags";
      final previous = _calls;
      late final Future<void> calls;
      calls = _calls =
          (previous == null
                  ? _invoke(method)
                  : previous.then((_) => _invoke(method)))
              .whenComplete(() {
                // Dropped once answered, so later calls start a chain of
                // their own.
                if (identical(_calls, calls)) _calls = null;
              });
    }
    return _calls ?? Future<void>.value();
  }

  Future<void> _invoke(String method) async {
    if (defaultTargetPlatform != .android) return;
    try {
      await _platform.invokeMethod<void>(method);
    } on Exception {
      // No native side, as in a test, or no NFC. Android then reacts to a
      // tag as it would without the guard.
    }
  }
}

/// A screen's wish that tags are ignored, from [NfcTagGuard.hold] until
/// [release].
class NfcTagHold {
  NfcTagHold._(this._guard);

  final NfcTagGuard _guard;
  var _reads = 0;
  var _released = false;

  /// Runs [read] with the guard out of the way: its reader mode would take
  /// the document from the read's own. [read] starts once the guard has
  /// stepped aside; after it, also when it fails, tags are ignored again.
  Future<T> whileReading<T>(Future<T> Function() read) async {
    if (_released) return read();
    _reads += 1;
    try {
      await _guard._update();
      return await read();
    } finally {
      _reads -= 1;
      await _guard._update();
    }
  }

  void release() {
    if (_released) return;
    _released = true;
    _guard._holds.remove(this);
    _guard._update();
  }
}

/// vcmrtd's NFC provider, which tells [NfcTagGuard] when
/// `FlutterNfcKit.finish()` turned reader mode off. vcmrtd finishes at the end
/// of a read, and when a reader is cancelled or dropped. The NFC screen drops
/// its reader while it shows an error after the read or waits for the face
/// check, with the document possibly still on the phone.
class GuardedNfcProvider extends NfcProvider {
  GuardedNfcProvider([NfcTagGuard? guard])
    : _guard = guard ?? NfcTagGuard.instance;

  final NfcTagGuard _guard;

  @override
  Future<void> disconnect({
    String? iosAlertMessage,
    String? iosErrorMessage,
  }) async {
    // Without a tag, vcmrtd does not finish.
    final finishes = isConnected();
    try {
      await super.disconnect(
        iosAlertMessage: iosAlertMessage,
        iosErrorMessage: iosErrorMessage,
      );
    } finally {
      if (finishes) _guard.readerModeTurnedOff();
    }
  }

  @override
  Future<void> forceCleanup() async {
    await super.forceCleanup();
    _guard.readerModeTurnedOff();
  }
}

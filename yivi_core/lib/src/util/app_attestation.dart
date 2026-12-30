import "package:flutter/foundation.dart";
import "package:flutter/services.dart";

abstract class AppAttester {
  /// Has the device attest that this app, on a real device, vouches for [data].
  ///
  /// Returns the proof as the fields a backend expects (`android_cert_chain` or
  /// `ios_attestation`), or null when the device cannot attest.
  Future<Map<String, Object?>?> attest(String data);
}

class RealAppAttester implements AppAttester {
  static const _channel = MethodChannel("yivi.app/app_attestation");

  @override
  Future<Map<String, Object?>?> attest(String data) async {
    try {
      return await _channel.invokeMapMethod<String, Object?>("attest", data);
    } on PlatformException catch (e) {
      // No hardware attestation, an emulator, or Apple's service is unreachable.
      if (kDebugMode) debugPrint("app attestation failed: $e");
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

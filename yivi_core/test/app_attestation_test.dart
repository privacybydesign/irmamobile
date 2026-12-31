import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/util/app_attestation.dart";

const _channel = MethodChannel("yivi.app/app_attestation");

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  test("passes the data to the platform and returns its proof", () async {
    Object? attested;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          attested = call.arguments;
          return {
            "android_cert_chain": ["bGVhZg==", "cm9vdA=="],
          };
        });

    final proof = await RealAppAttester().attest("challenge+31612345678");

    expect(attested, "challenge+31612345678");
    expect(proof, {
      "android_cert_chain": ["bGVhZg==", "cm9vdA=="],
    });
  });

  test("a device that cannot attest gives no proof", () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          throw PlatformException(code: "attestation_failed");
        });

    expect(await RealAppAttester().attest("data"), isNull);
  });

  test("a platform without the plugin gives no proof", () async {
    expect(await RealAppAttester().attest("data"), isNull);
  });
}

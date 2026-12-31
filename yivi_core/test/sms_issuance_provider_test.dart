import "dart:async";
import "dart:convert";

import "package:altcha_lib/altcha_lib.dart";
import "package:flutter_test/flutter_test.dart";
import "package:http/http.dart" as http;
import "package:http/testing.dart";
import "package:yivi_core/src/providers/sms_issuance_provider.dart";
import "package:yivi_core/src/util/app_attestation.dart";

const _host = "https://issuer.example";
const _secret = "test-hmac-secret";

Future<Challenge> _issueChallenge() {
  return createChallenge(
    algorithm: "PBKDF2/SHA-256",
    cost: 200,
    counter: 21,
    deriveKey: deriveKey,
    hmacSignatureSecret: _secret,
    expiresAt: DateTime.now().add(const Duration(minutes: 10)),
  );
}

class _FakeAttester implements AppAttester {
  _FakeAttester(this.proof);

  final Map<String, Object?>? proof;
  final attested = <String>[];

  @override
  Future<Map<String, Object?>?> attest(String data) async {
    attested.add(data);
    return proof;
  }
}

class _HangingAttester implements AppAttester {
  @override
  Future<Map<String, Object?>?> attest(String data) =>
      Completer<Map<String, Object?>?>().future;
}

/// Sends an SMS request to an issuer that answers the attestation challenge
/// with [challengeResponse], and returns the body of that request.
Future<Map<String, dynamic>> _sendWithAttestation(
  http.Response challengeResponse,
  AppAttester attester,
) async {
  String? sentBody;
  final client = MockClient((request) async {
    switch (request.url.path) {
      case "/api/embedded/attestation-challenge":
        return challengeResponse;
      case "/api/embedded/send":
        sentBody = request.body;
        return http.Response("", 200);
      default:
        return http.Response("not found", 404);
    }
  });

  final api = DefaultSmsIssuerApi(
    host: _host,
    client: client,
    attester: attester,
  );
  await api.sendSms(phoneNumber: "+31612345678", language: "en");
  return jsonDecode(sentBody!) as Map<String, dynamic>;
}

void main() {
  group("DefaultSmsIssuerApi.sendSms app attestation", () {
    test("attests to the challenge and the phone number", () async {
      final attester = _FakeAttester({
        "android_cert_chain": ["bGVhZg==", "cm9vdA=="],
      });

      final body = await _sendWithAttestation(
        http.Response(jsonEncode({"challenge": "one-time"}), 200),
        attester,
      );

      expect(attester.attested, ["one-time+31612345678"]);
      expect(body["attestation"], {
        "challenge": "one-time",
        "android_cert_chain": ["bGVhZg==", "cm9vdA=="],
      });
    });

    test("sends without attestation when the device cannot attest", () async {
      final body = await _sendWithAttestation(
        http.Response(jsonEncode({"challenge": "one-time"}), 200),
        _FakeAttester(null),
      );

      expect(body["phone"], "+31612345678");
      expect(body.containsKey("attestation"), isFalse);
    });

    test("does not attest when the issuer hands out no challenge", () async {
      // An issuer without the endpoint answers 404, or 200 with its web page.
      for (final response in [
        http.Response("not found", 404),
        http.Response("<!doctype html>", 200),
      ]) {
        final attester = _FakeAttester({"ios_attestation": "b2JqZWN0"});

        final body = await _sendWithAttestation(response, attester);

        expect(attester.attested, isEmpty);
        expect(body.containsKey("attestation"), isFalse);
      }
    });

    // testWidgets for its fake clock.
    for (final (what, challengeHangs) in [
      ("the challenge", true),
      ("the device", false),
    ]) {
      testWidgets("sends without attestation when $what takes too long", (
        tester,
      ) async {
        String? sentBody;
        final client = MockClient((request) async {
          switch (request.url.path) {
            case "/api/embedded/attestation-challenge":
              if (challengeHangs) await Completer<void>().future;
              return http.Response(jsonEncode({"challenge": "one-time"}), 200);
            case "/api/embedded/send":
              sentBody = request.body;
              return http.Response("", 200);
            default:
              return http.Response("not found", 404);
          }
        });

        final sending = DefaultSmsIssuerApi(
          host: _host,
          client: client,
          attester: _HangingAttester(),
        ).sendSms(phoneNumber: "+31612345678", language: "en");
        await tester.pump(const Duration(seconds: 9));
        expect(sentBody, isNull);
        await tester.pump(const Duration(seconds: 1));
        await sending;

        expect(jsonDecode(sentBody!), {
          "phone": "+31612345678",
          "language": "en",
        });
      });
    }
  });

  group("DefaultSmsIssuerApi.sendSms", () {
    test(
      "fetches a challenge and attaches a verifiable altcha field",
      () async {
        final challenge = await _issueChallenge();
        String? sentBody;
        var challengeFetched = false;

        final client = MockClient((request) async {
          if (request.method == "GET" &&
              request.url.path == "/api/embedded/altcha-challenge") {
            challengeFetched = true;
            return http.Response(jsonEncode(challenge.toJson()), 200);
          }
          if (request.method == "POST" &&
              request.url.path == "/api/embedded/send") {
            sentBody = request.body;
            return http.Response("", 200);
          }
          return http.Response("unexpected ${request.url.path}", 500);
        });

        final api = DefaultSmsIssuerApi(host: _host, client: client);
        await api.sendSms(phoneNumber: "+31612345678", language: "en");

        expect(challengeFetched, isTrue);
        final body = jsonDecode(sentBody!) as Map<String, dynamic>;
        expect(body["phone"], "+31612345678");
        expect(body["altcha"], isA<String>());

        // The attached solution must verify against the original challenge.
        final submitted = Payload.fromJson(
          jsonDecode(utf8.decode(base64.decode(body["altcha"] as String)))
              as Map<String, dynamic>,
        );
        final result = await verifySolution(
          challenge: submitted.challenge,
          solution: submitted.solution,
          deriveKey: deriveKey,
          hmacSignatureSecret: _secret,
        );
        expect(result.verified, isTrue);
      },
    );

    test("sends without a solution when no challenge is handed out", () async {
      String? sentBody;
      final client = MockClient((request) async {
        if (request.url.path == "/api/embedded/altcha-challenge") {
          return http.Response("not found", 404);
        }
        if (request.url.path == "/api/embedded/send") {
          sentBody = request.body;
          return http.Response("", 200);
        }
        return http.Response("unexpected", 500);
      });

      final api = DefaultSmsIssuerApi(host: _host, client: client);
      await api.sendSms(phoneNumber: "+31612345678", language: "en");

      final body = jsonDecode(sentBody!) as Map<String, dynamic>;
      expect(body.containsKey("altcha"), isFalse);
    });

    test("maps error:destination-not-allowed to a typed error", () async {
      final client = MockClient((request) async {
        if (request.url.path == "/api/embedded/altcha-challenge") {
          return http.Response("not found", 404);
        }
        return http.Response("error:destination-not-allowed", 400);
      });

      final api = DefaultSmsIssuerApi(host: _host, client: client);
      expect(
        () => api.sendSms(phoneNumber: "+99912345678", language: "en"),
        throwsA(isA<SmsIssuanceDestinationNotAllowedError>()),
      );
    });

    test("maps error:invalid-captcha to a captcha error", () async {
      final client = MockClient((request) async {
        if (request.url.path == "/api/embedded/altcha-challenge") {
          return http.Response("not found", 404);
        }
        return http.Response("error:invalid-captcha", 400);
      });

      final api = DefaultSmsIssuerApi(host: _host, client: client);
      expect(
        () => api.sendSms(phoneNumber: "+31612345678", language: "en"),
        throwsA(isA<SmsIssuanceCaptchaError>()),
      );
    });
  });
}

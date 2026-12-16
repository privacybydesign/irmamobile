import "dart:typed_data";

import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/log_entry.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/logo_pictogram.dart";

import "package:yivi_core/src/widgets/surfaces/base64_image.dart";

import "helpers/credential_factory.dart";
import "support/pump_translated.dart";
import "support/test_app.dart";

/// A logo of [width] × [height] pixels, each coloured by [pixel] (ARGB).
Uint8List _logo(int width, int height, int Function(int x, int y) pixel) {
  final rgba = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final argb = pixel(x, y), i = (y * width + x) * 4;
      rgba[i] = argb >> 16 & 255;
      rgba[i + 1] = argb >> 8 & 255;
      rgba[i + 2] = argb & 255;
      rgba[i + 3] = argb >> 24 & 255;
    }
  }
  return rgba;
}

/// A 1 × 1 PNG.
const _png =
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==";

const _clear = 0x00000000;
const _white = 0xFFFFFFFF;
const _black = 0xFF000000;
const _red = 0xFFCC2030;

bool _in(int v, int from, int to) => v >= from && v < to;

void main() {
  group("analyseLogo", () {
    test("a see-through logo keeps its shape as solid ink", () {
      // A thick ring on nothing.
      int ring(int x, int y) {
        final d = (x - 32) * (x - 32) + (y - 32) * (y - 32);
        return d < 28 * 28 && d > 16 * 16 ? _red : _clear;
      }

      final a = analyseLogo(_logo(64, 64, ring), 64, 64);
      expect(a.ground, isNull);
      expect(a.tooSmallToRead, isFalse);
      expect(a.mask![(a.maskHeight ~/ 2) * a.maskWidth + a.maskWidth ~/ 2], 0);
      expect(a.mask![(a.maskHeight ~/ 2) * a.maskWidth + 3], 255);
    });

    test("a full block is no figure", () {
      final a = analyseLogo(
        _logo(
          64,
          64,
          (x, y) => _in(x, 16, 48) && _in(y, 8, 56) ? _red : _clear,
        ),
        64,
        64,
      );
      // It is its own ground, with nothing on it.
      expect(a.ground, isNotNull);
      expect(a.mask, isNull);
      expect(a.tooSmallToRead, isTrue);
    });

    test("a simple mark on its own background reads in the tile", () {
      // A thick ring on white.
      int ring(int x, int y) {
        final d = (x - 32) * (x - 32) + (y - 32) * (y - 32);
        return d < 28 * 28 && d > 16 * 16 ? _red : _white;
      }

      final a = analyseLogo(_logo(64, 64, ring), 64, 64);
      expect(a.ground, const Color(0xFFFFFFFF));
      expect(a.mask, isNotNull);
      expect(a.tooSmallToRead, isFalse);
      // The ground carries no ink, the ring is solid.
      expect(a.mask![(a.maskHeight ~/ 2) * a.maskWidth + a.maskWidth ~/ 2], 0);
      expect(a.mask![(a.maskHeight ~/ 2) * a.maskWidth + 3], 255);
    });

    test("a second tone gets less ink than the one that stands out", () {
      // On white: a black frame around a light grey field.
      int mark(int x, int y) {
        if (!_in(x, 8, 56) || !_in(y, 8, 56)) return _white;
        return _in(x, 20, 44) && _in(y, 20, 44) ? 0xFFB0B0B0 : _black;
      }

      final a = analyseLogo(_logo(64, 64, mark), 64, 64);
      final frame = a.mask![2 * a.maskWidth + 2];
      final field =
          a.mask![(a.maskHeight ~/ 2) * a.maskWidth + a.maskWidth ~/ 2];
      expect(frame, 255);
      expect(field, inExclusiveRange(60, 200));
    });

    test("a see-through logo that is one filled panel has a ground", () {
      // A white panel with a margin of nothing around it, a black bar on it.
      int panel(int x, int y) {
        if (!_in(x, 6, 58) || !_in(y, 6, 58)) return _clear;
        return _in(x, 16, 48) && _in(y, 26, 38) ? _black : _white;
      }

      final a = analyseLogo(_logo(64, 64, panel), 64, 64);
      expect(a.ground, isNotNull);
      expect(a.ground!.computeLuminance(), greaterThan(0.9));
      expect((a.maskWidth, a.maskHeight), (32, 12));
    });

    test("a wide wordmark is too small to read", () {
      final a = analyseLogo(
        _logo(
          120,
          40,
          (x, y) =>
              _in(x, 4, 116) && _in(y, 8, 32) && x % 24 < 16 ? _black : _white,
        ),
        120,
        40,
      );
      expect(a.mask, isNotNull);
      expect(a.tooSmallToRead, isTrue);
    });

    test("fine line work is too small to read", () {
      final a = analyseLogo(
        _logo(
          128,
          128,
          (x, y) => _in(x, 8, 120) && _in(y, 8, 120) && (x + y) % 5 == 0
              ? _black
              : _white,
        ),
        128,
        128,
      );
      expect(a.tooSmallToRead, isTrue);
    });

    test("nothing to see gives no pictogram", () {
      final a = analyseLogo(_logo(32, 32, (_, _) => _clear), 32, 32);
      expect(a.mask, isNull);
      expect(a.tooSmallToRead, isTrue);
      expect(analyseLogo(Uint8List(0), 0, 0).mask, isNull);
    });
  });

  group("the Yivi card", () {
    Future<void> pump(
      WidgetTester tester,
      Credential credential, {
      String? hint,
    }) => pumpTranslated(
      tester,
      testApp(
        Scaffold(
          body: CredentialCardArt(
            credential: credential,
            width: 358,
            hintText: hint,
          ),
        ),
      ),
    );

    Text text(WidgetTester tester, String value) =>
        tester.widget(find.text(value));

    testWidgets("shows the name, the value and who issued it", (tester) async {
      await pump(
        tester,
        testCredential(
          type: "other.issuer.card",
          hash: "h",
          name: "Library card",
          issuerName: "Meerdam Library",
        ),
        hint: "2 0044 8817",
      );
      expect(find.text("Library card"), findsOneWidget);
      expect(find.text("2 0044 8817"), findsOneWidget);
      expect(find.text("Issued by"), findsOneWidget);
      expect(find.text("Meerdam Library"), findsOneWidget);
      // No logo: the issuer's initial in the header tile and on the stage.
      expect(find.text("M"), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets("uses the credential's logo, the issuer's only without one", (
      tester,
    ) async {
      Credential card({LogoImage? own, LogoImage? issuers}) => Credential(
        credentialId: "other.issuer.card",
        hash: "h",
        name: "Library card",
        image: own,
        issuer: TrustedParty(
          id: "issuer",
          name: "Meerdam Library",
          url: null,
          parent: null,
          verified: true,
          image: issuers,
        ),
        credentialInstanceIds: const {CredentialFormat.idemix: "h"},
        batchInstanceCountsRemaining: const {},
        attributes: const [],
        revoked: false,
        revocationSupported: false,
        issueUrl: null,
      );
      String shown() =>
          tester.widget<Base64Image>(find.byType(Base64Image)).base64;
      final own = LogoImage(base64: _png, mimeType: "image/png");
      final issuers = LogoImage(base64: " $_png", mimeType: "image/png");

      await pump(tester, card(own: own, issuers: issuers));
      expect(shown(), own.base64);
      await pump(tester, card(issuers: issuers));
      expect(shown(), issuers.base64);
      await pump(tester, card());
      expect(find.byType(Base64Image), findsNothing);
    });

    testWidgets("draws every text in the issuer's text colour", (tester) async {
      await pump(
        tester,
        testCredential(
          type: "other.issuer.card",
          hash: "h",
          name: "Health card",
          issuerName: "Lindehof",
          display: CredentialDisplay(
            backgroundColor: "#F3F0E6",
            textColor: "#1F2A1C",
          ),
        ),
        hint: "4471 2290 18",
      );
      const ink = Color(0xFF1F2A1C);
      expect(text(tester, "4471 2290 18").style!.color, ink);
      expect(text(tester, "Lindehof").style!.color, ink);
      expect(
        text(tester, "Health card").style!.color,
        ink.withValues(alpha: 0.74),
      );
      for (final letter in tester.widgetList<Text>(find.text("L"))) {
        expect(letter.style!.color, ink);
      }
    });

    testWidgets("a long value and a long issuer stay inside the card", (
      tester,
    ) async {
      await pump(
        tester,
        testCredential(
          type: "other.issuer.card",
          hash: "h",
          name: "Proof of membership and professional registration",
          issuerName:
              "Royal Association of Hydraulic Engineers of the Low Countries",
        ),
        hint: "Hydraulic engineer, main register, with a very long addition",
      );
      expect(tester.takeException(), isNull);
      final card = tester.getRect(find.byType(CredentialCardArt));
      final issuer = tester.getRect(find.textContaining("Royal Association"));
      expect(issuer.bottom, lessThanOrEqualTo(card.bottom));
      expect(issuer.right, lessThan(card.left + 211));
    });
  });
}

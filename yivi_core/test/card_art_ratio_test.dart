import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/card_art_support.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";

import "helpers/credential_factory.dart";
import "support/test_app.dart";

String _svg(num width, num height) =>
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $width $height">'
    '<rect width="$width" height="$height" fill="#0F5C5C"/></svg>';

Credential _card(String? svg) => testCredential(
  type: "issuer.card",
  hash: "h",
  display: svg == null
      ? null
      : CredentialDisplay(svgTemplates: [SvgCardTemplate(svg: svg)]),
);

void main() {
  group("svgAspectRatio", () {
    test("reads the viewBox, with spaces or commas", () {
      expect(svgAspectRatio(_svg(300, 150)), 2);
      expect(svgAspectRatio('<svg viewBox="0,0,226,452">'), 0.5);
    });
    test("falls back on width and height", () {
      expect(svgAspectRatio('<svg width="320px" height="240">'), 320 / 240);
      expect(svgAspectRatio('<svg width="100%" height="100%">'), isNull);
      expect(svgAspectRatio("<svg>"), isNull);
      expect(svgAspectRatio("not a picture"), isNull);
    });
  });

  group("svgCardRatio", () {
    test("about a bank card, or unknown: a bank card", () {
      expect(svgCardRatio(_svg(358, 226)), bankCardRatio);
      expect(svgCardRatio(_svg(328, 192)), bankCardRatio);
      expect(svgCardRatio("<svg>"), bankCardRatio);
    });
    test("its own shape, within limits", () {
      expect(svgCardRatio(_svg(300, 300)), 1);
      expect(svgCardRatio(_svg(320, 240)), closeTo(4 / 3, 1e-9));
      expect(svgCardRatio(_svg(360, 120)), 3);
      expect(svgCardRatio(_svg(600, 100)), 3);
      expect(svgCardRatio(_svg(100, 400)), closeTo(226 / 358, 1e-9));
    });
  });

  testWidgets("a card is as tall as its template only when shown whole; a "
      "less tall one always is", (tester) async {
    Future<Size> sizeOf(String? svg, TallCard tall) async {
      await tester.pumpWidget(
        testApp(
          Center(
            child: CredentialCardArt(
              key: const Key("art"),
              credential: _card(svg),
              width: 200,
              tall: tall,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return tester.getSize(find.byKey(const Key("art")));
    }

    const bank = Size(200, 200 * 226 / 358);
    Matcher close(Size size) => within<Size>(
      distance: 0.01,
      from: size,
      distanceFunction: (a, b) =>
          (a.width - b.width).abs() + (a.height - b.height).abs(),
    );
    for (final tall in TallCard.values) {
      expect(await sizeOf(null, tall), close(bank));
      expect(await sizeOf(_svg(358, 226), tall), close(bank));
      expect(await sizeOf(_svg(328, 192), tall), close(bank));
      // A banner: whole everywhere.
      expect(
        await sizeOf(_svg(360, 120), tall),
        close(const Size(200, 200 / 3)),
      );
    }
    expect(await sizeOf(_svg(300, 300), TallCard.top), close(bank));
    expect(await sizeOf(_svg(300, 300), TallCard.fade), close(bank));
    expect(
      await sizeOf(_svg(300, 300), TallCard.whole),
      close(const Size(200, 200)),
    );
    expect(
      await sizeOf(_svg(226, 358), TallCard.whole),
      close(const Size(200, 200 * 358 / 226)),
    );
    // Only a taller card in a fixed place fades into the page.
    await sizeOf(_svg(226, 358), TallCard.fade);
    expect(find.byType(ShaderMask), findsOneWidget);
    await sizeOf(_svg(226, 358), TallCard.top);
    expect(find.byType(ShaderMask), findsNothing);
    await sizeOf(_svg(360, 120), TallCard.fade);
    expect(find.byType(ShaderMask), findsNothing);
  });

  testWidgets("in a place made for a bank card, a card of another shape is "
      "not stretched", (tester) async {
    await tester.pumpWidget(
      testApp(
        Center(
          child: SizedBox(
            width: 92,
            height: 58,
            child: CredentialCardArt(
              credential: _card(_svg(360, 120)),
              width: 92,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final clip = tester.getSize(find.byType(ClipPath));
    expect(clip.width, closeTo(92, 0.01));
    expect(clip.height, closeTo(92 / 3, 0.01));
  });

  testWidgets("a card alone is whole, but never taller than wide", (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      testApp(
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    Size fit(String svg) => CredentialCardArt.wholeSizeIn(
      context,
      _card(svg),
      const Size.square(152),
    );
    expect(fit(_svg(358, 226)).width, 152);
    expect(fit(_svg(360, 120)).width, 152);
    expect(fit(_svg(300, 300)), const Size(152, 152));
    expect(fit(_svg(226, 358)).height, closeTo(152, 0.01));
    expect(fit(_svg(226, 358)).width, closeTo(152 * 226 / 358, 0.01));
  });
}

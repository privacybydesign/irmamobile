import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/widgets/surfaces/base64_image.dart";
import "package:yivi_core/src/widgets/surfaces/party_avatar.dart";

import "support/test_app.dart";

/// A square PNG and a wide one (4 × 1), as a word mark is.
const _square =
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ"
    "/pLvAAAAAElFTkSuQmCC";
const _wide =
    "iVBORw0KGgoAAAANSUhEUgAAAAQAAAABCAIAAAB2XpiaAAAADUlEQVR4nGP4z8AARwAd7wP9"
    "5hFmHQAAAABJRU5ErkJggg==";

/// A party's logo: an about square one covers its whole circle, edge to
/// edge; a word mark is drawn whole inside it, not cut off at its ends.
void main() {
  Future<Finder> pump(WidgetTester tester, String base64) async {
    await tester.pumpWidget(
      testApp(
        Center(
          child: PartyAvatar(
            key: const Key("avatar"),
            name: "Demo Ivido",
            size: 52,
            image: LogoImage(base64: base64, mimeType: "image/png"),
          ),
        ),
      ),
    );
    // The logo's shape is read from the image once it is decoded.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    return find.byType(Base64Image);
  }

  testWidgets("a square logo fills the circle", (tester) async {
    final logo = await pump(tester, _square);
    expect(tester.widget<Base64Image>(logo).fit, BoxFit.cover);
    expect(
      tester.getRect(logo),
      tester.getRect(find.byKey(const Key("avatar"))),
    );
  });

  testWidgets("a word mark stays whole inside the circle", (tester) async {
    final logo = await pump(tester, _wide);
    expect(tester.widget<Base64Image>(logo).fit, BoxFit.contain);
    expect(
      tester.getRect(logo).width,
      lessThan(tester.getRect(find.byKey(const Key("avatar"))).width),
    );
  });
}

import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/credential_store.dart";
import "package:yivi_core/src/screens/add_data/add_data_details_content.dart";
import "package:yivi_core/src/screens/add_data/details_info.dart";
import "package:yivi_core/src/widgets/credential_card/credential_type_thumbnail.dart";

import "helpers/credential_factory.dart";
import "support/pump_translated.dart";
import "support/test_app.dart";

TrustedParty _party(String name) =>
    TrustedParty(id: name, name: name, url: null, parent: null, verified: true);

CredentialDescriptor _type(String id, String name, List<String> attributes) =>
    CredentialDescriptor(
      credentialId: id,
      name: name,
      issuer: _party("Yivi"),
      category: "Personal",
      attributes: [for (final a in attributes) stringAttr(a, null)],
      issueURL: null,
    );

/// The FAQ of the e-mail address in the scheme, with its escaped breaks.
final _emailFaq = Faq(
  intro: "Add your email address to your Yivi app.",
  purpose:
      "With your email address in your Yivi app, you can show that "
      "this address is really yours.",
  content:
      r"You will add the following data:\n• email address\n• email "
      "domain name.",
  howTo:
      r"Complete the following steps.\n1. Enter your e-mail address.\n"
      r"2. Open your email application.\n3. Click the link.\n\nYou now "
      "receive a card.",
);

void main() {
  final opened = <DetailsInfoKind>[];

  Future<void> pump(
    WidgetTester tester,
    CredentialDescriptor credential, {
    Faq? faq,
    String? howIntro,
    bool securesApp = false,
  }) async {
    opened.clear();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1600);
    addTearDown(tester.view.reset);
    await pumpTranslated(
      tester,
      testApp(
        Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: AddDataDetailsContent(
              credential: credential,
              faq: faq,
              howIntro: howIntro,
              securesApp: securesApp,
              onIssuer: () {},
              onInfo: opened.add,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final email = _type("pbdf.sidn-pbdf.email", "Email address", [
    "Email address",
    "Email domain name",
  ]);
  final personal = _type("irma-demo.gemeente.personalData", "Personal data", [
    "Full name",
    "Initials",
    "First names",
    "Prefix",
    "Surname",
    "Gender",
    "Date of birth",
  ]);

  testWidgets("the card large at the top, the title under it, the field "
      "names, then the issuer under Issuer; no intro", (tester) async {
    await pump(tester, email, faq: _emailFaq);
    // The card as it will be in the app, centred, at most 312 wide.
    final hero = tester.getRect(find.byKey(const Key("add_data_details_hero")));
    expect(hero.width, 312);
    expect(hero.center.dx, closeTo(195, 1));
    expect(
      find.descendant(
        of: find.byKey(const Key("add_data_details_hero")),
        matching: find.byType(CredentialTypeCard),
      ),
      findsNothing,
      reason: "the key is on the card itself",
    );
    expect(find.byType(CredentialTypeCard), findsOneWidget);
    // No small picture any more.
    expect(find.byType(CredentialTypeThumbnail), findsNothing);
    final title = tester.getRect(
      find.byKey(const Key("add_data_details_name")),
    );
    expect(find.text("Add Email address"), findsOneWidget);
    expect(title.top, greaterThan(hero.bottom));
    expect(
      tester
          .widget<Text>(find.byKey(const Key("add_data_details_name")))
          .textAlign,
      TextAlign.center,
    );
    expect(find.text("This goes in your app"), findsOneWidget);
    final block = find.byKey(const Key("add_data_you_get"));
    expect(tester.getRect(block).top, greaterThan(title.bottom));
    // Only the names: no name row, no bars.
    expect(
      find.descendant(of: block, matching: find.text("Email address")),
      findsOneWidget,
    );
    expect(
      find.descendant(of: block, matching: find.text("Email domain name")),
      findsOneWidget,
    );
    expect(find.byKey(const Key("add_data_field_name")), findsNWidgets(2));
    expect(find.byKey(const Key("add_data_field_bar")), findsNothing);
    // Five or fewer: all of them, no row to open more.
    expect(find.byKey(const Key("add_data_more_fields")), findsNothing);
    // The issuer after the names.
    expect(find.text("Issuer"), findsOneWidget);
    final issuer = find.byKey(const Key("add_data_details_issuer"));
    expect(
      find.descendant(of: issuer, matching: find.text("Yivi")),
      findsOneWidget,
    );
    expect(
      tester.getRect(issuer).top,
      greaterThan(tester.getRect(block).bottom),
    );
    // What is gone from step 1.
    expect(find.textContaining("Add your email address"), findsNothing);
    expect(find.text("Good to know"), findsNothing);
    expect(find.text("You get this from"), findsNothing);
    expect(
      find.textContaining("You will add the following data"),
      findsNothing,
    );
  });

  testWidgets("more than five fields: four, and a row that opens the rest", (
    tester,
  ) async {
    await pump(tester, personal);
    expect(find.text("Full name"), findsOneWidget);
    expect(find.text("Surname"), findsNothing);
    final more = find.byKey(const Key("add_data_more_fields"));
    expect(
      find.descendant(of: more, matching: find.text("and three other details")),
      findsOneWidget,
    );
    await tester.tap(more);
    await tester.pumpAndSettle();
    for (final f in ["Surname", "Gender", "Date of birth"]) {
      expect(find.text(f), findsOneWidget);
    }
    expect(
      find.descendant(of: more, matching: find.text("Show less")),
      findsOneWidget,
    );
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text("Surname"), findsNothing);
  });

  testWidgets("a type that names no fields: the store's words in the block", (
    tester,
  ) async {
    await pump(
      tester,
      _type("pbdf.sidn-pbdf.email", "Email address", const []),
      faq: _emailFaq,
    );
    final block = find.byKey(const Key("add_data_you_get"));
    expect(
      find.descendant(
        of: block,
        matching: find.textContaining("You will add the following data"),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key("add_data_field_bar")), findsNothing);
  });

  testWidgets("two rows to the pages behind it, after the issuer; each "
      "opens its own", (tester) async {
    await pump(tester, email, faq: _emailFaq);
    final whatFor = find.byKey(const Key("add_data_details_whatFor"));
    final how = find.byKey(const Key("add_data_details_how"));
    expect(
      find.descendant(
        of: whatFor,
        matching: find.text("What can I do with it?"),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: how, matching: find.text("How does it work?")),
      findsOneWidget,
    );
    expect(
      tester.getRect(whatFor).top,
      greaterThan(
        tester.getRect(find.byKey(const Key("add_data_details_issuer"))).bottom,
      ),
    );
    await tester.tap(whatFor);
    await tester.tap(how);
    expect(opened, [DetailsInfoKind.whatFor, DetailsInfoKind.how]);
  });

  testWidgets("no FAQ: no rows, no block of them", (tester) async {
    await pump(
      tester,
      _type("irma-demo.gemeente.personalData", "Personal data", ["BSN"]),
    );
    expect(find.text("BSN"), findsOneWidget);
    expect(find.byKey(const Key("add_data_details_rows")), findsNothing);
    expect(find.text("This card goes into your Yivi app."), findsNothing);
  });

  testWidgets("only a how-to: only its row", (tester) async {
    await pump(
      tester,
      email,
      faq: Faq(
        intro: null,
        purpose: null,
        content: null,
        howTo: "1. Enter your address.",
      ),
    );
    expect(find.byKey(const Key("add_data_details_how")), findsOneWidget);
    expect(find.byKey(const Key("add_data_details_whatFor")), findsNothing);
  });

  testWidgets("Yivi's own way: its intro makes How does it work", (
    tester,
  ) async {
    await pump(tester, email, howIntro: "You type your address.");
    expect(find.byKey(const Key("add_data_details_how")), findsOneWidget);
    expect(find.byKey(const Key("add_data_details_whatFor")), findsNothing);
  });

  testWidgets("a document: only its issuer under it, no word of NFC", (
    tester,
  ) async {
    await pump(tester, _type("pbdf.pbdf.passport", "Passport", ["Photo"]));
    expect(find.textContaining("NFC"), findsNothing);
  });

  group("the pages behind it", () {
    Future<void> pumpInfo(
      WidgetTester tester,
      DetailsInfo info,
      DetailsInfoKind kind,
    ) async {
      await pumpTranslated(
        tester,
        testApp(
          Scaffold(
            body: SingleChildScrollView(
              child: DetailsInfoContent(info: info, kind: kind),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets("What can I do with it: the intro, then the purpose", (
      tester,
    ) async {
      final info = DetailsInfo.of(_emailFaq);
      await pumpInfo(tester, info, DetailsInfoKind.whatFor);
      final intro = tester.getRect(
        find.textContaining("Add your email address"),
      );
      final purpose = tester.getRect(
        find.textContaining("you can show that this address"),
      );
      expect(purpose.top, greaterThan(intro.bottom));
    });

    testWidgets("How does it work: the text before, the numbered steps in a "
        "block of their own, the text after", (tester) async {
      final info = DetailsInfo.of(_emailFaq, howIntro: "Yivi sends a code.");
      expect(info.howBefore, [
        "Yivi sends a code.",
        "Complete the following steps.",
      ]);
      expect(info.howSteps.map((s) => s.$1), [1, 2, 3]);
      expect(info.howAfter, ["You now receive a card."]);
      // Yivi's own intro: the store's intro is not repeated as what it is for.
      expect(info.whatFor, hasLength(1));
      await pumpInfo(tester, info, DetailsInfoKind.how);
      final steps = find.byKey(const Key("details_info_steps"));
      expect(
        find.descendant(of: steps, matching: find.text("2")),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: steps,
          matching: find.textContaining("Click the link."),
        ),
        findsOneWidget,
      );
      expect(
        tester.getRect(find.textContaining("You now receive a card.")).top,
        greaterThan(tester.getRect(steps).bottom),
      );
    });
  });
}

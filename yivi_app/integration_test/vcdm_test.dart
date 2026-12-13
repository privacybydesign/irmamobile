// SD-JWT-secured W3C VCDM 2.0 credentials (format `vc+sd-jwt`): issued by the
// Veramo test-issuer on staging (credential config TestCredentialVcdm) and
// disclosed to the Veramo test-verifier (v1.6.6+, the first that verifies
// vc+sd-jwt presentations).
//
// Veramo issues every vc+sd-jwt claim in the clear and writes the holder's
// did:key into credentialSubject.id, so the card shows that id as a field and a
// disclosure always hands over the whole credentialSubject, whatever the
// verifier asks for.
//
// The Open Badges test issues an Open Badges 3.0 badge (TestOpenBadgeCredential)
// whose contents are preset in the offer, with the real 3.0.3 context. The
// wallet bundles that context, so it tells the badge by its Open Badges type
// without fetching anything; the badge's images do get downloaded.

import "dart:convert";
import "dart:io";

import "package:flutter_test/flutter_test.dart";
import "package:integration_test/integration_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/screens/activity/widgets/activity_card.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_flow.dart";
import "package:yivi_core/src/screens/session/issuance/issuance_permission.dart";
import "package:yivi_core/src/widgets/buttons/close_button.dart";
import "package:yivi_core/src/widgets/credential_card/attribute_photo.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";
import "package:yivi_core/src/widgets/credential_card/card_attribute_list.dart";
import "package:yivi_core/src/widgets/surfaces/base64_image.dart";

import "disclosure_session/disclosure_helpers.dart";
import "helpers/eudi_issuance_helpers.dart";
import "helpers/helpers.dart";
import "irma_binding.dart";
import "util.dart";

const _configId = "TestCredentialVcdm";
const _credentialName = "Test Credential (VCDM)";
const _issuerName = "Test Issuer";
const _credentialType = "TestVcdmCredential";

/// The `@context` + `type` identity the wallet stores the credential under.
const _credentialId =
    "https://www.w3.org/ns/credentials/v2 VerifiableCredential $_credentialType";

/// VerifiableCredential as the base context expands it, which is how a DCQL
/// `type_values` query names it (OpenID4VP Appendix B.1.1).
const _verifiableCredentialIri =
    "https://www.w3.org/2018/credentials#VerifiableCredential";

const _queryId = "vcdm";

const _claims = {
  "given_name": "Vera",
  "family_name": "Modell",
  "email": "vera@example.com",
};

/// Every field the card shows, in order. `credentialSubject.id` has no display
/// name in the issuer metadata, so its label is the key; its value is the
/// per-issuance holder did:key.
final List<AttrRow> _expectedAttributes = [
  ("Given Name", "Vera"),
  ("Family Name", "Modell"),
  ("Email", "vera@example.com"),
  ("Id", startsWith("did:key:")),
];

/// The credential's card as [verifyMostRecentActivityLog] checks it.
final _expectedCard = (
  credentialName: _credentialName,
  issuerName: _issuerName,
  attributes: _expectedAttributes,
);

const _badgeConfigId = "TestOpenBadgeCredential";
const _badgeName = "Test Badge";
const _openBadgesContext =
    "https://purl.imsglobal.org/spec/ob/v3p0/context-3.0.3.json";
const _openBadgeCredentialIri =
    "https://purl.imsglobal.org/spec/vc/ob/vocab.html#OpenBadgeCredential";
const _badgeCredentialId =
    "https://www.w3.org/ns/credentials/v2 $_openBadgesContext VerifiableCredential OpenBadgeCredential";
const _achievementName = "Schildertechnieken";

/// Four different PNGs staging already serves, one per place a badge can be
/// pictured, so the test can tell which one each card shows. The badge's
/// issuer image (whoever awarded it) pictures the issuer in the activity list;
/// the badge's own image pictures the credential; the test-issuer's metadata
/// logo (passport) shows on neither; the achievement image is a field.
const _logoBase = "https://schemes.yivi.app/pbdf/pbdf/Issues";
const _badgeImageUrl = "$_logoBase/idcard/logo.png";
const _badgeIssuerImageUrl = "$_logoBase/email/logo.png";
const _achievementImageUrl = "$_logoBase/mobilenumber/logo.png";
const _badgeImageUrls = {
  "issuer metadata logo": "$_logoBase/passport/logo.png",
  "badge image": _badgeImageUrl,
  "badge's issuer image": _badgeIssuerImageUrl,
  "achievement image": _achievementImageUrl,
};

const _badge = {
  "@context": ["https://www.w3.org/ns/credentials/v2", _openBadgesContext],
  "image": {"id": _badgeImageUrl, "type": "Image"},
  "issuer": {"image": _badgeIssuerImageUrl},
  "credentialSubject": {
    "type": ["AchievementSubject"],
    "achievement": {
      "id": "https://example.com/achievements/schildertechnieken",
      "type": ["Achievement"],
      "name": _achievementName,
      "description": "Kan een muur egaal schilderen.",
      "criteria": {"narrative": "Een muur geschilderd zonder strepen."},
      "image": {"id": _achievementImageUrl, "type": "Image"},
    },
  },
};

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.testTextInput.register();

  final irmaBinding = IntegrationTestIrmaBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;

  group("vcdm", () {
    setUp(() => irmaBinding.setUp());
    tearDown(() => irmaBinding.tearDown());

    testWidgets(
      "issue-vcdm-openid4vci",
      (tester) => testIssueVcdm(tester, irmaBinding),
    );
    testWidgets(
      "dismiss-vcdm-issuance-stores-nothing",
      (tester) => testDismissVcdmIssuance(tester, irmaBinding),
    );
    testWidgets(
      "disclose-vcdm-to-veramo-verifier",
      (tester) => testDiscloseVcdm(tester, irmaBinding),
    );
    testWidgets(
      "vcdm-not-offered-for-other-type",
      (tester) => testVcdmNotOfferedForOtherType(tester, irmaBinding),
    );
    testWidgets(
      "vcdm-not-offered-for-dc-sd-jwt-query",
      (tester) => testVcdmNotOfferedForDcSdJwtQuery(tester, irmaBinding),
    );
    testWidgets(
      "issue-and-disclose-open-badge",
      (tester) => testIssueAndDiscloseOpenBadge(tester, irmaBinding),
    );
  });
}

Future<void> testIssueVcdm(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  await pumpAndUnlockApp(tester, irmaBinding.repository);
  await _issueVcdm(tester, irmaBinding);

  // Stored under its type identity, and shown as issued.
  await tester.tapAndSettle(find.byKey(const Key("nav_button_data")));
  await navigateToCredentialDetailsPage(tester, _credentialId);
  await evaluateCredentialCard(
    tester,
    findCredentialDetail(),
    credentialName: _credentialName,
    issuerName: _issuerName,
    isExpired: false,
    attributes: _expectedAttributes,
  );
  await closeCredentialDetail(tester);

  await verifyMostRecentActivityLog(
    tester,
    expectedCredentials: [_expectedCard],
  );
}

Future<void> testDismissVcdmIssuance(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  await pumpAndUnlockApp(tester, irmaBinding.repository);

  final offer = await startOpenID4VCISession(
    credentialConfigId: _configId,
    credentialData: _claims,
  );
  irmaBinding.repository.startTestSessionFromUrl(offer.uri);

  await tester.waitFor(find.byType(IssuancePermission));
  // No Cancel: the close button declines.
  await tester.tap(find.byType(YiviCloseButton));
  await tester.pumpAndSettle();
  await confirmStopAddingIfAsked(tester);
  await tester.pumpUntilGone(find.byType(IssuancePermission));
  await tester.pumpAndSettle();

  await tester.tapAndSettle(find.byKey(const Key("nav_button_data")));
  expect(find.byKey(const Key("${_credentialId}_tile")), findsNothing);
}

Future<void> testDiscloseVcdm(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  await pumpAndUnlockApp(tester, irmaBinding.repository);
  await _issueVcdm(tester, irmaBinding);

  final session = await startVeramoVerifierSession(
    _query(
      type: _credentialType,
      claims: [
        ["credentialSubject", "given_name"],
        ["credentialSubject", "email"],
      ],
    ),
  );
  irmaBinding.repository.startTestSessionFromUrl(session.requestUri);
  await waitForRequest(tester);
  await tester.pumpAndSettle();

  // The verifier asks for two fields, but none is selectively disclosable, so
  // the card shows the whole credentialSubject: what the verifier will get.
  expect(find.byType(DisclosureFlow, skipOffstage: false), findsOneWidget);
  final cardFinder = findCredentialCards(skipOffstage: false);
  await openChangePage(tester);
  expect(cardFinder, findsOneWidget);
  await evaluateCredentialCard(
    tester,
    cardFinder,
    credentialName: _credentialName,
    issuerName: _issuerName,
    attributes: _expectedAttributes,
  );

  await shareAndFinishEudiDisclosure(tester);

  final received = await _awaitReceived(session.state);
  expect(received, {..._claims, "id": startsWith("did:key:")});

  await verifyMostRecentActivityLog(
    tester,
    expectedCredentials: [_expectedCard],
  );
}

/// `type_values` must be a superset match on the credential's `type`.
Future<void> testVcdmNotOfferedForOtherType(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  await pumpAndUnlockApp(tester, irmaBinding.repository);
  await _issueVcdm(tester, irmaBinding);

  final session = await startVeramoVerifierSession(
    _query(
      type: "SomeOtherCredential",
      claims: [
        ["credentialSubject", "given_name"],
      ],
    ),
  );
  irmaBinding.repository.startTestSessionFromUrl(session.requestUri);
  await waitForRequest(tester);
  await tester.pumpAndSettle();

  _expectVcdmNotOffered();
}

/// Format isolation: a stored VCDM credential is never offered for a
/// dc+sd-jwt query, even one naming its fields.
Future<void> testVcdmNotOfferedForDcSdJwtQuery(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  await pumpAndUnlockApp(tester, irmaBinding.repository);
  await _issueVcdm(tester, irmaBinding);

  final session = await startVeramoVerifierSession(
    _query(
      format: "dc+sd-jwt",
      claims: [
        ["credentialSubject", "given_name"],
      ],
    ),
  );
  irmaBinding.repository.startTestSessionFromUrl(session.requestUri);
  await waitForRequest(tester);
  await tester.pumpAndSettle();

  _expectVcdmNotOffered();
}

/// Issues the test VCDM credential through the app, checking its card on the
/// permission screen, and lands back on home.
Future<void> _issueVcdm(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) => issueOpenID4VCICredential(
  tester,
  irmaBinding,
  credentialConfigId: _configId,
  credentialData: _claims,
  onPermissionScreen: () => evaluateCredentialCard(
    tester,
    findIssuanceCards().first,
    credentialName: _credentialName,
    isExpired: false,
    attributes: _expectedAttributes,
  ),
);

/// A one-credential DCQL query for [claims]. With [type], it asks for a
/// credential whose `type` includes VerifiableCredential and [type].
Map<String, dynamic> _query({
  String format = "vc+sd-jwt",
  String? type,
  required List<List<String>> claims,
}) => {
  "credentials": [
    {
      "id": _queryId,
      "format": format,
      if (type != null)
        "meta": {
          "type_values": [
            [_verifiableCredentialIri, type],
          ],
        },
      "claims": [
        for (final path in claims) {"path": path},
      ],
    },
  ],
};

/// What the verifier received for the one credential it asked for, after
/// checking it accepted the presentation.
Future<Map<String, dynamic>> _awaitReceived(String state) async {
  final result = await awaitVeramoVerifierResult(state);
  expect(result.status, "RESPONSE_RECEIVED");
  expect(result.rejectionCodes, isEmpty);
  final received = result.credentials[_queryId];
  expect(received, hasLength(1));
  return received!.single;
}

/// The request still opens, as one choice the wallet can fill with nothing:
/// the VCDM credential is not offered, and nothing can be obtained for it.
void _expectVcdmNotOffered() {
  expect(find.byType(DisclosureFlow, skipOffstage: false), findsOneWidget);
  expect(findCredentialCards(skipOffstage: false), findsNothing);
}

/// An Open Badge goes the whole way: every card is pictured by the badge's own
/// image and shows the achievement image as a picture, the issuance in the
/// activity list is pictured by the issuer's own metadata logo, a query naming
/// the Open Badges type finds it, and the verifier gets the image URLs, not
/// pictures.
Future<void> testIssueAndDiscloseOpenBadge(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  final images = await _downloadBadgeImages();
  await pumpAndUnlockApp(tester, irmaBinding.repository);

  await issueOpenID4VCICredential(
    tester,
    irmaBinding,
    credentialConfigId: _badgeConfigId,
    credentialData: {},
    presetCredential: _badge,
    onPermissionScreen: () => _evaluateBadgeCard(
      tester,
      card: findIssuanceCards().first,
      attributesIn: find.byType(IssuancePermission),
      images,
    ),
  );

  // The issuance in the activity list is pictured by the card's issuer, as
  // the offer names it: for a badge, whoever awarded it, with the badge's
  // issuer image; not the logo of the server that ran the session.
  await tester.tap(
    find.byKey(const Key("nav_button_activity"), skipOffstage: false),
  );
  await tester.pump(const Duration(seconds: 1));
  _expectPictured(
    find.byType(ActivityCard, skipOffstage: false).first,
    images,
    "badge's issuer image",
    reason: "the issuance's activity card shows the card's issuer",
    notOneOf: ["issuer metadata logo"],
  );

  await tester.tapAndSettle(find.byKey(const Key("nav_button_data")));
  await navigateToCredentialDetailsPage(tester, _badgeCredentialId);
  await _evaluateBadgeCard(tester, card: findCredentialDetail(), images);
  await closeCredentialDetail(tester);

  final session = await startVeramoVerifierSession(
    _query(
      type: _openBadgeCredentialIri,
      claims: [
        ["credentialSubject", "achievement", "name"],
      ],
    ),
  );
  irmaBinding.repository.startTestSessionFromUrl(session.requestUri);
  await waitForRequest(tester);
  await tester.pumpAndSettle();

  expect(find.byType(DisclosureFlow, skipOffstage: false), findsOneWidget);
  final cardFinder = findCredentialCards(skipOffstage: false);
  await openChangePage(tester);
  expect(cardFinder, findsOneWidget);
  await _evaluateBadgeCard(tester, card: cardFinder, images);

  await shareAndFinishEudiDisclosure(tester);

  final received = await _awaitReceived(session.state);
  final achievement = received["achievement"] as Map<String, dynamic>;
  expect(achievement["name"], _achievementName);
  expect(achievement["image"], {"id": _achievementImageUrl, "type": "Image"});

  await verifyMostRecentActivityLog(tester, expectedCredentials: []);
  await openActivityCards(tester);
  await _evaluateBadgeCard(
    tester,
    card: findCredentialCards(skipOffstage: false).first,
    images,
  );
}

/// The badge's card: its name and issuer, pictured by the badge's own image,
/// and the achievement's name and image, the image drawn as a picture rather
/// than shown as a URL. The fields are looked for in [attributesIn] when they
/// are not inside [card] (the issuance permission draws the card picture
/// apart from its fields).
Future<void> _evaluateBadgeCard(
  WidgetTester tester,
  Map<String, String> images, {
  required Finder card,
  Finder? attributesIn,
}) async {
  await evaluateCredentialCard(
    tester,
    card,
    credentialName: _badgeName,
    issuerName: _issuerName,
  );
  final art = find.descendant(
    of: card,
    matching: find.byType(CredentialCardArt, skipOffstage: false),
    matchRoot: true,
    skipOffstage: false,
  );
  expect(art, findsWidgets);
  _expectPictured(
    art.first,
    images,
    "badge image",
    reason: "the card picture shows the badge's own image",
    notOneOf: [
      "issuer metadata logo",
      "badge's issuer image",
      "achievement image",
    ],
  );

  final attributes = find.descendant(
    of: attributesIn ?? card,
    matching: find.byType(CardAttributeList, skipOffstage: false),
    skipOffstage: false,
  );
  expect(
    find.descendant(
      of: attributes,
      matching: find.text(_achievementName, skipOffstage: false),
      skipOffstage: false,
    ),
    findsOneWidget,
  );
  _expectPictured(
    attributes,
    images,
    "achievement image",
    reason: "the achievement image is drawn among the fields",
  );
  expect(
    find.descendant(
      of: attributes,
      matching: find.text(_achievementImageUrl, skipOffstage: false),
      skipOffstage: false,
    ),
    findsNothing,
  );
}

/// Expects [within] to draw the image named [expected] (see [_badgeImageUrls]),
/// and none of [notOneOf]. Compares by name so a failure reads as names, not
/// as kilobytes of base64.
void _expectPictured(
  Finder within,
  Map<String, String> images,
  String expected, {
  required String reason,
  List<String> notOneOf = const [],
}) {
  // A logo or card picture is a Base64Image, a picture among the fields an
  // AttributePhoto.
  final drawn = find
      .descendant(
        of: within,
        matching: find.byWidgetPredicate(
          (w) => w is Base64Image || w is AttributePhoto,
          skipOffstage: false,
        ),
        skipOffstage: false,
      )
      .evaluate()
      .map(
        (e) => switch (e.widget) {
          Base64Image(:final base64) => base64,
          AttributePhoto(:final bytes) => base64Encode(bytes),
          _ => "",
        },
      )
      .map((b) => images[b] ?? "other image (${b.length} base64 chars)")
      .toList();
  expect(drawn, contains(expected), reason: reason);
  for (final other in notOneOf) {
    expect(drawn, isNot(contains(other)), reason: "$reason, not the $other");
  }
}

/// The badge's test images as the wallet stores them, downloaded and
/// base64-encoded: base64 → name (a key of [_badgeImageUrls]).
Future<Map<String, String>> _downloadBadgeImages() async {
  final client = HttpClient();
  try {
    final entries = await Future.wait(
      _badgeImageUrls.entries.map((e) async {
        final response = await (await client.getUrl(
          Uri.parse(e.value),
        )).close();
        final bytes = await response.fold<List<int>>(
          [],
          (a, b) => a..addAll(b),
        );
        if (response.statusCode != 200) {
          throw Exception("GET ${e.value}: status ${response.statusCode}");
        }
        return MapEntry(base64Encode(bytes), e.key);
      }),
    );
    final names = Map.fromEntries(entries);
    if (names.length != _badgeImageUrls.length) {
      throw StateError("the badge's test images must all differ");
    }
    return names;
  } finally {
    client.close();
  }
}

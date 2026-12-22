import "dart:convert";
import "dart:io";
import "dart:math";

import "package:collection/collection.dart";
import "package:cupertino_ui/cupertino_ui.dart";
// ignore: depend_on_referenced_packages
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_riverpod/misc.dart";
import "package:flutter_test/flutter_test.dart";
import "package:local_auth/local_auth.dart";
import "package:material_ui/material_ui.dart" show Icons;
import "package:yivi/ocr_processor.dart";
import "package:yivi_core/app.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/debug_schemes.dart";
import "package:yivi_core/src/models/session.dart";
import "package:yivi_core/src/providers/app_effects.dart";
import "package:yivi_core/src/providers/app_integrity_provider.dart";
import "package:yivi_core/src/providers/device_security_provider.dart";
import "package:yivi_core/src/providers/irma_repository_provider.dart";
import "package:yivi_core/src/providers/issuance_launcher.dart";
import "package:yivi_core/src/providers/nfc_availability_provider.dart";
import "package:yivi_core/src/providers/ocr_processor_provider.dart";
import "package:yivi_core/src/providers/preferences_provider.dart";
import "package:yivi_core/src/providers/rooted_device_detector_provider.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/activity/activity_detail_screen.dart";
import "package:yivi_core/src/screens/activity/widgets/activity_card.dart";
import "package:yivi_core/src/screens/activity/widgets/activity_detail_parts.dart";
import "package:yivi_core/src/screens/add_data/add_data_details_content.dart";
import "package:yivi_core/src/screens/data/credential_detail/credential_detail_screen.dart";
import "package:yivi_core/src/screens/data/data_tab.dart";
import "package:yivi_core/src/screens/loading/loading_screen.dart";
import "package:yivi_core/src/screens/notifications/notifications_provider.dart";
import "package:yivi_core/src/screens/notifications/widgets/notification_card.dart";
import "package:yivi_core/src/screens/pin/lock_gate.dart";
import "package:yivi_core/src/screens/pin/providers/biometric_provider.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_change_page.dart";
import "package:yivi_core/src/screens/session/issuance/issuance_permission.dart";
import "package:yivi_core/src/screens/session/issue_flow/issue_sheet.dart";
import "package:yivi_core/src/screens/session/result/issuance_success_screen.dart";
import "package:yivi_core/src/screens/session/session_screen.dart";
import "package:yivi_core/src/util/test_detection.dart";
import "package:yivi_core/src/widgets/bars/app_bar.dart";
import "package:yivi_core/src/widgets/credential_card/attribute_groups/attribute_group.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/builtin_card_templates.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";
import "package:yivi_core/src/widgets/credential_card/card_attribute_list.dart";
import "package:yivi_core/src/widgets/credential_card/models/credential_card_status.dart";
import "package:yivi_core/src/widgets/feedback/dialog.dart";
import "package:yivi_core/src/widgets/surfaces/row_highlight.dart";
import "package:yivi_core/yivi_core.dart" show YiviApp;

import "../irma_binding.dart";
import "../util.dart";
import "fake_app_integrity.dart";
import "fake_device_security.dart";
import "fake_local_auth.dart";
import "fake_rooted_device_detector.dart";

/// Unlocks the IRMA app and waits until the wallet is displayed.
Future<void> unlockAndWaitForHome(WidgetTester tester) async {
  await unlock(tester);
  await tester.waitFor(find.byType(DataTab).hitTestable());
}

Future<void> unlock(WidgetTester tester) async {
  await enterPin(tester, "12345");
}

Future<void> enterPin(WidgetTester tester, String pin) async {
  final splitPin = pin.split("");
  for (final digit in splitPin) {
    // The last: with the lock screen's scanner sheet open, its keypad is
    // over the lock screen's own.
    final key = find.byKey(Key("number_pad_key_${digit.toString()}")).last;
    // The keypad can be a frame behind the caller: pumpYiviApp returns as soon
    // as App exists, and the screens below it build after that.
    await tester.waitFor(key);
    await tester.tapAndSettle(key);
  }
  await tester.pumpAndSettle(const Duration(milliseconds: 1500));
}

Future<void> pumpYiviApp(
  WidgetTester tester,
  IrmaRepository repo, {
  Locale? defaultLanguage,
  List<Override>? providerOverrides,
  bool isDeviceRooted = false,
  bool isDeviceSecure = true,
  Duration? idleLockThreshold,
  // Biometric is off by default in tests (unavailable fake), so the opt-in
  // prompt / button never appear and don't interfere. Biometric tests pass an
  // available fake to opt in.
  LocalAuthentication? localAuth,
}) async {
  await tester.pumpWidgetAndSettle(
    ProviderScope(
      overrides: [
        irmaRepositoryProvider.overrideWithValue(repo),
        preferencesProvider.overrideWithValue(repo.preferences),
        rootedDeviceDetectorProvider.overrideWithValue(
          FakeRootedDeviceDetector(rooted: isDeviceRooted),
        ),
        deviceSecurityProvider.overrideWithValue(
          FakeDeviceSecurity(secure: isDeviceSecure),
        ),
        appIntegrityProvider.overrideWithValue(const FakeAppIntegrity()),
        ocrProcessorProvider.overrideWithValue(GoogleMLKitOcrProcessor()),
        localAuthProvider.overrideWithValue(
          localAuth ?? FakeLocalAuthentication(available: false),
        ),
        // Sims (and CI devices) have no NFC chip, so the real provider reports
        // notSupported and greys out passport/idcard/drivinglicence. Fake it
        // available; a test that wants the no-NFC case overrides it back.
        nfcAvailableProvider.overrideWith((ref) => Future.value(true)),
        // An issuer's website cannot be used in a test: the test issues the
        // card itself, as the website would (see issueCredentials). The
        // app's own flows (e-mail, phone, documents) still open.
        issuerOpenerProvider.overrideWith(
          (ref) => (d) async {
            final launcher = ref.read(issuanceLauncherProvider);
            if (launcher.issuesViaWebsite(d.credentialId)) return;
            await launcher.open(d.credentialId, d.issueURL);
          },
        ),
        if (idleLockThreshold != null)
          idleLockThresholdProvider.overrideWithValue(idleLockThreshold),
        ...?providerOverrides,
      ],
      child: TestContext(
        child: YiviApp(
          defaultLanguage: defaultLanguage ?? const Locale("en", "EN"),
        ),
      ),
    ),
  );

  // Wait for the App widget to be build inside of the YiviApp widget
  // (There is a builder wrapping the app widget that is used to check the preferred locale)
  await tester.waitFor(
    find.descendant(of: find.byType(YiviApp), matching: find.byType(App)),
  );

  // App existing is not enough: everything below it can still be missing, and
  // a Localizations scope that has not resolved yet renders a
  // SizedBox.shrink() without scheduling a frame, so pumpAndSettle can return
  // with the subtree blanked out. LockGate is the first widget App's builder
  // puts below itself, so finding it proves the subtree is mounted.
  await tester.waitFor(find.byType(LockGate));

  // The router starts at /loading, and LoadingScreen only subscribes to the
  // enrollment status in a post-frame callback before routing on to enrollment
  // or home. Wait for it to hand over, so callers see the screen the app
  // actually chose rather than the splash.
  await tester.waitUntilDisappeared(find.byType(LoadingScreen));
}

// Pump a new app and unlock it
Future<void> pumpAndUnlockApp(
  WidgetTester tester,
  IrmaRepository repo, {
  Locale? defaultLanguage,
  List<Override>? providerOverrides,
  bool isDeviceRooted = false,
  Duration? idleLockThreshold,
  LocalAuthentication? localAuth,
}) async {
  await pumpYiviApp(
    tester,
    repo,
    defaultLanguage: defaultLanguage,
    providerOverrides: providerOverrides,
    isDeviceRooted: isDeviceRooted,
    idleLockThreshold: idleLockThreshold,
    localAuth: localAuth,
  );
  await unlockAndWaitForHome(tester);
}

Future<SessionPointer> createIssuanceSession({
  required Map<String, String> attributes,
  Map<String, String> revocationKeys = const {},
  bool continueOnSecondDevice = true,
}) async {
  final groupedAttributes = groupBy<MapEntry<String, String>, String>(
    attributes.entries,
    (attr) => attr.key.split(".").take(3).join("."),
  );
  final credentialsJson = jsonEncode(
    groupedAttributes.entries
        .map(
          (credEntry) => {
            "credential": credEntry.key,
            "attributes": {
              for (final attrEntry in credEntry.value)
                attrEntry.key.split(".")[3]: attrEntry.value,
            },
            if (revocationKeys.containsKey(credEntry.key))
              "revocationKey": revocationKeys[credEntry.key],
          },
        )
        .toList(),
  );

  return await createTestSession('''
    {
      "@context": "https://irma.app/ld/request/issuance/v2",
      "credentials": $credentialsJson
    }
  ''', continueOnSecondDevice: continueOnSecondDevice);
}

Map<String, List<MapEntry<String, String>>> groupAttributes(
  Map<String, String> attributes,
) {
  final groupedAttributes = groupBy<MapEntry<String, String>, String>(
    attributes.entries,
    (attr) => attr.key.split(".").take(3).join("."),
  );
  return groupedAttributes;
}

String createIssuanceRequest(
  Map<String, String> attributes, {
  Map<String, String> revocationKeys = const {},
  int? sdJwtBatchSize,
}) {
  final grouped = groupAttributes(attributes);
  return createIssuanceRequestWithGroupedAttributes(
    grouped,
    revocationKeys: revocationKeys,
    sdJwtBatchSize: sdJwtBatchSize,
  );
}

String createIssuanceRequestWithGroupedAttributes(
  Map<String, List<MapEntry<String, String>>> groupedAttributes, {
  Map<String, String> revocationKeys = const {},
  int? sdJwtBatchSize,
}) {
  final credentialsJson = jsonEncode(
    groupedAttributes.entries
        .map(
          (credEntry) => {
            "credential": credEntry.key,
            "attributes": {
              for (final attrEntry in credEntry.value)
                attrEntry.key.split(".")[3]: attrEntry.value,
            },
            if (revocationKeys.containsKey(credEntry.key))
              "revocationKey": revocationKeys[credEntry.key],
            "sdJwtBatchSize": ?sdJwtBatchSize,
          },
        )
        .toList(),
  );

  return '''
    {
      "@context": "https://irma.app/ld/request/issuance/v2",
      "credentials": $credentialsJson
    }
  ''';
}

Future<void> startIssuanceSession(
  IntegrationTestIrmaBinding irmaBinding,
  Map<String, List<MapEntry<String, String>>> groupedAttributes, {
  Map<String, String> revocationKeys = const {},
  bool continueOnSecondDevice = true,
  int? sdJwtBatchSize,
}) async {
  final request = createIssuanceRequestWithGroupedAttributes(
    groupedAttributes,
    revocationKeys: revocationKeys,
    sdJwtBatchSize: sdJwtBatchSize,
  );

  // Start session
  await irmaBinding.repository.startTestSession(
    request,
    continueOnSecondDevice: continueOnSecondDevice,
  );
}

/// Starts an issuing session that adds the given credentials to the IRMA app.
/// The attributes should be specified in the display order.
Future<void> issueCredentials(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
  Map<String, String> attributes, {
  Locale? locale,
  Map<String, String> revocationKeys = const {},
  bool continueOnSecondDevice = true,
  bool declineOffer = false,
  int? sdJwtBatchSize,

  /// Attributes drawn by an attribute group (such as the driving licence
  /// categories table) instead of as rows; the caller checks those itself.
  Set<String> attributesInGroups = const {},
}) async {
  // Credential and attribute names in the issuance permission are resolved by
  // irmago, not by Flutter, so an explicitly requested locale has to reach the
  // Go client as well. Setting the in-app language preference is the only way
  // to do that mid-run: IrmaRepository turns the change into a SetLocaleEvent,
  // while AppReadyEvent's locale only counts on the first bridge start, which
  // for test_all.dart is the whole run. Tests that don't ask for a locale leave
  // the preference alone, so "use system language" keeps its default.
  if (locale != null) {
    await irmaBinding.repository.preferences.preferredLanguageCode.set(
      locale.languageCode,
    );
    await tester.pumpAndSettle();
  }

  locale ??= Locale("en", "EN");
  final groupedAttributes = groupAttributes(attributes);
  await startIssuanceSession(
    irmaBinding,
    groupedAttributes,
    revocationKeys: revocationKeys,
    continueOnSecondDevice: continueOnSecondDevice,
    sdJwtBatchSize: sdJwtBatchSize,
  );

  // Full-screen, or in the Change sheet when the user is adding a card for
  // a request there (the sheet waits for the issuer and shows the issuance).
  final issuancePageFinder = _issuancePage();
  await tester.waitFor(issuancePageFinder);
  final inSheet = find.byKey(const Key("sheet_issuance")).evaluate().isNotEmpty;

  // On top of another session (the issuer's link opened a second session),
  // the success screen leads back to it: "Back to {requestor}" when that is
  // a request, "OK" otherwise.
  final nested = find
      .byWidgetPredicate((w) => w is SessionScreen && w.hasUnderlyingSession)
      .evaluate()
      .isNotEmpty;

  // Check whether all credentials are displayed: one card picture each.
  final issuanceCards = findIssuanceCards();
  expect(issuanceCards, findsNWidgets(groupedAttributes.length));

  if (sdJwtBatchSize != null) {
    // The permission screen no longer prints the instance count ("N times
    // left"); check the count the offered credentials carry instead.
    for (final art in tester.widgetList<CredentialCardArt>(issuanceCards)) {
      expect(
        art.credential.batchInstanceCountsRemaining.values.nonNulls,
        contains(sdJwtBatchSize),
        reason: "batch instance count of ${art.credential.credentialId}",
      );
    }
  }

  // The expected names come from the schemes, in the test's language.
  final schemes = await irmaBinding.schemes();
  final languageCode = locale.languageCode;
  String translate(Map<String, String> name) =>
      name[languageCode] ?? name["en"] ?? "[translation missing]";
  DebugCredentialType? credentialType(String id) =>
      schemes.credentialTypes.where((type) => type.id == id).firstOrNull;

  // Check whether all credential type names are displayed. A built-in card
  // design draws the name inside its picture, not as a text widget.
  for (final credTypeId in groupedAttributes.keys) {
    if (builtinCardTemplate(credTypeId) != null) continue;
    final credType = credentialType(credTypeId)!;
    // findsWidgets, not `.last` + findsOneWidget: `.last` throws an opaque
    // "Bad state: No element" when nothing matches, hiding the real mismatch.
    expect(find.text(translate(credType.name)), findsWidgets);
  }

  // Check whether all attributes are displayed (order-independent).
  // Without the tag beside a value the request asks otherwise ("Asked: …").
  final attributeTexts = attributeRowTexts(
    find.byType(CardAttributeList),
  ).map((t) => t.data!).where((t) => !t.startsWith("Asked: ")).toList();

  // Build a map of displayed attribute name -> value pairs.
  final displayedAttributes = <String, String>{};
  for (var i = 0; i < attributeTexts.length; i += 2) {
    displayedAttributes[attributeTexts[i]] = attributeTexts[i + 1];
  }

  // Build a map of expected attribute name -> value pairs.
  final expectedAttributes = <String, String>{};
  for (final entry in attributes.entries) {
    if (attributesInGroups.contains(entry.key)) continue;
    final credTypeId = entry.key.substring(0, entry.key.lastIndexOf("."));
    final attrId = entry.key.substring(entry.key.lastIndexOf(".") + 1);
    final attrType = credentialType(
      credTypeId,
    )?.attributes.where((attribute) => attribute.id == attrId).firstOrNull;
    final attrName = attrType == null ? null : translate(attrType.name);
    // Folded into the one age row, with the other "over NN" values.
    if (RegExp(r"^over\d+$").hasMatch(attrId) &&
        !displayedAttributes.containsKey(attrName)) {
      continue;
    }
    if (attrName != null) {
      expectedAttributes[attrName] = entry.value;
    }
  }

  // Verify that all expected attributes are present in the displayed attributes.
  for (final entry in expectedAttributes.entries) {
    expect(
      displayedAttributes[entry.key],
      entry.value,
      reason:
          "Attribute '${entry.key}' expected '${entry.value}' but got '${displayedAttributes[entry.key]}'",
    );
  }

  // In the sheet there is no Cancel: back on step 3 declines.
  final buttonFinder = inSheet && declineOffer
      ? find.bySemanticsLabel("Go back").last
      : find.byKey(
          inSheet
              ? const Key("sheet_issue_add")
              : declineOffer
              ? const Key("session_close")
              : const Key("bottom_bar_primary"),
        );
  expect(buttonFinder, findsOneWidget);

  final forRequest =
      inSheet ||
      tester.widget<IssuancePermission>(issuancePageFinder).forRequest != null;
  await tester.tapAndSettle(buttonFinder);
  if (declineOffer) await confirmStopAddingIfAsked(tester);

  await tester.waitUntilDisappeared(issuancePageFinder);

  // In the sheet: "Success", then "Back to {requestor}" closes it.
  if (inSheet && !declineOffer) {
    final back = find.byKey(const Key("sheet_back_to_request"));
    await tester.waitFor(back);
    expect(
      find.descendant(of: back, matching: find.textContaining("Go back to ")),
      findsOneWidget,
    );
    await tester.tapAndSettle(back);
    // The sheet, and the choice page ("Which card"/"Which combination") it
    // was opened over, which goes with it.
    await tester.waitUntilDisappeared(
      find.byWidgetPredicate(
        (w) =>
            w.key == const Key("add_sheet") ||
            w.key == const Key("which_card_sheet") ||
            w.key == const Key("which_combination_sheet"),
        skipOffstage: false,
      ),
    );
    return;
  }

  if (nested && !declineOffer) {
    await tester.waitFor(find.byType(IssuanceSuccessScreen));
    // The button names where it goes back to (the text above it may too).
    expect(
      find.descendant(
        of: find.byKey(const Key("ok_button")),
        matching: find.textContaining("Go back to "),
      ),
      forRequest ? findsOneWidget : findsNothing,
    );
    await tester.tapAndSettle(find.byKey(const Key("ok_button")));
    await tester.waitUntilDisappeared(find.byType(IssuanceSuccessScreen));
  }
}

/// Generates a revocation key that can be used for issueCredentials.
String generateRevocationKey() {
  final r = Random();
  return String.fromCharCodes(List.generate(20, (index) => r.nextInt(26) + 97));
}

/// Revokes a previously issued credential.
Future<void> revokeCredential(String credId, String revocationKey) async {
  final Uri uri = Uri.parse("https://is.demo.staging.yivi.app/revocation");

  final request = await HttpClient().postUrl(uri);
  request.headers.set("Content-Type", "application/json");
  request.write('''
    {
      "@context": "https://irma.app/ld/request/revocation/v1",
      "type": "$credId",
      "revocationKey": "$revocationKey"
    }
  ''');

  final response = await request.close();
  if (response.statusCode != 200) {
    throw Exception(
      "Credential $credId could not be revoked: status code ${response.statusCode}",
    );
  }
}

Future<void> evaluateRequestor(
  WidgetTester tester,
  Finder reqeustorInfoFinder,
  String expectedName,
) async {
  // An activity shows its party card.
  final finder = find.descendant(
    of: reqeustorInfoFinder,
    matching: find.byWidgetPredicate((w) => w is ActivityHeroHeader),
    matchRoot: true,
  );
  expect(finder, findsAtLeast(1));
  final nameFinder = find.descendant(
    of: finder,
    matching: find.text(expectedName),
  );
  expect(nameFinder, findsOneWidget);
}

/// One label-value entry in an [attributes] list. The value is one of:
/// - `String`: a leaf row (label + value)
/// - `List<String>`: a primitive array, rendered as bullets (a [Matcher] may
///   stand in for any of them)
/// - [Block] (`List<AttrRow>`): a nested group
/// - `List<Block>`: an array of nested items
/// - [Matcher]: a leaf row whose value is only known by shape, such as a
///   holder `did:key` that differs per issuance
typedef AttrRow = (String label, Object value);

/// Ordered list of rows, used for nested groups and as item children.
typedef Block = List<AttrRow>;

/// Finds the credential cards shown in a session or a log: the cards a
/// disclosure shares, on its change page ([SharedCardBlock]) and the credentials of an
/// activity ([ActivityCredentialTile]). Tree order is kept, so `.at(i)` follows the screen order.
Finder findCredentialCards({bool skipOffstage = true}) =>
    find.byWidgetPredicate(
      (w) => w is SharedCardBlock || w is ActivityCredentialTile,
      skipOffstage: skipOffstage,
    );

/// On the details of a shared or signed activity, which lists the values
/// flat: opens the page with the cards they came from, one
/// [ActivityCredentialTile] each. Does nothing on other activities, which show
/// their cards in place.
Future<void> openActivityCards(WidgetTester tester) async {
  final view = find.byKey(const Key("activity_view_cards"));
  if (view.evaluate().isEmpty) return;
  await tester.ensureVisible(view);
  await tester.pumpAndSettle();
  await tester.tapAndSettle(view);
  await tester.waitFor(find.byKey(const Key("activity_cards_page")));
}

/// The issuance permission: the full-screen one, or its content in the
/// Change sheet.
Finder _issuancePage({bool skipOffstage = true}) => find.byWidgetPredicate(
  (w) => w is IssuancePermission || w.key == const Key("sheet_issuance"),
  skipOffstage: skipOffstage,
);

/// The close button on an offer asks "Stop adding?" first: confirms it,
/// when it is asked.
Future<void> confirmStopAddingIfAsked(WidgetTester tester) async {
  final confirm = find.byKey(const Key("dialog_confirm_button"));
  if (confirm.evaluate().isNotEmpty) await tester.tapAndSettle(confirm);
}

/// Finds the card pictures of the credentials offered on the issuance
/// permission, one per credential: the large card at the top, or each card
/// of the pile (the first card in front, so drawn last). Not smaller
/// pictures, such as the 36 wide ones above each card's values or the one
/// in the bar. Pass one of them to [evaluateCredentialCard] to check that
/// credential's name, issuer and attributes ("This goes in your app").
Finder findIssuanceCards({bool skipOffstage = false}) => find.descendant(
  of: _issuancePage(skipOffstage: skipOffstage),
  matching: find.byWidgetPredicate(
    (w) => w is CredentialCardArt && w.width >= 100,
    skipOffstage: skipOffstage,
  ),
  skipOffstage: skipOffstage,
);

/// Finds the open credential detail view (the data tab's card detail).
Finder findCredentialDetail() => find.byType(CredentialDetailScreen);

bool _isCardRoot(Widget w) =>
    w is SharedCardBlock ||
    w is ActivityCredentialTile ||
    w is CredentialDetailScreen ||
    w is CredentialCardArt;

/// The card [finder] points at: the widget itself when it is a card, or else
/// the outermost card below it.
Element _cardRoot(Finder finder) {
  final elements = finder.evaluate().toList();
  expect(
    elements.length,
    1,
    reason: "evaluateCredentialCard needs exactly one card, found $elements",
  );
  final element = elements.single;
  if (_isCardRoot(element.widget)) return element;
  final below = find
      .descendant(
        of: finder,
        matching: find.byWidgetPredicate(
          (w) =>
              w is SharedCardBlock ||
              w is ActivityCredentialTile ||
              w is CredentialDetailScreen,
        ),
      )
      .evaluate();
  if (below.isNotEmpty) return below.first;
  final art = find
      .descendant(of: finder, matching: find.byType(CredentialCardArt))
      .evaluate();
  expect(art, isNotEmpty, reason: "No credential card found below $finder");
  return art.first;
}

/// Whether a card that is not read from the wallet (a shared card, a card
/// in the activity) is past [expiryDate], in unix seconds.
bool _expiredBy(int? expiryDate) =>
    expiryDate != null &&
    expiryDate != 0 &&
    !DateTime.now().isBefore(
      DateTime.fromMillisecondsSinceEpoch(expiryDate * 1000),
    );

/// Whether such a card expires within seven days, the line irmago draws.
bool _expiresSoonBy(int? expiryDate) =>
    expiryDate != null &&
    expiryDate != 0 &&
    !_expiredBy(expiryDate) &&
    DateTime.fromMillisecondsSinceEpoch(
          expiryDate * 1000,
        ).difference(DateTime.now()) <=
        const Duration(days: 7);

/// The status a card shows for [status]:
/// revoked over expired over expiring soon.
String? _statusName(CredentialCardStatus status) => status.revoked
    ? "revoked"
    : status.isExpired
    ? "expired"
    : status.hasWarning
    ? "expiring"
    : null;

/// Checks a credential card. Works on every way the app draws a credential:
/// - [ActivityCredentialTile] (activity details);
/// - [SharedCardBlock] (a shared card on a disclosure's change page);
/// - [CredentialDetailScreen] (the data tab's card detail; see
///   [navigateToCredentialDetailsPage] and [findCredentialDetail]);
/// - [CredentialCardArt] on the issuance permission (see [findIssuanceCards]).
///
/// Not every check applies to every kind; the redesigned widgets no longer
/// show a status header or instance-count footer everywhere, so for those the
/// state is checked on the credential the widget draws instead (see the
/// per-kind helpers below). Checks that cannot apply fail loudly.
Future<void> evaluateCredentialCard(
  WidgetTester tester,
  Finder credentialCardFinder, {
  String? credentialName,
  String? issuerName,
  int? instancesRemaining,

  /// Expected card attributes in render order. The DFS preorder of this list
  /// must match, element-for-element, the rendered leaves and primitive-array
  /// rows on the card. See [AttrRow] for the supported value shapes.
  List<AttrRow>? attributes,

  /// Color-comparison check for disclosure cards. Each row's value is the
  /// expected value the verifier asked for; the matcher checks that the
  /// rendered text for that label is colored green if it matches, red
  /// otherwise. Flat-only — only `String` values are honored.
  List<AttrRow>? attributesCompareTo,
  String? footerText,
  IrmaCardStyle? style,
  bool? isRevoked,
  bool? isExpired,
  bool? isExpiringSoon,

  /// Overrides the default Reobtain-button expectation. By default, the helper
  /// expects a Reobtain button when the cred is expired/revoked/expiring. Pass
  /// `false` for OID4VCI creds (no IssueURL → button never rendered, even when
  /// in a warning state).
  bool? expectReobtainButton,
}) async {
  // The cards a disclosure shares are on its change page: the overview has
  // only names and values. Open it when the card is not on screen.
  final pile = find.byKey(const Key("share_pile"));
  bool missing() {
    try {
      return credentialCardFinder.evaluate().isEmpty;
      // `.first` or `.at(i)` of nothing.
      // ignore: avoid_catching_errors
    } on Error {
      return true;
    }
  }

  // A finished add step: on to the overview ("See what you share").
  final next = find.byKey(const Key("share_next"));
  if (missing() &&
      find
          .descendant(of: next, matching: find.textContaining("See what you"))
          .evaluate()
          .isNotEmpty) {
    await tester.tap(next);
    await tester.pumpAndSettle();
  }
  if (missing() && pile.evaluate().isNotEmpty) {
    await tester.ensureVisible(pile);
    await tester.pumpAndSettle();
    await tester.tap(pile);
    await tester.pumpAndSettle();
    await tester.waitFor(find.byKey(const Key("change_page")));
  }
  final root = _cardRoot(credentialCardFinder);
  final rootFinder = find.byElementPredicate((e) => e == root);
  final widget = root.widget;

  if (footerText != null) {
    throw ArgumentError("footerText does not apply to ${widget.runtimeType}");
  }

  // The header (name + issuer), the selection and the style.
  final CredentialCardStatus status;
  final Finder attributeListFinder;
  switch (widget) {
    case SharedCardBlock():
      // A card on the change page: what is shared is what is selected, so
      // there is no selection to check.
      final instance = widget.card;
      status = CredentialCardStatus(
        expiryDateUnix: instance.expiryDate,
        expired: _expiredBy(instance.expiryDate),
        expiresSoon: _expiresSoonBy(instance.expiryDate),
        revoked: instance.revoked,
        batchInstanceCountsRemaining: {
          instance.format: instance.batchInstanceCountRemaining,
        },
        issueUrl: instance.issueUrl,
      );
      attributeListFinder = find.descendant(
        of: rootFinder,
        matching: find.byType(CardAttributeList),
      );
      // The tile's own texts: the name(s), then the issuer(s).
      if (credentialName != null || issuerName != null) {
        final ownTexts = _textsOutside(rootFinder, [
          find.descendant(
            of: rootFinder,
            matching: find.byType(CredentialCardArt),
          ),
          attributeListFinder,
        ]);
        if (credentialName != null) {
          expect(ownTexts.firstOrNull, credentialName);
        }
        if (issuerName != null) {
          expect(ownTexts.elementAtOrNull(1), issuerName);
        }
      }
      if (style != null) {
        final unusable = status.isExpired || status.revoked;
        expect(unusable, style == IrmaCardStyle.danger, reason: "style $style");
      }
      if (instancesRemaining != null) {
        expect(instance.batchInstanceCountRemaining, instancesRemaining);
      }

    case ActivityCredentialTile():
      final credential = widget.credential;
      status = CredentialCardStatus(
        expiryDateUnix: credential.expiryDate,
        expired: _expiredBy(credential.expiryDate),
        expiresSoon: _expiresSoonBy(credential.expiryDate),
        revoked: credential.revoked,
        batchInstanceCountsRemaining: const {},
        issueUrl: credential.issueUrl,
      );
      attributeListFinder = find.descendant(
        of: rootFinder,
        matching: find.byType(CardAttributeList),
      );
      // The tile's own texts: the credential name, then the issuer name.
      if (credentialName != null || issuerName != null) {
        final ownTexts = _textsOutside(rootFinder, [
          find.descendant(
            of: rootFinder,
            matching: find.byType(CredentialCardArt),
          ),
          attributeListFinder,
        ]);
        if (credentialName != null) {
          expect(ownTexts.firstOrNull, credentialName);
        }
        if (issuerName != null) {
          expect(ownTexts.elementAtOrNull(1), issuerName);
        }
      }
      if (style != null || instancesRemaining != null) {
        throw ArgumentError(
          "style and instancesRemaining do not apply to an activity credential",
        );
      }

    case CredentialDetailScreen():
      final credential = _walletCredential(tester, root, widget.hash);
      // A card in the wallet says itself whether it has expired or will
      // soon: irmago decides that.
      status = CredentialCardStatus(
        expiryDateUnix: credential.expiryDate,
        expired: credential.expired,
        expiresSoon: credential.expiresSoon,
        revoked: credential.revoked,
        batchInstanceCountsRemaining: credential.batchInstanceCountsRemaining,
        issueUrl: credential.issueUrl,
      );
      attributeListFinder = find.descendant(
        of: rootFinder,
        matching: find.byType(CardAttributeList),
      );

      if (credentialName != null) {
        // The page heading (the card picture shows the name as well).
        expect(
          find.descendant(
            of: rootFinder,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Text &&
                  w.data == credentialName &&
                  w.style?.fontSize == 24,
            ),
          ),
          findsOneWidget,
          reason: "credential name heading '$credentialName'",
        );
      }
      if (issuerName != null) {
        // The "Issued by" row of the About section.
        expect(
          find.descendant(of: rootFinder, matching: find.text(issuerName)),
          findsWidgets,
        );
      }
      if (style != null) {
        switch (style) {
          case IrmaCardStyle.danger:
            expect(status.isExpired || status.revoked, isTrue);
          case IrmaCardStyle.normal:
            expect(status.isExpired || status.revoked, isFalse);
          case IrmaCardStyle.highlighted:
            throw ArgumentError(
              "style highlighted does not apply to the detail screen",
            );
        }
      }
      if (instancesRemaining != null) {
        // How often it can still be shared, in About this card.
        expect(
          find.descendant(
            of: rootFinder,
            matching: find.text(
              instancesRemaining == 1
                  ? "Once more"
                  : "$instancesRemaining more times",
            ),
          ),
          findsOneWidget,
        );
      }

      // One notice under the name when something is wrong, as the detail
      // screen decides it: revoked (a barred circle), else expired, used
      // up, expiring or a few shares left (a clock; expiry only with an
      // expiry date). None when all is well.
      final hasExpiry = status.expiryDate != null;
      final time = status.timeExpireState;
      final shares = status.instanceExpireState;
      final noticeIcon = status.revoked
          ? Icons.block_rounded
          : (time == ExpireState.expired && hasExpiry) ||
                shares == ExpireState.expired ||
                (time == ExpireState.almostExpired && hasExpiry) ||
                shares == ExpireState.almostExpired
          ? Icons.schedule_rounded
          : null;
      final notice = find.descendant(
        of: rootFinder,
        matching: find.byKey(const Key("credential_detail_notice")),
      );
      if (noticeIcon == null) {
        expect(notice, findsNothing, reason: "no notice on a valid card");
      } else {
        expect(
          find.descendant(of: notice, matching: find.byIcon(noticeIcon)),
          findsOneWidget,
          reason: "notice icon $noticeIcon",
        );
      }
      // The validity row of About this card: revoked, or until when.
      final validity = find.descendant(
        of: rootFinder,
        matching: find.byKey(const Key("credential_detail_validity_value")),
      );
      expect(validity, findsOneWidget);
      if (status.revoked) {
        expect(tester.widget<Text>(validity).data, "Revoked");
      }

    case CredentialCardArt():
      final credential = widget.credential;
      status = CredentialCardStatus(
        expiryDateUnix: credential.expiryDate,
        revoked: credential.revoked,
        batchInstanceCountsRemaining: credential.batchInstanceCountsRemaining,
        issueUrl: credential.issueUrl,
      );

      // On the issuance permission the values of each card are under the
      // card (or the pile) at the top: the list of the same credential.
      final permission = find.ancestor(
        of: rootFinder,
        matching: find.byType(IssuancePermission),
      );
      if (permission.evaluate().isNotEmpty) {
        attributeListFinder = find
            .descendant(
              of: permission,
              matching: find.byWidgetPredicate(
                (w) =>
                    w is CardAttributeList &&
                    w.credentialId == credential.credentialId,
                skipOffstage: false,
              ),
              skipOffstage: false,
            )
            .first;
      } else {
        attributeListFinder = find.byWidgetPredicate((_) => false);
        if (attributes != null && attributes.isNotEmpty) {
          throw ArgumentError(
            "A card picture outside the issuance permission has no attributes",
          );
        }
      }

      // The name and issuer drawn on the card (unless an SVG design is
      // used, the issuer's or Yivi's own, which draws them in its own way).
      if (credentialName != null) {
        expect(credential.name, credentialName);
        if ((credential.display?.svgTemplates.isEmpty ?? true) &&
            builtinCardTemplate(credential.credentialId) == null) {
          expect(
            find.descendant(
              of: rootFinder,
              matching: find.text(credentialName),
            ),
            findsOneWidget,
          );
        }
      }
      if (issuerName != null) {
        expect(credential.issuer.name, issuerName);
      }
      if (style != null) {
        expect(
          status.isExpired || status.revoked,
          style == IrmaCardStyle.danger,
          reason: "style $style",
        );
      }
      if (instancesRemaining != null) {
        expect(
          credential.batchInstanceCountsRemaining.values.nonNulls.firstOrNull,
          instancesRemaining,
        );
      }

    default:
      throw StateError("Unexpected card root ${widget.runtimeType}");
  }

  // The status. The redesigned widgets show it as a chip on the detail
  // screen only, so it is compared on the credential they draw, the same
  // way the old card header picked its status text.
  final statusName = _statusName(status);
  if (isRevoked != null) {
    expect(statusName == "revoked", isRevoked, reason: "isRevoked");
  }
  if (isExpired != null) {
    expect(statusName == "expired", isExpired, reason: "isExpired");
  }
  if (isExpiringSoon != null) {
    expect(statusName == "expiring", isExpiringSoon, reason: "isExpiringSoon");
  }

  // The Reobtain button. Only the detail screen has one; it shows it whenever
  // the credential has an issue URL, not only when it needs reobtaining.
  final shouldCheckCardStatus =
      isRevoked != null || isExpired != null || isExpiringSoon != null;
  if (shouldCheckCardStatus || expectReobtainButton != null) {
    final isReobtainable =
        expectReobtainButton ??
        ((isExpired ?? false) ||
            (isRevoked ?? false) ||
            (isExpiringSoon ?? false));
    if (widget is CredentialDetailScreen) {
      final reobtain = find.descendant(
        of: rootFinder,
        matching: find.byKey(const Key("credential_detail_reobtain")),
      );
      if (isReobtainable) {
        expect(reobtain, findsOneWidget);
      } else if (expectReobtainButton == false) {
        expect(reobtain, findsNothing);
      }
    } else if (widget is SharedCardBlock) {
      // No button on the tile: check the credential would offer one.
      expect(status.showReobtain, isReobtainable, reason: "reobtainable");
    }
    // A card picture on the issuance permission: nothing to reobtain there.
  }

  if (attributes != null) {
    _evaluateAttributes(
      tester,
      attributeListFinder,
      attributes,
      attributesCompareTo,
    );
  }
}

/// The credential with [hash] in the wallet, as the detail screen shows it.
Credential _walletCredential(
  WidgetTester tester,
  Element context,
  String hash,
) {
  final cards = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(credentialOrderControllerProvider).value;
  final credential = cards?.firstWhereOrNull((c) => c.hash == hash);
  expect(credential, isNotNull, reason: "No card with hash $hash in wallet");
  return credential!;
}

/// The texts under [root] that are not under any of [exclude], in tree order.
List<String> _textsOutside(Finder root, List<Finder> exclude) {
  final excluded = {
    for (final f in exclude)
      ...find
          .descendant(of: f, matching: find.byType(Text), matchRoot: true)
          .evaluate(),
  };
  return find
      .descendant(of: root, matching: find.byType(Text))
      .evaluate()
      .where((e) => !excluded.contains(e))
      .map((e) => (e.widget as Text).data)
      .nonNulls
      .toList();
}

void _evaluateAttributes(
  WidgetTester tester,
  Finder cardAttList,
  List<AttrRow> attributes,
  List<AttrRow>? attributesCompareTo,
) {
  if (attributes.isEmpty) {
    // Expect no attribute list
    expect(cardAttList, findsNothing);
    return;
  }

  _matchAttributes(tester, cardAttList, attributes);

  if (attributesCompareTo == null) return;
  final renderedMap = _renderedLabelValues(tester, cardAttList);
  for (final (label, expected) in attributesCompareTo) {
    if (expected is! String) {
      throw ArgumentError(
        "attributesCompareTo only supports String values; got ${expected.runtimeType} for '$label'",
      );
    }
    final renderedValues = renderedMap[label];
    expect(
      renderedValues,
      isNotNull,
      reason: "attributesCompareTo: label '$label' not rendered",
    );
    expect(
      renderedValues!.length,
      1,
      reason:
          "attributesCompareTo: label '$label' must be a leaf, got ${renderedValues.length} values",
    );
    final renderedValue = renderedValues.single;
    final textFinder = find.descendant(
      of: cardAttList,
      matching: find.text(renderedValue),
    );
    expect(textFinder, findsOneWidget);

    final expectedTextColor = renderedValue == expected
        ? const Color(0xff00973a)
        : const Color(0xffbd1919);
    expect(
      (textFinder.evaluate().first.widget as Text).style?.color,
      expectedTextColor,
    );
  }
}

const _showAllAges = {"Show all ages", "Toon alle leeftijden"};

/// The texts of the attribute rows under [attributeList], leaving out those
/// inside an attribute group (such as the driving licence categories table),
/// which lays out its attributes in its own way.
List<Text> attributeRowTexts(Finder attributeList) {
  final inGroups = find
      .descendant(
        of: find.descendant(
          of: attributeList,
          matching: find.byType(AttributeGroupScope),
        ),
        matching: find.byType(Text),
      )
      .evaluate()
      .toSet();
  return find
      .descendant(of: attributeList, matching: find.byType(Text))
      .evaluate()
      .where((e) => !inGroups.contains(e))
      .map((e) => e.widget as Text)
      .where((t) => t.data != null)
      // The link under the one age row the "over NN" values fold into.
      .where((t) => !_showAllAges.contains(t.data))
      .toList();
}

/// Walks the card's attribute list and pairs each label with its run of
/// following values, recovering an ordered list of (label, [values]) entries.
/// Classification keys off the font sizes used by the renderer
/// (`yivi_credential_card_attribute_list.dart`):
///   - 14: label (leaf or prim-array)
///   - 16: leaf value or prim-array bullet
///   - 12: eyebrow header (group/item) — closes the current run, ignored.
List<_LabelValues> _renderedRows(WidgetTester tester, Finder cardAttList) {
  final texts = attributeRowTexts(cardAttList);
  // The headings of nested objects and lists (folds) have the label's size:
  // they close the current run, as an eyebrow does.
  final headings = find
      .descendant(
        of: find.descendant(
          of: cardAttList,
          matching: find.byKey(const Key("attribute_fold_header")),
        ),
        matching: find.byType(Text),
      )
      .evaluate()
      .map((e) => e.widget)
      .toSet();
  // The values of a list of plain values are chips with the label's size.
  final arrayValues = find
      .descendant(
        of: cardAttList,
        matching: find.byKey(const Key("attribute_array_value")),
      )
      .evaluate()
      .map((e) => e.widget)
      .toSet();

  final rendered = <_LabelValues>[];
  String? pendingLabel;
  List<String>? pendingValues;

  void flush() {
    if (pendingLabel != null) {
      rendered.add(_LabelValues(pendingLabel!, pendingValues ?? const []));
      pendingLabel = null;
      pendingValues = null;
    }
  }

  for (final t in texts) {
    final size = t.style?.fontSize;
    final data = t.data;
    if (data == null) continue;
    if (headings.contains(t)) {
      flush();
      continue;
    }
    if (arrayValues.contains(t)) {
      pendingValues?.add(data);
      continue;
    }
    if (size == 14) {
      flush();
      pendingLabel = data;
      pendingValues = [];
    } else if (size == 16) {
      if (pendingLabel == null) continue;
      pendingValues!.add(data);
    } else {
      // Eyebrow (12) or unknown — closes the current label's value run.
      flush();
    }
  }
  flush();
  return rendered;
}

/// Convenience wrapper around [_renderedRows] for callers that want a
/// label-keyed lookup (used by [attributesCompareTo]). Asserts uniqueness.
Map<String, List<String>> _renderedLabelValues(
  WidgetTester tester,
  Finder cardAttList,
) {
  final rows = _renderedRows(tester, cardAttList);
  final map = <String, List<String>>{};
  for (final r in rows) {
    map[r.label] = r.values;
  }
  return map;
}

/// Flattens an ordered [List<AttrRow>] tree into a sequence of (label, [values])
/// expectations in DFS preorder. Mirrors the renderer's flatten step
/// (`yivi_credential_card_attribute_list.dart`): leaves emit one entry,
/// primitive arrays emit one entry with all bullets, item arrays recurse
/// into each item's children, and nested groups recurse into their children.
List<_ExpectedRow> _flattenExpected(List<AttrRow> rows) {
  final out = <_ExpectedRow>[];
  bool isValue(Object? v) => v is String || v is Matcher;
  void walk(List<AttrRow> rows) {
    for (final (label, value) in rows) {
      if (isValue(value)) {
        out.add((label: label, values: [value]));
      } else if (value is List) {
        if (value.isEmpty) {
          out.add((label: label, values: const []));
        } else if (value.every(isValue)) {
          out.add((label: label, values: value.cast<Object>()));
        } else if (value.every((v) => v is List)) {
          // List<Block>: array of items. Recurse into each item: every
          // value is a labelled row (an item's header is its place, a
          // heading the renderer marks).
          for (final item in value) {
            walk((item as List).cast<AttrRow>());
          }
        } else if (value.every((v) => v is AttrRow)) {
          // List<AttrRow>: a nested group. Recurse into its children without
          // emitting a row for the group itself -- the renderer draws the
          // group label as an eyebrow, which _renderedRows drops.
          walk(value.cast<AttrRow>());
        } else {
          throw ArgumentError(
            "Mixed list at '$label': expected List<String>, "
            "List<Block>, or List<AttrRow>; got $value",
          );
        }
      } else {
        throw ArgumentError(
          "Unsupported value type at '$label': ${value.runtimeType}",
        );
      }
    }
  }

  walk(rows);
  return out;
}

/// Order-strict matcher: rendered and expected sequences must match
/// element-for-element (label and value-list).
void _matchAttributes(
  WidgetTester tester,
  Finder cardAttList,
  List<AttrRow> expected,
) {
  final rendered = _renderedRows(tester, cardAttList);
  final flat = _flattenExpected(expected);

  if (rendered.length != flat.length) {
    fail(
      "Attribute row count mismatch.\n"
      "  expected (${flat.length}): $flat\n"
      "  rendered (${rendered.length}): $rendered",
    );
  }
  for (var i = 0; i < flat.length; i++) {
    expect(
      rendered[i].label,
      flat[i].label,
      reason:
          "Row $i label mismatch.\n  expected: $flat\n  rendered: $rendered",
    );
    expect(
      rendered[i].values,
      flat[i].values,
      reason:
          "Row $i values mismatch for '${flat[i].label}'.\n"
          "  expected: $flat\n  rendered: $rendered",
    );
  }
}

/// An expected row: its label and its values, each a [String] or a [Matcher].
typedef _ExpectedRow = ({String label, List<Object> values});

class _LabelValues {
  final String label;
  final List<String> values;
  const _LabelValues(this.label, this.values);

  @override
  String toString() => "($label → $values)";
}

Future<void> evaluateNotificationCard(
  WidgetTester tester,
  Finder notificationCardFinder, {
  String? title,
  String? content,
  bool? read,
}) async {
  expect(notificationCardFinder, findsOneWidget);

  if (title != null) {
    expect(
      find.descendant(of: notificationCardFinder, matching: find.text(title)),
      findsOneWidget,
    );
  }

  if (content != null) {
    expect(
      find.descendant(of: notificationCardFinder, matching: find.text(content)),
      findsOneWidget,
    );
  }

  if (read != null) {
    final notificationCardWidget =
        notificationCardFinder.evaluate().single.widget as NotificationCard;
    expect(notificationCardWidget.notification.read, read);
  }
}

Future<void> navigateBack(WidgetTester tester) async {
  await tester.tapAndSettle(find.byType(YiviBackButton));
}

/// The scroll view of the data tab's cards. The data tab has more than one
/// [Scrollable] (the search field has one too), so scrolling there needs it.
Finder walletScrollable() => find
    .descendant(
      of: find.byKey(const Key("wallet_scroll")),
      matching: find.byType(Scrollable),
    )
    .first;

/// The scroll view of the open credential detail view.
Finder credentialDetailScrollable() => find
    .descendant(of: findCredentialDetail(), matching: find.byType(Scrollable))
    .first;

/// The tappable cards on the data tab of the credential type [credId], one per
/// credential instance, in the user's order. Several instances of one type
/// share the key, so use `.at(i)` to pick one.
Finder findWalletCards(String credId, {bool skipOffstage = true}) =>
    find.byKey(Key("${credId}_tile"), skipOffstage: skipOffstage);

/// All tappable cards on the data tab, in screen order: a GestureDetector in
/// the stack and grid, a RowPress in the list.
Finder findAllWalletCards({bool skipOffstage = true}) => find.byWidgetPredicate(
  (w) =>
      (w is GestureDetector || w is RowPress) &&
      w.key is ValueKey<String> &&
      (w.key as ValueKey<String>).value.endsWith("_tile"),
  skipOffstage: skipOffstage,
);

/// The credential type ids of the cards on the data tab, in screen order
/// (one entry per card, so per credential instance).
List<String> walletCardCredentialIds(WidgetTester tester) =>
    findAllWalletCards(skipOffstage: false).evaluate().map((e) {
      final key = (e.widget.key as ValueKey<String>).value;
      return key.substring(0, key.length - "_tile".length);
    }).toList();

/// The cards in the wallet (credential instances), in the user's order, as
/// the data tab gets them.
List<Credential> walletCards(WidgetTester tester) =>
    ProviderScope.containerOf(
      tester.element(find.byType(App)),
      listen: false,
    ).read(credentialOrderControllerProvider).value ??
    const [];

/// Switches the data tab to [view] (stack is the default on phones). In the
/// stack view the cards overlap, so tapping one in the middle hits the next
/// one; the list view avoids that.
Future<void> showWalletView(WidgetTester tester, WalletView view) async {
  // The view is picked in the menu under the cards' count.
  final menu = find.byKey(const Key("wallet_arrange"));
  await tester.waitFor(menu);
  if (!tester.any(menu.hitTestable())) {
    await tester.scrollUntilVisible(
      menu.hitTestable(),
      -200,
      scrollable: walletScrollable(),
    );
  }
  await tester.tapAndSettle(menu);
  await tester.tapAndSettle(find.byKey(Key("wallet_view_${view.name}")));
}

/// Types [query] into the data tab's search field. The cards are filtered as
/// you type; an empty query shows all cards again.
Future<void> searchWallet(WidgetTester tester, String query) async {
  final field = find.byKey(const Key("search_field"));
  await tester.tapAndSettle(field);
  await tester.enterText(field, query);
  await tester.pumpAndSettle(const Duration(milliseconds: 500));
}

/// Opens the detail view of a card of credential type [credId] on the data
/// tab ([index] picks one of several cards of that type).
Future<void> navigateToCredentialDetailsPage(
  WidgetTester tester,
  String credId, {
  int index = 0,
}) async {
  await showWalletView(tester, WalletView.list);
  final cardFinder = findWalletCards(credId).at(index).hitTestable();
  await tester.scrollUntilVisible(
    cardFinder,
    75,
    scrollable: walletScrollable(),
  );
  await tester.tapAndSettle(cardFinder);

  // Expect detail page
  await tester.waitFor(findCredentialDetail());
  expect(findCredentialDetail(), findsOneWidget);
}

/// Closes the credential detail view with its Done button.
Future<void> closeCredentialDetail(WidgetTester tester) async {
  await tester.tapAndSettle(find.byKey(const Key("credential_detail_done")));
  await tester.waitUntilDisappeared(findCredentialDetail());
}

/// Deletes the card shown in the open credential detail view, confirming the
/// dialog. The detail view closes afterwards.
Future<void> deleteCredentialFromDetail(WidgetTester tester) async {
  final deleteButton = find.byKey(const Key("credential_detail_delete"));
  await tester.scrollUntilVisible(
    deleteButton.hitTestable(),
    200,
    scrollable: credentialDetailScrollable(),
  );
  await tester.tapAndSettle(deleteButton);

  final dialog = find.byType(YiviDialog);
  expect(dialog, findsOneWidget);
  await tester.tapAndSettle(
    find.descendant(of: dialog, matching: find.text("Delete")),
  );
  await tester.waitUntilDisappeared(findCredentialDetail());
}

/// Whether the notifications tab button shows its unread dot. The dot has no
/// key; it is drawn exactly when the notifications have unread ones.
bool notificationsIndicatorShown(WidgetTester tester) {
  final state = ProviderScope.containerOf(
    tester.element(find.byKey(const Key("nav_button_notifications"))),
  ).read(notificationsProvider);
  return state is NotificationsLoaded && state.hasUnread;
}

Future<void> openAddCredentialDetailsScreen(
  WidgetTester tester,
  IntegrationTestIrmaBinding binding, {
  required String fullCredentialId,
  List<Override> overrides = const [],
}) async {
  await tapAddCredentialTile(
    tester,
    binding,
    fullCredentialId: fullCredentialId,
    overrides: overrides,
  );
  await tester.waitFor(find.byType(AddDataDetailsContent));
}

/// "Add" on the details in the Add data sheet: the next step opens in the
/// sheet.
Future<void> tapAddOnSheetDetails(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key("sheet_go_button")));
  // The next step can start with a focused field (e-mail, phone), whose
  // cursor never settles: pump a fixed while.
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Opens the Add data sheet and taps the tile of [fullCredentialId], which
/// opens its details in the sheet.
Future<void> tapAddCredentialTile(
  WidgetTester tester,
  IntegrationTestIrmaBinding binding, {
  required String fullCredentialId,
  List<Override> overrides = const [],
}) async {
  await pumpAndUnlockApp(
    tester,
    binding.repository,
    providerOverrides: overrides.isEmpty ? null : overrides,
  );

  // The round plus button next to the data tab's search field.
  final addDataButton = find.descendant(
    of: find.byType(DataTab),
    matching: find.byIcon(CupertinoIcons.add),
  );
  await tester.tapAndSettle(addDataButton);

  final addCredentialTile = find.byKey(Key("${fullCredentialId}_tile"));
  await tester.scrollUntilVisible(
    addCredentialTile,
    300,
    // The list's own scrollable in the sheet: the search field above it has
    // a (sideways) one as well.
    scrollable: find
        .descendant(
          of: find.byKey(const Key("add_data_sheet")),
          matching: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          ),
        )
        .first,
  );
  // The list is lazy: a row just below the screen is built already, so
  // bring it on screen before tapping.
  await tester.ensureVisible(addCredentialTile);
  await tester.pumpAndSettle();
  await tester.tapAndSettle(addCredentialTile);
}

/// Drags the open sheet down by its header, far enough to close it: the
/// pages of adding a card have no close button. Once adding has started it
/// asks first ("Stop adding …?").
Future<void> dragSheetHeaderDown(WidgetTester tester) async {
  final g = await tester.startGesture(
    tester.getCenter(find.byKey(const Key("glass_sheet_title")).last),
  );
  for (var i = 0; i < 10; i++) {
    await g.moveBy(const Offset(0, 50));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await g.up();
  await tester.pump(const Duration(milliseconds: 400));
}

/// The activity cards of [kind] ("Deleted", "Shared", …): each card's second
/// line starts with it, followed by the cards involved.
Finder findActivityOfKind(String kind) => find.byWidgetPredicate(
  (w) =>
      w is Text &&
      w.data == null &&
      (w.textSpan?.toPlainText() ?? "").startsWith(kind),
);

/// Navigates to the Activity tab and opens the most recent activity entry.
Future<void> navigateToLatestActivity(WidgetTester tester) async {
  expect(find.byKey(const Key("nav_button_activity")), findsOneWidget);

  await tester.tap(
    find.byKey(const Key("nav_button_activity"), skipOffstage: false),
  );
  await tester.pump(const Duration(seconds: 1));

  // Tap the top activity card
  await tester.tapAndSettle(
    find.byType(ActivityCard, skipOffstage: false).at(0),
  );
  expect(find.byType(ActivityDetailsScreen), findsOneWidget);
}

/// Closing the add-data sheet on a step (a drag down on its header: the step
/// has no close button) asks "Stop adding …?"; stopping closes it.
Future<void> stopAddingInSheet(WidgetTester tester) async {
  await dragSheetHeaderDown(tester);
  // The field keeps its blinking cursor under the question: no settling.
  await tester.pumpUntilFound(find.byKey(const Key("sheet_stop_confirm")));
  await tester.tap(find.byKey(const Key("sheet_stop_confirm")));
  await tester.waitUntilDisappeared(find.byKey(const Key("add_data_sheet")));
}

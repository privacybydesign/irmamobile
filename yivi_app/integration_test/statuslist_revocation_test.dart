import "package:flutter_test/flutter_test.dart";
import "package:integration_test/integration_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/refresh_credential_statuses_event.dart";
import "package:yivi_core/src/screens/notifications/widgets/notification_card.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_flow.dart";
import "package:yivi_core/src/widgets/buttons/close_button.dart";
import "package:yivi_core/src/widgets/credential_card/card_attribute_list.dart";
import "package:yivi_core/src/widgets/credential_card/models/credential_card_status.dart";

import "disclosure_session/disclosure_helpers.dart";
import "helpers/eudi_issuance_helpers.dart";
import "helpers/helpers.dart";
import "irma_binding.dart";
import "util.dart";

/// Does a Token Status List revocation reach the user? Covers the card, the
/// notification, the disclosure overview, and the way back after reinstatement.
///
/// Runs against staging. Note that a stale Go bridge drops the refresh event
/// silently, so run `bind_go.sh` after changing anything under irmagobridge.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final irmaBinding = IntegrationTestIrmaBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;

  group("statuslist-revocation", () {
    setUp(() => irmaBinding.setUp());
    tearDown(() => irmaBinding.tearDown());

    testWidgets(
      "revocation-surfaces-on-card-and-notification",
      (tester) =>
          _testRevocationSurfacesOnCardAndNotification(tester, irmaBinding),
    );

    testWidgets(
      "revoked-credential-flagged-in-disclosure",
      (tester) =>
          _testRevokedCredentialFlaggedInDisclosure(tester, irmaBinding),
    );
  });
}

const _credentialName = "Status List Credential (SD-JWT)";
const _issuerName = "Test Issuer";
const _revokedLabel = "Revoked";

/// The "Revoked" validity chip of the open credential detail view.
// The chip is a rich text with an icon in front: match its text.
final _revokedChip = find.descendant(
  of: findCredentialDetail(),
  matching: find.textContaining(_revokedLabel),
);

/// Room for a live status list fetch from staging, round-tripped over the bridge.
const _refreshTimeout = Duration(seconds: 30);

/// How long to keep asking for a sweep until the revocation shows, and how
/// often.
const _revokedTimeout = Duration(seconds: 90);
const _refreshStep = Duration(seconds: 5);

Future<void> _testRevocationSurfacesOnCardAndNotification(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  await pumpAndUnlockApp(tester, irmaBinding.repository);

  final marker = statusListRunMarker();
  await issueStatusListViaOpenID4VCI(tester, irmaBinding, email: marker);

  // Control: issuance succeeding at all already proves the holder-side status
  // check read VALID at the allocated index.
  await _openStatusListCredential(tester);
  expect(
    _revokedChip,
    findsNothing,
    reason: "a freshly issued credential must not be flagged revoked",
  );
  await evaluateCredentialCard(
    tester,
    findCredentialDetail(),
    credentialName: _credentialName,
    issuerName: _issuerName,
    isRevoked: false,
    expectReobtainButton: false,
  );
  // Confirms this is our run's credential. Labels aren't asserted: the staging
  // vct document declares no claim display names.
  expect(
    find.descendant(
      of: find.descendant(
        of: findCredentialDetail(),
        matching: find.byType(CardAttributeList),
      ),
      matching: find.text(marker),
    ),
    findsOneWidget,
  );
  await closeCredentialDetail(tester);

  await setStatusListRevocation(marker, revoke: true);
  _refreshStatuses(irmaBinding);

  await _openStatusListCredential(tester);
  await _pumpUntilRevoked(tester, irmaBinding);
  await evaluateCredentialCard(
    tester,
    findCredentialDetail(),
    credentialName: _credentialName,
    issuerName: _issuerName,
    isRevoked: true,
    style: IrmaCardStyle.danger,
    // OID4VCI credentials carry no IssueURL, so there is nothing to reobtain.
    expectReobtainButton: false,
  );
  await closeCredentialDetail(tester);

  // The notifications tab loads notifications when opened and on
  // pull-to-refresh; nothing pushes into it.
  await tester.tapAndSettle(find.byKey(const Key("nav_button_notifications")));
  await tester.drag(find.byType(RefreshIndicator), const Offset(0, 500));
  await tester.pumpAndSettle();

  final notificationCardsFinder = find.byType(NotificationCard);
  expect(notificationCardsFinder, findsOneWidget);
  await evaluateNotificationCard(
    tester,
    notificationCardsFinder.first,
    title: "Data revoked",
    content: "$_issuerName has revoked this data: $_credentialName",
    read: false,
  );

  // Tapping the notification opens the credential it is about.
  await tester.tapAndSettle(notificationCardsFinder.first);
  expect(findCredentialDetail(), findsOneWidget);
  // Pins the starting state, so the wait for the label to go away below cannot
  // pass on a card that never had it. Shown twice: in the banner and as the
  // validity.
  expect(_revokedChip, findsWidgets);

  await setStatusListRevocation(marker, revoke: false);
  _refreshStatuses(irmaBinding);

  // Wait for the card back *and* unflagged: the detail view draws nothing
  // while the card is missing from the wallet list, which on its own already
  // makes the label vanish, so wait for its attributes as well.
  final cardFinder = findCredentialDetail();
  await tester.pumpUntil(
    () =>
        tester.any(
          find.descendant(
            of: cardFinder,
            matching: find.byType(CardAttributeList),
          ),
        ) &&
        !tester.any(_revokedChip),
    timeout: _refreshTimeout,
  );
  await evaluateCredentialCard(
    tester,
    cardFinder,
    credentialName: _credentialName,
    issuerName: _issuerName,
    isRevoked: false,
    expectReobtainButton: false,
  );
}

/// IRMA parity: a revoked credential is still offered, flagged, for the frontend
/// to decide on — the verifier's own check is the backstop.
Future<void> _testRevokedCredentialFlaggedInDisclosure(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  await pumpAndUnlockApp(tester, irmaBinding.repository);

  final marker = statusListRunMarker();
  await issueStatusListViaOpenID4VCI(tester, irmaBinding, email: marker);
  await setStatusListRevocation(marker, revoke: true);

  // Required: the disclosure-time check reads only the cache, which issuance
  // warmed with the still-valid token.
  _refreshStatuses(irmaBinding);
  await _awaitRevokedInCredentialList(tester, irmaBinding);

  final dcql = {
    "credentials": [
      {
        "id": "statuslist-cred",
        "format": "dc+sd-jwt",
        "meta": {
          "vct_values": [veramoStatusListCredentialVct],
        },
        "claims": [
          {
            "path": ["email"],
          },
        ],
      },
    ],
  };

  final sessionUrl = await startVeramoVPSession(dcql);
  irmaBinding.repository.startTestSessionFromUrl(sessionUrl);
  await tester.pumpUntilFound(find.byType(DisclosureFlow, skipOffstage: false));

  // The revoked instance is still offered, flagged: irmago marks it
  // unusable, so it is on the add step, said to be revoked (2.10).
  expect(find.byKey(const Key("add_step")), findsOneWidget);
  expect(
    find.descendant(
      of: findEmptySpot(0),
      matching: find.textContaining("Revoked"),
    ),
    findsOneWidget,
  );

  // Leave no session behind for the next test.
  await tester.tapAndSettle(find.byType(YiviCloseButton));
  await tester.tapAndSettle(find.text("Yes"));
}

/// Drives the sweep directly, so the test does not depend on the app's own
/// resume/periodic triggers.
void _refreshStatuses(IntegrationTestIrmaBinding irmaBinding) =>
    irmaBinding.repository.bridgedDispatch(RefreshCredentialStatusesEvent());

Future<void> _openStatusListCredential(WidgetTester tester) async {
  await tester.tapAndSettle(find.byKey(const Key("nav_button_data")));
  await navigateToCredentialDetailsPage(tester, veramoStatusListCredentialVct);
}

/// Waits until the refresh has landed, so the session starts against a wallet
/// that already knows about the revocation.
Future<void> _awaitRevokedInCredentialList(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  await _openStatusListCredential(tester);
  await _pumpUntilRevoked(tester, irmaBinding);
  await closeCredentialDetail(tester);
}

/// Waits for the open detail view to say "Revoked", asking for a fresh
/// status sweep every few seconds meanwhile: staging re-signs its list a
/// moment after the revoke, so one sweep right after it can still read the
/// old list.
Future<void> _pumpUntilRevoked(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  final end = DateTime.now().add(_revokedTimeout);
  while (DateTime.now().isBefore(end)) {
    try {
      await tester.pumpUntilFound(_revokedChip, timeout: _refreshStep);
      return;
    } on TestFailure {
      _refreshStatuses(irmaBinding);
    }
  }
  await tester.pumpUntilFound(_revokedChip, timeout: _refreshStep);
}

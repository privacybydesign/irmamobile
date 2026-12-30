import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/notification.dart";
import "package:yivi_core/src/screens/notifications/notifications_tab.dart";
import "package:yivi_core/src/screens/notifications/widgets/no_notifications.dart";
import "package:yivi_core/src/screens/notifications/widgets/notification_card.dart";
import "package:yivi_core/src/widgets/bars/title_scroll_edge.dart";
import "package:yivi_core/src/widgets/feedback/spinner.dart";
import "package:yivi_core/src/widgets/surfaces/party_avatar.dart";
import "package:yivi_core/src/widgets/surfaces/party_row.dart";

import "helpers/credential_factory.dart";
import "support/onboarding_v2_harness.dart";

Credential _revoked(String hash) {
  final c = testCredential(type: "irma-demo.test.card", hash: hash);
  return Credential(
    credentialId: c.credentialId,
    hash: c.hash,
    name: c.name,
    issuer: c.issuer,
    credentialInstanceIds: c.credentialInstanceIds,
    batchInstanceCountsRemaining: c.batchInstanceCountsRemaining,
    attributes: c.attributes,
    revoked: true,
    revocationSupported: true,
    issueUrl: null,
  );
}

void main() {
  late RecordingBridge bridge;
  late IrmaRepository repo;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel("irma.app/irma_mobile_bridge"),
          (_) async => null,
        );
    bridge = RecordingBridge();
    repo = IrmaRepository(
      client: bridge,
      preferences: await freshPreferences(),
    );
  });
  tearDown(() => repo.close());

  testWidgets("unread notifications are under New, read ones under Earlier, "
      "and each row says what is going on", (tester) async {
    final soon = testCredential(
      type: "irma-demo.test.soon",
      hash: "soon",
      name: "Passport",
      expiryDate:
          DateTime.now().add(const Duration(days: 3)).millisecondsSinceEpoch ~/
          1000,
    );
    final revoked = _revoked("rev");
    bridge.deliver(CredentialsEvent(credentials: [soon, revoked]));
    bridge.deliver(
      NotificationsEvent(
        notifications: [
          testNotification(soon, kind: NotificationKind.expiringSoon),
          testNotification(revoked, kind: NotificationKind.revoked, read: true),
        ],
      ),
    );
    await pumpHome(tester, repo: repo, home: NotificationsTab());
    for (var i = 0; i < 20; i++) {
      await settle(tester);
      if (find.byType(NotificationCard).evaluate().length == 2) break;
    }

    final newTop = tester.getTopLeft(find.text("New")).dy;
    final earlierTop = tester.getTopLeft(find.text("Earlier")).dy;
    final soonTop = tester.getTopLeft(find.text("Expires in 3 days")).dy;
    final revokedTop = tester
        .getTopLeft(find.text("Revoked by ${revoked.issuer.name}"))
        .dy;
    expect(newTop < soonTop, isTrue);
    expect(soonTop < earlierTop, isTrue);
    expect(earlierTop < revokedTop, isTrue);
    // The test's window is wider than high, a phone held sideways: the
    // title in the narrow bar over the list, no large title.
    expect(
      find.descendant(
        of: find.byType(ColumnTitleBar),
        matching: find.text("Notifications"),
      ),
      findsOneWidget,
    );
  });

  testWidgets("on a tablet the narrow bar with the title is over the list, "
      "not over the pane", (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1180, 820);
    addTearDown(tester.view.reset);
    final soon = testCredential(
      type: "irma-demo.test.soon",
      hash: "soon",
      name: "Passport",
      expiryDate:
          DateTime.now().add(const Duration(days: 3)).millisecondsSinceEpoch ~/
          1000,
    );
    bridge.deliver(CredentialsEvent(credentials: [soon]));
    bridge.deliver(
      NotificationsEvent(
        notifications: [
          testNotification(soon, kind: NotificationKind.expiringSoon),
        ],
      ),
    );
    await pumpHome(tester, repo: repo, home: NotificationsTab());
    for (var i = 0; i < 20; i++) {
      await settle(tester);
      if (find.byType(NotificationCard).evaluate().isNotEmpty) break;
    }
    // As on a phone held sideways: no large title.
    expect(find.byType(ColumnTitleBar), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ColumnTitleBar),
        matching: find.text("Notifications"),
      ),
      findsOneWidget,
    );
    final edge = tester.getRect(find.byType(TitleScrollEdge));
    // The list column: 400 wide sideways.
    expect(edge.width, 400);
  });

  testWidgets("a card that is gone: its issuer's pale avatar, with the "
      "issuer's initial", (tester) async {
    final gone = _revoked("gone");
    bridge.deliver(CredentialsEvent(credentials: const []));
    bridge.deliver(
      NotificationsEvent(
        notifications: [testNotification(gone, kind: NotificationKind.revoked)],
      ),
    );
    await pumpHome(tester, repo: repo, home: NotificationsTab());
    for (var i = 0; i < 20; i++) {
      await settle(tester);
      if (find.byType(NotificationCard).evaluate().isNotEmpty) break;
    }
    final finder = find.descendant(
      of: find.byType(NotificationCard),
      matching: find.byType(PartyAvatar),
    );
    final avatar = tester.widget<PartyAvatar>(finder);
    expect(avatar.name, gone.issuer.name);
    expect(avatar.image, gone.image);
    expect(avatar.pale, isTrue);
    expect(tester.getSize(finder), const Size.square(PartyRow.logoSize));
    expect(
      find.descendant(
        of: finder,
        matching: find.text(gone.issuer.name[0].toUpperCase()),
      ),
      findsOneWidget,
    );
  });

  testWidgets("without notifications the tab has no title", (tester) async {
    bridge.deliver(CredentialsEvent(credentials: const []));
    bridge.deliver(NotificationsEvent(notifications: const []));
    await pumpHome(tester, repo: repo, home: NotificationsTab());
    for (var i = 0; i < 20; i++) {
      await settle(tester);
      if (find.byType(NoNotifications).evaluate().isNotEmpty) break;
    }
    expect(find.byType(NoNotifications), findsOneWidget);
    expect(find.byType(TabLargeTitle), findsNothing);
  });

  testWidgets("dismissing a notification removes it without a spinner", (
    tester,
  ) async {
    final cards = [_revoked("a"), _revoked("b")];
    bridge.deliver(CredentialsEvent(credentials: cards));
    bridge.deliver(notificationsFor(cards));
    await pumpHome(tester, repo: repo, home: NotificationsTab());
    for (var i = 0; i < 20; i++) {
      await settle(tester);
      if (find.byType(NotificationCard).evaluate().length == 2) break;
    }
    expect(find.byType(NotificationCard), findsNWidgets(2));

    var spinner = false;
    await tester.fling(
      find.byType(NotificationCard).first,
      const Offset(-600, 0),
      2000,
    );
    // Check after every frame, also the one between the dismiss and the
    // store write finishing.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      spinner |= find.byType(Spinner).evaluate().isNotEmpty;
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      spinner |= find.byType(Spinner).evaluate().isNotEmpty;
    }
    expect(spinner, isFalse, reason: "a spinner was built after dismiss");
    expect(find.byType(NotificationCard), findsOneWidget);
    expect(
      bridge.dispatched.whereType<DismissNotificationEvent>().single.id,
      "n-a",
    );
  });
}

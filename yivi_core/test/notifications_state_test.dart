import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/notification.dart";
import "package:yivi_core/src/providers/irma_repository_provider.dart";
import "package:yivi_core/src/screens/notifications/notifications_provider.dart";

import "helpers/credential_factory.dart";
import "support/onboarding_v2_harness.dart";

Notification _about(
  String hash, {
  NotificationKind kind = NotificationKind.expired,
  bool read = false,
}) => testNotification(
  testCredential(type: "irma-demo.test.card", hash: hash),
  kind: kind,
  read: read,
);

void main() {
  late RecordingBridge bridge;
  late IrmaRepository repo;
  late ProviderContainer container;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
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
    container = ProviderContainer(
      overrides: [irmaRepositoryProvider.overrideWithValue(repo)],
    );
    // Kept alive, as the home screen does.
    container.listen(notificationsProvider, (_, _) {});
    bridge.dispatched.clear();
  });

  tearDown(() async {
    container.dispose();
    await repo.close();
  });

  NotificationsState state() => container.read(notificationsProvider);
  NotificationsLoaded loaded() => state() as NotificationsLoaded;
  NotificationsNotifier notifier() =>
      container.read(notificationsProvider.notifier);

  /// The list as irmago sends it; waits until the app has it.
  Future<void> send(List<Notification> notifications) async {
    bridge.deliver(NotificationsEvent(notifications: notifications));
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }

  List<T> sent<T>() => bridge.dispatched.whereType<T>().toList();

  test("loading until irmago sends the first list", () async {
    expect(state(), isA<NotificationsLoading>());
    await send([]);
    expect(loaded().notifications, isEmpty);
    expect(loaded().hasUnread, isFalse);
  });

  test("shows the list as irmago sends it, in its order", () async {
    await send([
      _about("a", kind: NotificationKind.revoked),
      _about("b", read: true),
      _about("c", kind: NotificationKind.expiringSoon),
    ]);
    expect(loaded().notifications.map((n) => n.credentialHash), [
      "a",
      "b",
      "c",
    ]);
    expect(loaded().unreadCount, 2);
    expect(loaded().hasUnread, isTrue);
  });

  test("before the first list, reading and dismissing do nothing", () {
    notifier().markAllRead();
    notifier().markRead("n-a");
    notifier().dismiss("n-a");
    expect(state(), isA<NotificationsLoading>());
    expect(bridge.dispatched, isEmpty);
  });

  test("marking read shows at once and tells irmago", () async {
    await send([_about("a"), _about("b")]);

    notifier().markRead("n-a");
    // No wait: the dot goes in the same frame.
    expect(loaded().notifications.map((n) => n.read), [true, false]);
    expect(loaded().unreadCount, 1);
    expect(sent<MarkNotificationsReadEvent>().single.ids, ["n-a"]);

    notifier().markRead("n-a");
    notifier().markRead("unknown");
    expect(
      sent<MarkNotificationsReadEvent>(),
      hasLength(1),
      reason: "nothing changed, so nothing is sent",
    );
  });

  test("marking all read sends the unread ones, once", () async {
    await send([_about("a"), _about("b", read: true), _about("c")]);

    notifier().markAllRead();
    expect(loaded().hasUnread, isFalse);
    expect(sent<MarkNotificationsReadEvent>().single.ids, ["n-a", "n-c"]);

    notifier().markAllRead();
    expect(sent<MarkNotificationsReadEvent>(), hasLength(1));
  });

  test("dismissing removes at once and tells irmago", () async {
    await send([_about("a"), _about("b")]);

    notifier().dismiss("n-a");
    expect(loaded().notifications.map((n) => n.credentialHash), ["b"]);
    expect(sent<DismissNotificationEvent>().single.id, "n-a");

    notifier().dismiss("n-a");
    expect(sent<DismissNotificationEvent>(), hasLength(1));
  });

  test("never shows loading again after the first list", () async {
    final seen = <NotificationsState>[];
    container.listen(notificationsProvider, (_, s) => seen.add(s));
    await send([_about("a"), _about("b")]);
    notifier().markRead("n-a");
    notifier().dismiss("n-b");
    await send([_about("a", read: true)]);
    expect(seen.whereType<NotificationsLoading>(), isEmpty);
  });

  test("the list irmago sends next takes the place of the one shown", () async {
    await send([_about("a"), _about("b")]);
    notifier().dismiss("n-a");
    notifier().markRead("n-b");

    // irmago's answer: a is gone, b is read, and a card expired meanwhile.
    await send([_about("c"), _about("b", read: true)]);
    expect(loaded().notifications.map((n) => n.credentialHash), ["c", "b"]);
    expect(loaded().unreadCount, 1);
  });

  test("returning to the app is told to irmago", () {
    repo.appResumed();
    expect(sent<AppResumedEvent>(), hasLength(1));
    expect(sent<AppResumedEvent>().single.wireName, "AppResumedEvent");
  });

  group("what irmago sends", () {
    Map<String, dynamic> wire(String kind, {Map<String, dynamic>? image}) => {
      "id": "0b0e6c1e-0000-4000-8000-000000000001",
      "kind": kind,
      "occurred_at": 1782820800,
      "read": true,
      "credential": {
        "credential_id": "pbdf.sidn-pbdf.email",
        "hash": "h1",
        "name": "E-mail address",
        "issuer_name": "SIDN",
        "image": ?image,
      },
    };

    test("is read into a notification", () {
      final event = NotificationsEvent.fromJson({
        "notifications": [
          wire(
            "credential_expiring_soon",
            image: {"base64": "aGk=", "mime_type": "image/png"},
          ),
        ],
      });
      final n = event.notifications.single;
      expect(n.id, "0b0e6c1e-0000-4000-8000-000000000001");
      expect(n.kind, NotificationKind.expiringSoon);
      expect(n.read, isTrue);
      expect(
        n.timestamp,
        DateTime.fromMillisecondsSinceEpoch(1782820800 * 1000),
      );
      expect(n.credentialHash, "h1");
      expect(n.credentialTypeId, "pbdf.sidn-pbdf.email");
      expect(n.credentialName, "E-mail address");
      expect(n.issuerName, "SIDN");
      expect(n.logoImage?.mimeType, "image/png");
      expect(n.titleKey, "notifications.credential_status.expiring_soon.title");
      expect(
        n.messageKey,
        "notifications.credential_status.expiring_soon.message",
      );
    });

    test("each kind has its words", () {
      for (final (kind, key) in [
        ("credential_revoked", "revoked"),
        ("credential_expired", "expired"),
        ("credential_expiring_soon", "expiring_soon"),
      ]) {
        final n = Notification.fromJson(wire(kind))!;
        expect(n.titleKey, "notifications.credential_status.$key.title");
        expect(n.logoImage, isNull);
      }
    });

    test("a kind the app does not know is left out", () {
      final event = NotificationsEvent.fromJson({
        "notifications": [wire("something_newer"), wire("credential_revoked")],
      });
      expect(event.notifications.single.kind, NotificationKind.revoked);
    });

    test("what the app sends back", () {
      expect(MarkNotificationsReadEvent(ids: ["a", "b"]).toJson(), {
        "ids": ["a", "b"],
      });
      expect(
        MarkNotificationsReadEvent(ids: []).wireName,
        "MarkNotificationsReadEvent",
      );
      expect(DismissNotificationEvent(id: "a").toJson(), {"id": "a"});
      expect(
        DismissNotificationEvent(id: "a").wireName,
        "DismissNotificationEvent",
      );
    });
  });
}

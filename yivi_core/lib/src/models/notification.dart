import "credential.dart";
import "event.dart";

/// What a notification is about. The words for each kind are in the locale
/// files, under `notifications.credential_status`.
enum NotificationKind {
  revoked("credential_revoked", "revoked"),
  expired("credential_expired", "expired"),
  expiringSoon("credential_expiring_soon", "expiring_soon");

  const NotificationKind(this.wireName, this._localeKey);

  /// The name irmago gives the kind.
  final String wireName;
  final String _localeKey;

  static NotificationKind? fromWire(String name) {
    for (final kind in values) {
      if (kind.wireName == name) return kind;
    }
    return null;
  }
}

/// Something the Notifications tab shows: a card that was revoked, has
/// expired or expires soon. irmago keeps them and sends the whole list when
/// it changes; the card's name, issuer and logo are those of the card as it
/// is in the wallet now.
class Notification {
  final String id;
  final NotificationKind kind;
  final bool read;

  /// When it happened: for an expiry the moment the card crossed the line,
  /// for a revocation the moment the wallet found out.
  final DateTime timestamp;

  final String credentialHash;

  /// The card's type, which a tap opens when the card itself is gone.
  final String credentialTypeId;
  final String credentialName;
  final String issuerName;
  final LogoImage? logoImage;

  const Notification({
    required this.id,
    required this.kind,
    required this.read,
    required this.timestamp,
    required this.credentialHash,
    required this.credentialTypeId,
    required this.credentialName,
    required this.issuerName,
    this.logoImage,
  });

  /// Null for a kind this version of the app has no words for.
  static Notification? fromJson(Map<String, dynamic> json) {
    final kind = NotificationKind.fromWire(json["kind"] as String);
    if (kind == null) return null;
    final card = json["credential"] as Map<String, dynamic>;
    final image = card["image"] as Map<String, dynamic>?;
    return Notification(
      id: json["id"] as String,
      kind: kind,
      read: json["read"] as bool,
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        (json["occurred_at"] as int) * 1000,
      ),
      credentialHash: card["hash"] as String,
      credentialTypeId: card["credential_id"] as String,
      credentialName: card["name"] as String,
      issuerName: card["issuer_name"] as String,
      logoImage: image == null ? null : LogoImage.fromJson(image),
    );
  }

  /// Translation keys of its title and message.
  String get titleKey =>
      "notifications.credential_status.${kind._localeKey}.title";
  String get messageKey =>
      "notifications.credential_status.${kind._localeKey}.message";

  /// This notification, read.
  Notification asRead() => read
      ? this
      : Notification(
          id: id,
          kind: kind,
          read: true,
          timestamp: timestamp,
          credentialHash: credentialHash,
          credentialTypeId: credentialTypeId,
          credentialName: credentialName,
          issuerName: issuerName,
          logoImage: logoImage,
        );
}

/// The notifications to show, in full and newest first. irmago sends it at
/// the start and whenever the list changed.
class NotificationsEvent extends Event {
  final List<Notification> notifications;

  NotificationsEvent({required this.notifications});

  factory NotificationsEvent.fromJson(Map<String, dynamic> json) =>
      NotificationsEvent(
        notifications: [
          for (final entry in json["notifications"] as List<dynamic>? ?? [])
            ?Notification.fromJson(entry as Map<String, dynamic>),
        ],
      );
}

/// The user has seen these notifications.
class MarkNotificationsReadEvent extends Event implements BridgeEvent {
  @override
  String get wireName => "MarkNotificationsReadEvent";

  final List<String> ids;

  MarkNotificationsReadEvent({required this.ids});

  @override
  Map<String, dynamic> toJson() => {"ids": ids};
}

/// The user swiped this notification away.
class DismissNotificationEvent extends Event implements BridgeEvent {
  @override
  String get wireName => "DismissNotificationEvent";

  final String id;

  DismissNotificationEvent({required this.id});

  @override
  Map<String, dynamic> toJson() => {"id": id};
}

/// The app is in the foreground again. Time passed while nothing ran, so
/// irmago looks whether a card became expiring soon or expired meanwhile.
class AppResumedEvent extends Event implements BridgeEvent {
  @override
  String get wireName => "AppResumedEvent";

  @override
  Map<String, dynamic> toJson() => {};
}

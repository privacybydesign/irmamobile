import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/log_entry.dart";
import "package:yivi_core/src/models/notification.dart";

/// A string attribute for tests.
Attribute stringAttr(String id, String? value, {String? svgId}) => Attribute(
  claimPath: [id],
  displayName: id,
  value: AttributeValue(type: AttributeType.string, string: value),
  svgId: svgId,
);

/// A yes/no attribute for tests.
Attribute boolAttr(String id, bool value) => Attribute(
  claimPath: [id],
  displayName: id,
  value: AttributeValue(type: AttributeType.boolean, boolValue: value),
);

/// A party for tests, named [name] and with [name] as its id.
TrustedParty testParty(String name, {bool verified = true, String? url}) =>
    TrustedParty(
      id: name,
      name: name,
      url: url,
      parent: null,
      verified: verified,
    );

/// A credential for tests; only [type], [hash] and [attributes] usually matter.
///
/// `expired` and `expiresSoon` follow from [expiryDate] the way irmago
/// decides them: past the date, or within seven days of it.
Credential testCredential({
  required String type,
  required String hash,
  List<Attribute> attributes = const [],
  String name = "Test credential",
  String issuerName = "Test issuer",
  int? issuanceDate,
  int? expiryDate,
  CredentialDisplay? display,
  String? issueUrl,
  bool deprecated = false,
  bool revoked = false,
  Map<CredentialFormat, String>? instanceIds,
  Map<CredentialFormat, int?> instancesLeft = const {},
}) => Credential(
  credentialId: type,
  hash: hash,
  name: name,
  issuer: TrustedParty(
    id: "issuer",
    name: issuerName,
    url: null,
    parent: null,
    verified: true,
  ),
  credentialInstanceIds: instanceIds ?? {CredentialFormat.idemix: hash},
  batchInstanceCountsRemaining: instancesLeft,
  attributes: attributes,
  revoked: revoked,
  revocationSupported: false,
  expired: _untilExpiry(expiryDate)?.isNegative ?? false,
  expiresSoon: switch (_untilExpiry(expiryDate)) {
    final left? => !left.isNegative && left <= const Duration(days: 7),
    null => false,
  },
  issueUrl: issueUrl,
  issuanceDate: issuanceDate,
  expiryDate: expiryDate,
  display: display,
  deprecated: deprecated,
);

/// How long until a card with [expiryDate] (unix seconds) expires; negative
/// once it has. Null for a card that does not expire.
Duration? _untilExpiry(int? expiryDate) => expiryDate == null || expiryDate == 0
    ? null
    : DateTime.fromMillisecondsSinceEpoch(
        expiryDate * 1000,
      ).difference(DateTime.now());

/// A notification about [card], as irmago sends it.
Notification testNotification(
  Credential card, {
  required NotificationKind kind,
  String? id,
  bool read = false,
  DateTime? at,
}) => Notification(
  id: id ?? "n-${card.hash}",
  kind: kind,
  read: read,
  timestamp: at ?? DateTime(2026, 6, 30, 12),
  credentialHash: card.hash,
  credentialTypeId: card.credentialId,
  credentialName: card.name,
  issuerName: card.issuer.name,
  logoImage: card.image,
);

/// The notifications irmago keeps for [cards]: one for each card that is
/// revoked, expired or expires soon, in that order of precedence.
NotificationsEvent notificationsFor(List<Credential> cards) =>
    NotificationsEvent(
      notifications: [
        for (final card in cards)
          if (card.revoked)
            testNotification(card, kind: NotificationKind.revoked)
          else if (card.expired)
            testNotification(card, kind: NotificationKind.expired)
          else if (card.expiresSoon)
            testNotification(card, kind: NotificationKind.expiringSoon),
      ],
    );

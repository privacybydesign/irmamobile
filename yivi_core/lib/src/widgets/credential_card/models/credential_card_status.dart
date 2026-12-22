import "package:collection/collection.dart";

import "../../../models/log_entry.dart";
import "card_expiry_date.dart";

/// How the integration tests expect a card to look: plain, highlighted, or
/// marked as a problem.
enum IrmaCardStyle { normal, highlighted, danger }

/// The expiry/validity state of a credential property (time-based or instance-based).
enum ExpireState { notExpired, almostExpired, expired }

/// Pre-computed display status for a credential card.
///
/// Encapsulates all the expiry, revocation, and instance-count logic
/// so the card widget itself is a pure presentation component.
class CredentialCardStatus {
  final CardExpiryDate? expiryDate;
  final bool revoked;
  final int? instanceCount;
  final ExpireState timeExpireState;
  final ExpireState instanceExpireState;

  /// Whether the credential has any expired state (time or instance based).
  final bool isExpired;

  /// Whether the credential has any warning or error state (expiring soon or expired).
  final bool hasWarning;

  /// Whether the reobtain button should be shown:
  /// true when the credential has a valid issue URL and is expiring, expired, or revoked.
  final bool showReobtain;

  /// Whether the scheme no longer issues this credential type, as irmago
  /// reports it. irmago sends no issue URL for such a type, so it is never
  /// offered to reobtain.
  final bool deprecated;

  const CredentialCardStatus._({
    required this.expiryDate,
    required this.revoked,
    required this.instanceCount,
    required this.timeExpireState,
    required this.instanceExpireState,
    required this.isExpired,
    required this.hasWarning,
    required this.showReobtain,
    required this.deprecated,
  });

  /// [expired] and [expiresSoon] are the card's own flags, as irmago sent
  /// them: the app does not hold the expiry date against the clock itself.
  factory CredentialCardStatus({
    int? expiryDateUnix,
    bool expired = false,
    bool expiresSoon = false,
    required bool revoked,
    required Map<CredentialFormat, int?> batchInstanceCountsRemaining,
    int lowInstanceCountThreshold = 5,
    String? issueUrl,
    bool deprecated = false,
  }) {
    final expiryDate = expiryDateUnix != null
        ? CardExpiryDate.fromUnix(expiryDateUnix)
        : null;

    final instanceCount = batchInstanceCountsRemaining.values.firstWhereOrNull(
      (c) => c != null,
    );

    final timeExpireState = expired
        ? ExpireState.expired
        : expiresSoon
        ? ExpireState.almostExpired
        : ExpireState.notExpired;
    final instanceExpireState = _computeInstanceExpireState(
      instanceCount,
      lowInstanceCountThreshold,
    );

    final isExpired =
        timeExpireState == ExpireState.expired ||
        instanceExpireState == ExpireState.expired;

    final hasWarning =
        timeExpireState != ExpireState.notExpired ||
        instanceExpireState != ExpireState.notExpired;

    final hasValidIssueUrl = issueUrl != null && issueUrl.isNotEmpty;
    final showReobtain =
        !deprecated && hasValidIssueUrl && (hasWarning || revoked);

    return CredentialCardStatus._(
      expiryDate: expiryDate,
      revoked: revoked,
      instanceCount: instanceCount,
      timeExpireState: timeExpireState,
      instanceExpireState: instanceExpireState,
      isExpired: isExpired,
      hasWarning: hasWarning,
      showReobtain: showReobtain,
      deprecated: deprecated,
    );
  }

  static ExpireState _computeInstanceExpireState(
    int? instanceCount,
    int threshold,
  ) {
    if (instanceCount == null) return ExpireState.notExpired;
    if (instanceCount <= 0) return ExpireState.expired;
    if (instanceCount <= threshold) return ExpireState.almostExpired;
    return ExpireState.notExpired;
  }
}

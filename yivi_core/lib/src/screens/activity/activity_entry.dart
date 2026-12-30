import "package:collection/collection.dart";
import "package:material_ui/material_ui.dart";

import "../../models/credential.dart";
import "../../models/log_entry.dart";
import "../../theme/yivi_palette.dart";
import "../../util/string.dart";

/// What happened in a log entry.
enum ActivityKind {
  shared(
    labelKey: "activity.kind.shared",
    semanticsKey: "activity.data_shared_semantics",
    relationKey: "activity.shared_with",
    icon: Icons.arrow_upward_rounded,
  ),
  received(
    labelKey: "activity.kind.received",
    semanticsKey: "activity.data_received_semantics",
    relationKey: "activity.received_from",
    icon: Icons.arrow_downward_rounded,
  ),
  signed(
    labelKey: "activity.kind.signed",
    semanticsKey: "activity.signed_message_semantics",
    relationKey: "activity.signed_for",
    icon: Icons.edit_rounded,
  ),
  deleted(
    labelKey: "activity.kind.deleted",
    semanticsKey: "activity.data_deleted_semantics",
    relationKey: "activity.deleted_from",
    icon: Icons.delete_outline_rounded,
  );

  /// The short label: on the tags and the detail header ("Shared").
  final String labelKey;
  final String semanticsKey;

  /// "Shared with", above the other party's name.
  final String relationKey;
  final IconData icon;

  /// The badge colour; white icons on it, in both themes. Received is the
  /// one icon green, which follows the theme.
  Color badge(YiviPalette palette) => switch (this) {
    shared => YiviPalette.lightLink,
    received => palette.successInk,
    signed => YiviPalette.lightButtonInk,
    deleted => YiviPalette.lightDanger,
  };

  const ActivityKind({
    required this.labelKey,
    required this.semanticsKey,
    required this.relationKey,
    required this.icon,
  });

  /// The kinds, in the order the app lists them.
  static const ordered = [received, shared, signed, deleted];

  static ActivityKind of(LogType type) => switch (type) {
    LogType.disclosure => shared,
    LogType.issuance => received,
    LogType.removal => deleted,
    LogType.signature => signed,
  };

  /// The log type of this kind ([of] the other way).
  LogType get logType => switch (this) {
    shared => LogType.disclosure,
    received => LogType.issuance,
    signed => LogType.signature,
    deleted => LogType.removal,
  };
}

/// Why a card is in a log entry; each role is one section of the details.
enum ActivityRole {
  received("activity.section.received"),
  shared("activity.section.shared"),

  /// Shared with an issuer before it issued.
  sharedToReceive("activity.section.shared_to_receive"),
  signedWith("activity.section.signed_with"),
  deleted("activity.section.deleted");

  final String titleKey;

  const ActivityRole(this.titleKey);
}

/// The other party of a log entry.
class ActivityParty {
  final String name;
  final LogoImage? logo;

  /// The logo as a file, when irmago has one on disk instead.
  final String? logoPath;
  final bool verified;

  /// The host of the party's website, when the log has one.
  final String? host;

  /// The party as the log kept it, for its page; null when the log has no
  /// party (a deletion, or an issuance without its issuer).
  final TrustedParty? trusted;

  const ActivityParty({
    required this.name,
    this.logo,
    this.logoPath,
    this.verified = false,
    this.host,
    this.trusted,
  });

  factory ActivityParty.of(TrustedParty party) => ActivityParty(
    name: party.name.replaceBreakingHyphens(),
    logo: party.image,
    logoPath: party.imagePath,
    verified: party.verified,
    host: hostOfUrl(party.url),
    trusted: party,
  );
}

/// One card in a log entry, with what to draw it as.
class ActivityEntryCard {
  final LogCredential credential;
  final ActivityRole role;

  /// The card art: a wallet card of the same type (which has the issuer's
  /// colours), or one built from the log.
  final Credential art;

  const ActivityEntryCard({
    required this.credential,
    required this.role,
    required this.art,
  });

  bool get deleted => role == ActivityRole.deleted;

  /// Only the shared values are in the log (a disclosure or signature).
  bool get disclosure => role != ActivityRole.received && !deleted;

  /// The card as its picture shows it in the entry's details: for a
  /// disclosure the values that went along, as the log kept them, on the
  /// card's own design; the rest of the card is [hidden].
  Credential get picture {
    if (!disclosure) return art;
    final shared = {
      for (final a in credential.attributes) Attribute.pathKey(a.claimPath): a,
    };
    final own = {
      for (final a in art.attributes) Attribute.pathKey(a.claimPath),
    };
    return art.withAttributes([
      for (final a in art.attributes)
        shared[Attribute.pathKey(a.claimPath)] ?? a,
      for (final a in credential.attributes)
        if (!own.contains(Attribute.pathKey(a.claimPath))) a,
    ]);
  }

  /// The values of [picture] that were not shared ([Attribute.pathKey]s):
  /// drawn as a smear, never read.
  Set<String> get hidden {
    if (!disclosure) return const {};
    final shared = {
      for (final a in credential.attributes) Attribute.pathKey(a.claimPath),
    };
    return {
      for (final a in art.attributes)
        if (!shared.contains(Attribute.pathKey(a.claimPath)))
          Attribute.pathKey(a.claimPath),
    };
  }
}

class ActivityEntrySection {
  final ActivityRole role;
  final List<ActivityEntryCard> cards;

  const ActivityEntrySection(this.role, this.cards);
}

/// A log entry as the activity tab shows it: who, what happened, when, and
/// its cards in sections.
class ActivityEntry {
  final LogInfo log;
  final ActivityKind kind;
  final ActivityParty party;
  final List<ActivityEntrySection> sections;
  final String? message;

  const ActivityEntry._({
    required this.log,
    required this.kind,
    required this.party,
    required this.sections,
    this.message,
  });

  DateTime get localTime => log.time.toLocal();

  /// All cards, in the order of the sections: the order of the stack in a
  /// row and of the tiles in the details.
  List<ActivityEntryCard> get cards => [for (final s in sections) ...s.cards];

  /// Identifies the entry across reloads of the log.
  String get key => logKey(log);

  factory ActivityEntry.fromLog(
    LogInfo log, {
    List<Credential> wallet = const [],
  }) {
    ActivityEntryCard card(LogCredential c, ActivityRole role) =>
        ActivityEntryCard(credential: c, role: role, art: artFor(c, wallet));
    List<ActivityEntrySection> sections(
      List<(ActivityRole, List<LogCredential>)> parts,
    ) => [
      for (final (role, credentials) in parts)
        if (credentials.isNotEmpty)
          ActivityEntrySection(role, [
            for (final c in credentials) card(c, role),
          ]),
    ];

    final kind = ActivityKind.of(log.type);
    switch (log.type) {
      case LogType.issuance:
        final issuance = log.issuanceLog!;
        return ActivityEntry._(
          log: log,
          kind: kind,
          // Who gave the cards, as the offer said when they were added:
          // the first card's issuer (from the credential scheme), not the
          // party that ran the session.
          party: switch (issuance.credentials.firstOrNull?.issuer) {
            final issuer? when issuer.name.isNotEmpty => ActivityParty.of(
              issuer,
            ),
            _ => _partyOr(issuance.issuer, issuance.credentials),
          },
          sections: sections([
            (ActivityRole.received, issuance.credentials),
            (ActivityRole.sharedToReceive, issuance.disclosedCredentials),
          ]),
        );
      case LogType.disclosure:
        final disclosure = log.disclosureLog!;
        return ActivityEntry._(
          log: log,
          kind: kind,
          party: _partyOr(disclosure.verifier, disclosure.credentials),
          sections: sections([(ActivityRole.shared, disclosure.credentials)]),
        );
      case LogType.signature:
        final signature = log.signedMessageLog!;
        return ActivityEntry._(
          log: log,
          kind: kind,
          party: _partyOr(signature.verifier, signature.credentials),
          sections: sections([
            (ActivityRole.signedWith, signature.credentials),
          ]),
          message: signature.message,
        );
      case LogType.removal:
        final removed = log.removalLog?.credentials ?? const <LogCredential>[];
        // No party in a removal: the issuer of the deleted data, with the
        // card's logo, never marked as verified.
        final first = removed.firstOrNull;
        return ActivityEntry._(
          log: log,
          kind: kind,
          party: ActivityParty(
            name: (first?.issuer.name ?? "").replaceBreakingHyphens(),
            logo: first?.image,
          ),
          sections: sections([(ActivityRole.deleted, removed)]),
        );
    }
  }

  /// The party, or else the issuer of the first card (an issuance whose
  /// issuer is not in the log).
  static ActivityParty _partyOr(
    TrustedParty? party,
    List<LogCredential> credentials,
  ) {
    if (party != null && party.name.isNotEmpty) {
      return ActivityParty.of(party);
    }
    final first = credentials.firstOrNull;
    return ActivityParty(
      name: (first?.issuer.name ?? "").replaceBreakingHyphens(),
      logo: party?.image ?? first?.issuer.image,
    );
  }

  /// What to draw a logged card as: the card in the wallet of the same type,
  /// else one made from what the log kept.
  static Credential artFor(LogCredential credential, List<Credential> wallet) =>
      // The card itself when it is still in the app, else one of its type.
      wallet.firstWhereOrNull(
        (c) => credential.hash.isNotEmpty && c.hash == credential.hash,
      ) ??
      wallet.firstWhereOrNull(
        (c) => c.credentialId == credential.credentialId,
      ) ??
      Credential(
        credentialId: credential.credentialId,
        hash: credential.credentialId,
        name: credential.name,
        issuer: credential.issuer,
        image: credential.image,
        credentialInstanceIds: const {},
        batchInstanceCountsRemaining: const {},
        attributes: credential.attributes,
        revoked: credential.revoked,
        revocationSupported: credential.revocationSupported,
        issueUrl: credential.issueUrl,
        issuanceDate: credential.issuanceDate,
        expiryDate: credential.expiryDate,
      );
}

/// Identifies [log] across reloads of the log: its id, or for an entry
/// without one, its type and time.
String logKey(LogInfo log) => log.id.isNotEmpty
    ? log.id
    : "${log.type.name}-${log.time.microsecondsSinceEpoch}";

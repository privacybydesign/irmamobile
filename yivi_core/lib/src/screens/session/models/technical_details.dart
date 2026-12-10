import "../../../models/credential.dart";
import "../../../models/log_entry.dart" show CredentialFormat, LogCredential;
import "../../../models/protocol.dart";
import "../../../models/session_state.dart";

/// One line of the technical details: a label and its value. Identifiers
/// are [mono]spaced.
class TechRow {
  final String label;
  final String value;
  final bool mono;

  const TechRow(this.label, this.value, {this.mono = false});
}

class TechGroup {
  final String title;
  final List<TechRow> rows;

  const TechGroup(this.title, this.rows);
}

typedef Translate = String Function(String key, [Map<String, String>? params]);

/// The technical details of a request, for the curious: who asks (its
/// identifier and where the trust in it comes from), how the data travels
/// (protocol, session, response) and what they get (each card's format and
/// issuer). A value irmago does not send leaves its row out; no row is ever
/// empty. Never contains personal values: only identifiers and formats.
List<TechGroup> technicalDetailsOf(
  SessionState session,
  List<SelectableCredentialInstance> shared,
  Translate t,
) {
  final party = session.requestor;
  return [
    TechGroup(t("share.tech.group.who"), _partyRows(party, t)),
    TechGroup(t("share.tech.group.how"), _howRows(session, t)),
    if (shared.isNotEmpty)
      TechGroup(t("share.tech.group.what"), [
        for (final c in shared)
          TechRow(
            c.name,
            t("share.tech.card", {
              "format": _format(c.format, t),
              "issuer": c.issuer.name,
            }),
          ),
      ]),
  ];
}

/// The technical details of an issuance, from the page that asks whether
/// to add the [cards]: who issues them (as [technicalDetailsOf] says who
/// asks), how they come (protocol, session) and each card's format.
List<TechGroup> issuanceTechnicalDetailsOf(
  SessionState session,
  List<Credential> cards,
  Translate t,
) {
  final issuer = cards.firstOrNull?.issuer ?? session.requestor;
  final fallback = session.knownProtocol == Protocol.irma
      ? CredentialFormat.idemix
      : null;
  return [
    TechGroup(t("issuance.tech.group.who"), _partyRows(issuer, t)),
    TechGroup(t("issuance.tech.group.how"), _howRows(session, t)),
    if (cards.isNotEmpty)
      TechGroup(t("issuance.tech.group.what"), [
        for (final c in cards)
          TechRow(
            c.name,
            t("share.tech.card", {
              "format": _format(
                c.credentialInstanceIds.keys.firstOrNull ?? fallback,
                t,
              ),
              "issuer": c.issuer.name,
            }),
          ),
      ]),
  ];
}

/// The technical details of a past request, from what its log entry
/// keeps: who asked (or gave, when [received]), the protocol, and each
/// card's format and issuer. The log keeps no session or response mode, so
/// those rows are left out, as is a card whose format the log lacks.
List<TechGroup> loggedTechnicalDetailsOf({
  required TrustedParty party,
  required Protocol protocol,
  required List<LogCredential> cards,
  required bool received,
  required Translate t,
}) {
  final words = received ? "activity.tech.received" : "activity.tech.shared";
  final what = [
    for (final c in cards)
      if (c.formats.firstOrNull case final format?)
        TechRow(
          c.name,
          t("share.tech.card", {
            "format": _format(format, t),
            "issuer": c.issuer.name,
          }),
        ),
  ];
  return [
    TechGroup(t("$words.who"), _partyRows(party, t)),
    TechGroup(t("$words.how"), [
      TechRow(t("share.tech.row.protocol"), _protocol(protocol, t)),
    ]),
    if (what.isNotEmpty) TechGroup(t("$words.what"), what),
  ];
}

/// Who a party is and where the trust in it comes from.
List<TechRow> _partyRows(TrustedParty party, Translate t) {
  final evidence = party.evidence;
  final certificate = evidence?.certificate;

  final level = switch (party.trustLevel) {
    TrustLevel.high => t("share.tech.level.high"),
    TrustLevel.medium => t("share.tech.level.medium"),
    TrustLevel.low => t("share.tech.level.low"),
    null =>
      party.verified
          ? t("share.tech.level.verified")
          : t("share.tech.level.not_verified"),
    // Not evaluated, or a rung this app does not know.
    TrustLevel.unevaluated ||
    TrustLevel.unrecognised => t("share.tech.level.unevaluated"),
  };
  final source = switch (party.trustSource) {
    TrustSource.yiviScheme => t("share.tech.source.yivi_scheme"),
    TrustSource.yiviTrustList => t("share.tech.source.yivi_trust_list"),
    TrustSource.euTrustedList => t("share.tech.source.eu_trusted_list"),
    TrustSource.other => party.trustAnchor,
    null => null,
  };
  final notAfter = certificate?.notAfter;

  return [
    TechRow(t("share.tech.row.name"), party.name),
    if (party.id.isNotEmpty)
      TechRow(t("share.tech.row.identifier"), party.id, mono: true),
    TechRow(t("share.tech.row.trust_level"), level),
    if (source != null && source.isNotEmpty)
      TechRow(t("share.tech.row.trust_source"), source),
    if (party.trustAnchor case final anchor?
        when anchor.isNotEmpty && party.trustSource != TrustSource.other)
      TechRow(t("share.tech.row.trust_anchor"), anchor),
    if (evidence?.registrationId case final id? when id.isNotEmpty)
      TechRow(t("share.tech.row.registration"), id, mono: true),
    if (certificate != null) ...[
      TechRow(
        t("share.tech.row.cert_subject"),
        certificate.subject,
        mono: true,
      ),
      TechRow(t("share.tech.row.cert_issuer"), certificate.issuer),
      if (notAfter != null)
        TechRow(t("share.tech.row.cert_valid"), _date(notAfter)),
    ],
  ];
}

/// How the data travels: protocol, session, response.
List<TechRow> _howRows(SessionState session, Translate t) => [
  TechRow(t("share.tech.row.protocol"), switch (session.knownProtocol) {
    final known? => _protocol(known, t),
    null => session.protocol,
  }),
  TechRow(
    t("share.tech.row.session"),
    t("share.tech.session.${session.type.name}"),
  ),
  if (session.responseMode case final mode? when mode.isNotEmpty)
    TechRow(t("share.tech.row.response"), mode, mono: true),
];

String _protocol(Protocol protocol, Translate t) => switch (protocol) {
  Protocol.irma => t("share.tech.protocol.irma"),
  Protocol.openid4vp => t("share.tech.protocol.openid4vp"),
  Protocol.openid4vci => t("share.tech.protocol.openid4vci"),
};

/// All details as plain text, for "Copy all details".
String technicalDetailsText(List<TechGroup> groups) => [
  for (final g in groups) ...[
    g.title,
    for (final r in g.rows) "${r.label}: ${r.value}",
    "",
  ],
].join("\n").trimRight();

String _format(CredentialFormat? format, Translate t) => switch (format) {
  CredentialFormat.idemix => t("share.tech.format.idemix"),
  CredentialFormat.sdjwtvc => t("share.tech.format.sdjwtvc"),
  CredentialFormat.sdjwtVcdm => t("share.tech.format.sdjwt_vcdm"),
  CredentialFormat.msoMdoc => t("share.tech.format.mdoc"),
  null => t("share.tech.format.unknown"),
};

/// ISO date (yyyy-mm-dd, UTC) of [seconds] since the epoch: technical
/// details are read by people who expect it.
String _date(int seconds) {
  final d = DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
  String two(int n) => n.toString().padLeft(2, "0");
  return "${d.year}-${two(d.month)}-${two(d.day)}";
}

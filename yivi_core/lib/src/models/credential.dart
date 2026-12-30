import "dart:convert";

import "package:json_annotation/json_annotation.dart";

import "../util/date_formatter.dart";
import "../util/string.dart";
import "event.dart";
import "log_entry.dart";

part "credential.g.dart";

@JsonSerializable(createToJson: false, fieldRename: .snake)
class CredentialsEvent extends Event {
  final List<Credential> credentials;

  /// Credentials the wallet has stored but cannot render (e.g. an IRMA
  /// credential whose scheme is gone). Kept separate from [credentials] so one
  /// bad credential never blanks the overview; each carries the hash(es) needed
  /// to delete it.
  final List<ProblematicCredential> problematic;

  CredentialsEvent({required this.credentials, this.problematic = const []});

  factory CredentialsEvent.fromJson(Map<String, dynamic> json) =>
      _$CredentialsEventFromJson(json);
}

/// A credential the wallet stored but cannot load into a full [Credential].
/// Mirrors irmago's `clientmodels.ProblematicCredential`.
@JsonSerializable(fieldRename: .snake)
class ProblematicCredential {
  /// Maps each format this instance exists in to its storage hash, so it can be
  /// deleted with a [DeleteCredentialEvent] without resolving its metadata.
  final Map<CredentialFormat, String> credentialInstanceIds;

  /// Why the credential could not be loaded (for display/diagnostics).
  final String reason;

  /// Best-effort credential id (IRMA type id or EUDI vct) if recoverable.
  final String? credentialId;

  ProblematicCredential({
    required this.credentialInstanceIds,
    required this.reason,
    this.credentialId,
  });

  factory ProblematicCredential.fromJson(Map<String, dynamic> json) =>
      _$ProblematicCredentialFromJson(json);

  Map<String, dynamic> toJson() => _$ProblematicCredentialToJson(this);
}

/// The credentials the wallet holds, as one snapshot: the ones it can render and
/// the ones it stored but cannot load ([ProblematicCredential]). Both come from
/// a single [CredentialsEvent], so they always travel together.
typedef WalletCredentials = ({
  List<Credential> credentials,
  List<ProblematicCredential> problematic,
});

@JsonEnum(alwaysCreate: true, fieldRename: .snake)
enum AttributeType { string, boolean, integer, image, base64Image }

@JsonSerializable(fieldRename: .snake)
class AttributeValue {
  final AttributeType type;
  @JsonKey(name: "int")
  final int? intValue;
  @JsonKey(name: "bool")
  final bool? boolValue;
  final String? string;
  final String? imagePath;
  final String? base64Image;

  /// The type of a [base64Image], recognised by irmago from the image itself,
  /// e.g. "image/png" or "image/svg+xml". Null when irmago did not recognise
  /// it, or is too old to send it.
  final String? mimeType;

  /// The attribute type's display hint from the scheme, e.g. "yesno" or
  /// "currency:EUR". Older irmago versions don't send it, so it may be null
  /// for values that have a hint in the scheme.
  final String? displayHint;

  AttributeValue({
    required this.type,
    this.intValue,
    this.boolValue,
    this.string,
    this.imagePath,
    this.base64Image,
    this.displayHint,
    this.mimeType,
  });

  /// Whether this value has actual data set (not just a type marker).
  bool get hasConcreteValue =>
      intValue != null ||
      boolValue != null ||
      string != null ||
      imagePath != null ||
      base64Image != null;

  factory AttributeValue.fromJson(Map<String, dynamic> json) =>
      _$AttributeValueFromJson(json);

  Map<String, dynamic> toJson() => _$AttributeValueToJson(this);
}

/// Where a camelCase key starts a new word: lower-to-upper (`targetCode`), or
/// the end of an all-caps run (`BRINCode`).
final _wordBoundary = RegExp(r"([a-z0-9])([A-Z])|([A-Z])([A-Z][a-z])");

/// Turns a claim key into a label, for a claim the issuer gave no display
/// name: camelCase and snake_case are split into words, the first word is
/// capitalised and the rest lowercased, and all-caps words such as "ECTS" or
/// "BRIN" are kept as they are. `targetCode` reads "Target code",
/// `institutionBRINCode` "Institution BRIN code".
String readableClaimKey(String key) {
  final words = key
      .replaceAllMapped(
        _wordBoundary,
        (m) => m[1] != null ? "${m[1]} ${m[2]}" : "${m[3]} ${m[4]}",
      )
      .replaceAll("_", " ")
      .split(" ")
      .where((w) => w.isNotEmpty)
      .toList();
  return [
    for (final (i, w) in words.indexed)
      if (w.length > 1 && w == w.toUpperCase())
        w
      else if (i == 0)
        capitalised(w)
      else
        w[0].toLowerCase() + w.substring(1),
  ].join(" ");
}

@JsonSerializable(fieldRename: .snake)
class Attribute {
  final List<dynamic> claimPath;
  final String? displayName;
  final String? description;
  final AttributeValue? value;
  final AttributeValue? requestedValue;

  /// Every value the request allows for this attribute, in request order
  /// (DCQL `values`; one for an IRMA required value). Empty when any value
  /// will do. [requestedValue] is kept next to it.
  @JsonKey(defaultValue: <AttributeValue>[])
  final List<AttributeValue> requestedValues;

  /// Whether the verifier declared it will retain this attribute after the
  /// session. Only mdoc requests can say this: set (true or false) on every
  /// mdoc attribute, null for every other format. Decoded so nothing is lost;
  /// the permission screen does not show it yet.
  final bool? intentToRetain;

  /// The `svg_id` this claim has in the SD-JWT VC type metadata: the name of
  /// the `{{placeholder}}` in the issuer's SVG card template that shows its
  /// value. Null for formats and claims without one.
  final String? svgId;

  Attribute({
    required this.claimPath,
    required this.displayName,
    this.description,
    this.value,
    this.requestedValue,
    this.requestedValues = const [],
    this.intentToRetain,
    this.svgId,
  });

  /// The display name to render in the UI. Falls back to the last non-int
  /// segment of [claimPath], made readable by [readableClaimKey], when the
  /// backend did not supply a display name, so the UI shows the field
  /// identifier instead of an empty label. Int segments (array indices) are
  /// skipped so positions like `["tags", 0]` fall back to "Tags" rather than
  /// "0".
  String get effectiveDisplayName {
    final name = displayName;
    if (name != null && name.isNotEmpty) return name;
    if (claimPath.isEmpty) return name ?? "";
    for (var i = claimPath.length - 1; i >= 0; i--) {
      final seg = claimPath[i];
      if (seg is String) return readableClaimKey(seg);
    }
    return claimPath.join(".");
  }

  /// A string key for a claim path, so paths can be compared and used in
  /// maps. Whole numbers (array indices, which JSON may decode as doubles)
  /// get the same key whether they arrive as int or double.
  static String pathKey(List<dynamic> path) => jsonEncode([
    for (final e in path) e is num && e == e.truncate() ? e.toInt() : e,
  ]);

  factory Attribute.fromJson(Map<String, dynamic> json) =>
      _$AttributeFromJson(json);

  Map<String, dynamic> toJson() => _$AttributeToJson(this);
}

/// The rung of irmago's trust ladder.
enum TrustLevel {
  @JsonValue("high")
  high,
  @JsonValue("medium")
  medium,
  @JsonValue("low")
  low,

  /// Not evaluated: the empty rung of old log rows.
  @JsonValue("")
  unevaluated,

  /// A rung this app does not know. Read with caution: never a claim of
  /// trust the app cannot back.
  @JsonValue("unrecognised")
  unrecognised,
}

/// Where a party's trust comes from.
enum TrustSource {
  @JsonValue("yivi_scheme")
  yiviScheme,
  @JsonValue("yivi_trust_list")
  yiviTrustList,
  @JsonValue("eu_trusted_list")
  euTrustedList,
  @JsonValue("other")
  other,
}

@JsonSerializable(fieldRename: .snake)
class TrustedParty {
  final String id;
  final String name;
  final String? url;
  final String? imagePath;
  final LogoImage? image;
  final TrustedParty? parent;

  /// Whether Yivi vouches for the party, as irmago sent it before the trust
  /// ladder. irmago with the ladder sends [trustLevel] instead, and no
  /// `verified`.
  @JsonKey(defaultValue: false)
  final bool verified;

  /// The rung of irmago's trust ladder. Absent when nothing was evaluated,
  /// or from an irmago without the ladder.
  @JsonKey(unknownEnumValue: TrustLevel.unrecognised)
  final TrustLevel? trustLevel;

  /// Where the trust comes from. Absent when unknown, also for a source
  /// this app does not know.
  @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
  final TrustSource? trustSource;

  /// The display name of the list or authority that vouches, if any.
  final String? trustAnchor;

  /// What the trust rests on, for the technical details.
  final TrustEvidence? evidence;

  TrustedParty({
    required this.id,
    required this.name,
    required this.url,
    required this.parent,
    required this.verified,
    this.imagePath,
    this.image,
    this.trustLevel,
    this.trustSource,
    this.trustAnchor,
    this.evidence,
  });

  factory TrustedParty.fromJson(Map<String, dynamic> json) =>
      _$TrustedPartyFromJson(json);

  Map<String, dynamic> toJson() => _$TrustedPartyToJson(this);
}

/// What a party's trust rests on: its registration in a Yivi scheme, or the
/// certificate it presented. Shown in the technical details only.
@JsonSerializable(fieldRename: .snake)
class TrustEvidence {
  /// The identifier under which the party is registered, e.g.
  /// `pbdf-requestors.webshopnoord`.
  final String? registrationId;
  final TrustCertificate? certificate;

  TrustEvidence({this.registrationId, this.certificate});

  factory TrustEvidence.fromJson(Map<String, dynamic> json) =>
      _$TrustEvidenceFromJson(json);

  Map<String, dynamic> toJson() => _$TrustEvidenceToJson(this);
}

/// The certificate a party presented (OpenID4VP): who it names, who issued
/// it, and until when (seconds since the epoch).
@JsonSerializable(fieldRename: .snake)
class TrustCertificate {
  final String subject;
  final String issuer;
  final int? notAfter;

  TrustCertificate({
    required this.subject,
    required this.issuer,
    this.notAfter,
  });

  factory TrustCertificate.fromJson(Map<String, dynamic> json) =>
      _$TrustCertificateFromJson(json);

  Map<String, dynamic> toJson() => _$TrustCertificateToJson(this);
}

@JsonSerializable(fieldRename: .snake)
class LogoImage {
  final String base64;
  final String? mimeType;

  LogoImage({required this.base64, this.mimeType});

  factory LogoImage.fromJson(Map<String, dynamic> json) =>
      _$LogoImageFromJson(json);

  Map<String, dynamic> toJson() => _$LogoImageToJson(this);
}

/// Which way up an issuer's card template is drawn.
enum CardOrientation {
  @JsonValue("portrait")
  portrait,
  @JsonValue("landscape")
  landscape,
}

/// The colour scheme an issuer's card template is drawn for.
enum CardColorScheme {
  @JsonValue("light")
  light,
  @JsonValue("dark")
  dark,

  /// A scheme this app does not know: neither of the app's, so it scores
  /// below a template that does not say.
  @JsonValue("other")
  other,
}

/// The contrast an issuer's card template is drawn for.
enum CardContrast {
  @JsonValue("normal")
  normal,
  @JsonValue("high")
  high,
}

/// One issuer SVG card template from SD-JWT VC type metadata
/// (`display[].rendering.svg_templates[]`), already fetched, integrity-checked
/// and sanitised by irmago.
@JsonSerializable(fieldRename: .snake)
class SvgCardTemplate {
  final String svg;

  /// Null when the issuer did not say, or said something unknown.
  @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
  final CardOrientation? orientation;

  /// Null when the issuer did not say; [CardColorScheme.other] when it said
  /// something unknown.
  @JsonKey(unknownEnumValue: CardColorScheme.other)
  final CardColorScheme? colorScheme;

  /// Null when the issuer did not say, or said something unknown.
  @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
  final CardContrast? contrast;

  SvgCardTemplate({
    required this.svg,
    this.orientation,
    this.colorScheme,
    this.contrast,
  });

  factory SvgCardTemplate.fromJson(Map<String, dynamic> json) =>
      _$SvgCardTemplateFromJson(json);

  Map<String, dynamic> toJson() => _$SvgCardTemplateToJson(this);
}

/// How the issuer wants the credential to look. Every field is optional:
/// IRMA credentials only get [logoTint]; SD-JWT VC credentials get whatever
/// their type metadata and issuer metadata provide.
@JsonSerializable(fieldRename: .snake)
class CredentialDisplay {
  /// CSS colour, e.g. `#1E5B46`.
  final String? backgroundColor;

  /// CSS colour, e.g. `#FFFFFF`.
  final String? textColor;

  final LogoImage? backgroundImage;

  /// Dominant colour of the credential logo (`#RRGGBB`), worked out by
  /// irmago. Used to tint the Yivi card for credentials without colours.
  final String? logoTint;

  final List<SvgCardTemplate> svgTemplates;

  CredentialDisplay({
    this.backgroundColor,
    this.textColor,
    this.backgroundImage,
    this.logoTint,
    this.svgTemplates = const [],
  });

  factory CredentialDisplay.fromJson(Map<String, dynamic> json) =>
      _$CredentialDisplayFromJson(json);

  Map<String, dynamic> toJson() => _$CredentialDisplayToJson(this);
}

@JsonSerializable(fieldRename: .snake)
class Credential {
  final String credentialId;
  final String hash;
  final LogoImage? image;

  /// Card rendering hints; null when irmago sent none.
  final CredentialDisplay? display;
  final String name;
  final TrustedParty issuer;
  final Map<CredentialFormat, String> credentialInstanceIds;
  final Map<CredentialFormat, int?> batchInstanceCountsRemaining;
  final List<Attribute> attributes;
  final int? issuanceDate;

  /// When the card was issued ([issuanceDate]), if known.
  DateTime? get issuedAt => switch (issuanceDate) {
    final s? => fromEpochSeconds(s),
    null => null,
  };
  final int? expiryDate;

  /// When the card expires ([expiryDate]), if it does.
  DateTime? get expiresAt => switch (expiryDate) {
    final s? => fromEpochSeconds(s),
    null => null,
  };

  /// Past its [expiryDate], or not yet but within the last days before it.
  /// irmago decides both (it owns the line for "soon") each time it sends
  /// the cards, and at most one is true. False for a card not read from the
  /// wallet.
  final bool expired;
  final bool expiresSoon;
  final bool revoked;
  final bool revocationSupported;
  final String? issueUrl;

  /// The scheme allows only one card of this type in the app: a new one
  /// replaces the old one. False when irmago does not send it, and for types
  /// without a scheme entry.
  final bool isSingleton;

  /// The scheme no longer issues this type (it or its issuer is deprecated):
  /// the card can still be shared, but not got again, so it has no
  /// [issueUrl]. False when irmago does not send it.
  final bool deprecated;

  Credential({
    required this.credentialId,
    required this.hash,
    required this.name,
    required this.issuer,
    required this.credentialInstanceIds,
    required this.batchInstanceCountsRemaining,
    required this.attributes,
    required this.revoked,
    required this.revocationSupported,
    required this.issueUrl,
    this.image,
    this.display,
    this.issuanceDate,
    this.expiryDate,
    this.expired = false,
    this.expiresSoon = false,
    this.isSingleton = false,
    this.deprecated = false,
  });

  /// Held as an mso_mdoc: its claim paths start with a namespace.
  bool get isMdoc =>
      credentialInstanceIds.containsKey(CredentialFormat.msoMdoc) ||
      batchInstanceCountsRemaining.containsKey(CredentialFormat.msoMdoc);

  /// The same card with [attributes] instead, e.g. the values a log kept.
  Credential withAttributes(List<Attribute> attributes) => Credential(
    credentialId: credentialId,
    hash: hash,
    name: name,
    issuer: issuer,
    credentialInstanceIds: credentialInstanceIds,
    batchInstanceCountsRemaining: batchInstanceCountsRemaining,
    attributes: attributes,
    revoked: revoked,
    revocationSupported: revocationSupported,
    issueUrl: issueUrl,
    image: image,
    display: display,
    issuanceDate: issuanceDate,
    expiryDate: expiryDate,
    expired: expired,
    expiresSoon: expiresSoon,
    isSingleton: isSingleton,
    deprecated: deprecated,
  );

  factory Credential.fromJson(Map<String, dynamic> json) =>
      _$CredentialFromJson(json);

  Map<String, dynamic> toJson() => _$CredentialToJson(this);
}

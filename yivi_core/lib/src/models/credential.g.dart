// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'credential.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CredentialsEvent _$CredentialsEventFromJson(Map<String, dynamic> json) =>
    CredentialsEvent(
      credentials: (json['credentials'] as List<dynamic>)
          .map((e) => Credential.fromJson(e as Map<String, dynamic>))
          .toList(),
      problematic:
          (json['problematic'] as List<dynamic>?)
              ?.map(
                (e) =>
                    ProblematicCredential.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const [],
    );

ProblematicCredential _$ProblematicCredentialFromJson(
  Map<String, dynamic> json,
) => ProblematicCredential(
  credentialInstanceIds:
      (json['credential_instance_ids'] as Map<String, dynamic>).map(
        (k, e) =>
            MapEntry($enumDecode(_$CredentialFormatEnumMap, k), e as String),
      ),
  reason: json['reason'] as String,
  credentialId: json['credential_id'] as String?,
);

Map<String, dynamic> _$ProblematicCredentialToJson(
  ProblematicCredential instance,
) => <String, dynamic>{
  'credential_instance_ids': instance.credentialInstanceIds.map(
    (k, e) => MapEntry(_$CredentialFormatEnumMap[k]!, e),
  ),
  'reason': instance.reason,
  'credential_id': instance.credentialId,
};

const _$CredentialFormatEnumMap = {
  CredentialFormat.idemix: 'idemix',
  CredentialFormat.sdjwtvc: 'dc+sd-jwt',
  CredentialFormat.sdjwtVcdm: 'vc+sd-jwt',
  CredentialFormat.msoMdoc: 'mso_mdoc',
};

AttributeValue _$AttributeValueFromJson(Map<String, dynamic> json) =>
    AttributeValue(
      type: $enumDecode(_$AttributeTypeEnumMap, json['type']),
      intValue: (json['int'] as num?)?.toInt(),
      boolValue: json['bool'] as bool?,
      string: json['string'] as String?,
      imagePath: json['image_path'] as String?,
      base64Image: json['base64_image'] as String?,
      displayHint: json['display_hint'] as String?,
      mimeType: json['mime_type'] as String?,
    );

Map<String, dynamic> _$AttributeValueToJson(AttributeValue instance) =>
    <String, dynamic>{
      'type': _$AttributeTypeEnumMap[instance.type]!,
      'int': instance.intValue,
      'bool': instance.boolValue,
      'string': instance.string,
      'image_path': instance.imagePath,
      'base64_image': instance.base64Image,
      'mime_type': instance.mimeType,
      'display_hint': instance.displayHint,
    };

const _$AttributeTypeEnumMap = {
  AttributeType.string: 'string',
  AttributeType.boolean: 'boolean',
  AttributeType.integer: 'integer',
  AttributeType.image: 'image',
  AttributeType.base64Image: 'base64_image',
};

Attribute _$AttributeFromJson(Map<String, dynamic> json) => Attribute(
  claimPath: json['claim_path'] as List<dynamic>,
  displayName: json['display_name'] as String?,
  description: json['description'] as String?,
  value: json['value'] == null
      ? null
      : AttributeValue.fromJson(json['value'] as Map<String, dynamic>),
  requestedValue: json['requested_value'] == null
      ? null
      : AttributeValue.fromJson(
          json['requested_value'] as Map<String, dynamic>,
        ),
  requestedValues:
      (json['requested_values'] as List<dynamic>?)
          ?.map((e) => AttributeValue.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  intentToRetain: json['intent_to_retain'] as bool?,
  svgId: json['svg_id'] as String?,
);

Map<String, dynamic> _$AttributeToJson(Attribute instance) => <String, dynamic>{
  'claim_path': instance.claimPath,
  'display_name': instance.displayName,
  'description': instance.description,
  'value': instance.value,
  'requested_value': instance.requestedValue,
  'requested_values': instance.requestedValues,
  'intent_to_retain': instance.intentToRetain,
  'svg_id': instance.svgId,
};

TrustedParty _$TrustedPartyFromJson(Map<String, dynamic> json) => TrustedParty(
  id: json['id'] as String,
  name: json['name'] as String,
  url: json['url'] as String?,
  parent: json['parent'] == null
      ? null
      : TrustedParty.fromJson(json['parent'] as Map<String, dynamic>),
  verified: json['verified'] as bool? ?? false,
  imagePath: json['image_path'] as String?,
  image: json['image'] == null
      ? null
      : LogoImage.fromJson(json['image'] as Map<String, dynamic>),
  trustLevel: $enumDecodeNullable(
    _$TrustLevelEnumMap,
    json['trust_level'],
    unknownValue: TrustLevel.unrecognised,
  ),
  trustSource: $enumDecodeNullable(
    _$TrustSourceEnumMap,
    json['trust_source'],
    unknownValue: JsonKey.nullForUndefinedEnumValue,
  ),
  trustAnchor: json['trust_anchor'] as String?,
  evidence: json['evidence'] == null
      ? null
      : TrustEvidence.fromJson(json['evidence'] as Map<String, dynamic>),
);

Map<String, dynamic> _$TrustedPartyToJson(TrustedParty instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'url': instance.url,
      'image_path': instance.imagePath,
      'image': instance.image,
      'parent': instance.parent,
      'verified': instance.verified,
      'trust_level': _$TrustLevelEnumMap[instance.trustLevel],
      'trust_source': _$TrustSourceEnumMap[instance.trustSource],
      'trust_anchor': instance.trustAnchor,
      'evidence': instance.evidence,
    };

const _$TrustLevelEnumMap = {
  TrustLevel.high: 'high',
  TrustLevel.medium: 'medium',
  TrustLevel.low: 'low',
  TrustLevel.unevaluated: '',
  TrustLevel.unrecognised: 'unrecognised',
};

const _$TrustSourceEnumMap = {
  TrustSource.yiviScheme: 'yivi_scheme',
  TrustSource.yiviTrustList: 'yivi_trust_list',
  TrustSource.euTrustedList: 'eu_trusted_list',
  TrustSource.other: 'other',
};

TrustEvidence _$TrustEvidenceFromJson(Map<String, dynamic> json) =>
    TrustEvidence(
      registrationId: json['registration_id'] as String?,
      certificate: json['certificate'] == null
          ? null
          : TrustCertificate.fromJson(
              json['certificate'] as Map<String, dynamic>,
            ),
    );

Map<String, dynamic> _$TrustEvidenceToJson(TrustEvidence instance) =>
    <String, dynamic>{
      'registration_id': instance.registrationId,
      'certificate': instance.certificate,
    };

TrustCertificate _$TrustCertificateFromJson(Map<String, dynamic> json) =>
    TrustCertificate(
      subject: json['subject'] as String,
      issuer: json['issuer'] as String,
      notAfter: (json['not_after'] as num?)?.toInt(),
    );

Map<String, dynamic> _$TrustCertificateToJson(TrustCertificate instance) =>
    <String, dynamic>{
      'subject': instance.subject,
      'issuer': instance.issuer,
      'not_after': instance.notAfter,
    };

LogoImage _$LogoImageFromJson(Map<String, dynamic> json) => LogoImage(
  base64: json['base64'] as String,
  mimeType: json['mime_type'] as String?,
);

Map<String, dynamic> _$LogoImageToJson(LogoImage instance) => <String, dynamic>{
  'base64': instance.base64,
  'mime_type': instance.mimeType,
};

SvgCardTemplate _$SvgCardTemplateFromJson(Map<String, dynamic> json) =>
    SvgCardTemplate(
      svg: json['svg'] as String,
      orientation: $enumDecodeNullable(
        _$CardOrientationEnumMap,
        json['orientation'],
        unknownValue: JsonKey.nullForUndefinedEnumValue,
      ),
      colorScheme: $enumDecodeNullable(
        _$CardColorSchemeEnumMap,
        json['color_scheme'],
        unknownValue: CardColorScheme.other,
      ),
      contrast: $enumDecodeNullable(
        _$CardContrastEnumMap,
        json['contrast'],
        unknownValue: JsonKey.nullForUndefinedEnumValue,
      ),
    );

Map<String, dynamic> _$SvgCardTemplateToJson(SvgCardTemplate instance) =>
    <String, dynamic>{
      'svg': instance.svg,
      'orientation': _$CardOrientationEnumMap[instance.orientation],
      'color_scheme': _$CardColorSchemeEnumMap[instance.colorScheme],
      'contrast': _$CardContrastEnumMap[instance.contrast],
    };

const _$CardOrientationEnumMap = {
  CardOrientation.portrait: 'portrait',
  CardOrientation.landscape: 'landscape',
};

const _$CardColorSchemeEnumMap = {
  CardColorScheme.light: 'light',
  CardColorScheme.dark: 'dark',
  CardColorScheme.other: 'other',
};

const _$CardContrastEnumMap = {
  CardContrast.normal: 'normal',
  CardContrast.high: 'high',
};

CredentialDisplay _$CredentialDisplayFromJson(Map<String, dynamic> json) =>
    CredentialDisplay(
      backgroundColor: json['background_color'] as String?,
      textColor: json['text_color'] as String?,
      backgroundImage: json['background_image'] == null
          ? null
          : LogoImage.fromJson(
              json['background_image'] as Map<String, dynamic>,
            ),
      logoTint: json['logo_tint'] as String?,
      svgTemplates:
          (json['svg_templates'] as List<dynamic>?)
              ?.map((e) => SvgCardTemplate.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );

Map<String, dynamic> _$CredentialDisplayToJson(CredentialDisplay instance) =>
    <String, dynamic>{
      'background_color': instance.backgroundColor,
      'text_color': instance.textColor,
      'background_image': instance.backgroundImage,
      'logo_tint': instance.logoTint,
      'svg_templates': instance.svgTemplates,
    };

Credential _$CredentialFromJson(Map<String, dynamic> json) => Credential(
  credentialId: json['credential_id'] as String,
  hash: json['hash'] as String,
  name: json['name'] as String,
  issuer: TrustedParty.fromJson(json['issuer'] as Map<String, dynamic>),
  credentialInstanceIds:
      (json['credential_instance_ids'] as Map<String, dynamic>).map(
        (k, e) =>
            MapEntry($enumDecode(_$CredentialFormatEnumMap, k), e as String),
      ),
  batchInstanceCountsRemaining:
      (json['batch_instance_counts_remaining'] as Map<String, dynamic>).map(
        (k, e) => MapEntry(
          $enumDecode(_$CredentialFormatEnumMap, k),
          (e as num?)?.toInt(),
        ),
      ),
  attributes: (json['attributes'] as List<dynamic>)
      .map((e) => Attribute.fromJson(e as Map<String, dynamic>))
      .toList(),
  revoked: json['revoked'] as bool,
  revocationSupported: json['revocation_supported'] as bool,
  issueUrl: json['issue_url'] as String?,
  image: json['image'] == null
      ? null
      : LogoImage.fromJson(json['image'] as Map<String, dynamic>),
  display: json['display'] == null
      ? null
      : CredentialDisplay.fromJson(json['display'] as Map<String, dynamic>),
  issuanceDate: (json['issuance_date'] as num?)?.toInt(),
  expiryDate: (json['expiry_date'] as num?)?.toInt(),
  expired: json['expired'] as bool? ?? false,
  expiresSoon: json['expires_soon'] as bool? ?? false,
  isSingleton: json['is_singleton'] as bool? ?? false,
  deprecated: json['deprecated'] as bool? ?? false,
);

Map<String, dynamic> _$CredentialToJson(Credential instance) =>
    <String, dynamic>{
      'credential_id': instance.credentialId,
      'hash': instance.hash,
      'image': instance.image,
      'display': instance.display,
      'name': instance.name,
      'issuer': instance.issuer,
      'credential_instance_ids': instance.credentialInstanceIds.map(
        (k, e) => MapEntry(_$CredentialFormatEnumMap[k]!, e),
      ),
      'batch_instance_counts_remaining': instance.batchInstanceCountsRemaining
          .map((k, e) => MapEntry(_$CredentialFormatEnumMap[k]!, e)),
      'attributes': instance.attributes,
      'issuance_date': instance.issuanceDate,
      'expiry_date': instance.expiryDate,
      'expired': instance.expired,
      'expires_soon': instance.expiresSoon,
      'revoked': instance.revoked,
      'revocation_supported': instance.revocationSupported,
      'issue_url': instance.issueUrl,
      'is_singleton': instance.isSingleton,
      'deprecated': instance.deprecated,
    };

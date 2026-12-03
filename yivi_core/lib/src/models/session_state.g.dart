// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'session_state.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SessionStateEvent _$SessionStateEventFromJson(Map<String, dynamic> json) =>
    SessionStateEvent(
      sessionState: SessionState.fromJson(
        json['session_state'] as Map<String, dynamic>,
      ),
    );

SessionState _$SessionStateFromJson(Map<String, dynamic> json) => SessionState(
  id: (json['id'] as num).toInt(),
  protocol: json['protocol'] as String,
  type: $enumDecode(_$SessionTypeEnumMap, json['type']),
  status: $enumDecode(_$SessionStatusEnumMap, json['status']),
  requestor: TrustedParty.fromJson(json['requestor'] as Map<String, dynamic>),
  pairingCode: json['pairing_code'] as String?,
  offeredCredentials: (json['offered_credentials'] as List<dynamic>?)
      ?.map((e) => Credential.fromJson(e as Map<String, dynamic>))
      .toList(),
  offeredCredentialTypes: (json['offered_credential_types'] as List<dynamic>?)
      ?.map((e) => CredentialDescriptor.fromJson(e as Map<String, dynamic>))
      .toList(),
  disclosurePlan: json['disclosure_plan'] == null
      ? null
      : DisclosurePlan.fromJson(
          json['disclosure_plan'] as Map<String, dynamic>,
        ),
  messageToSign: json['message_to_sign'] as String?,
  error: json['error'] == null
      ? null
      : SessionError.fromJson(json['error'] as Map<String, dynamic>),
  clientReturnUrl: json['client_return_url'] as String?,
  continueOnSecondDevice: json['continue_on_second_device'] as bool? ?? false,
  remainingPinAttempts: (json['remaining_pin_attempts'] as num?)?.toInt(),
  pinBlockedTimeSeconds: (json['pin_blocked_time_seconds'] as num?)?.toInt(),
  openID4VCIState: json['openid4vci_state'] as String?,
  authorizationRequestUrl: json['authorization_request_url'] as String?,
  transactionCodeParameters: json['transaction_code_parameters'] == null
      ? null
      : PreAuthorizationCodeTransactionCodeParameters.fromJson(
          json['transaction_code_parameters'] as Map<String, dynamic>,
        ),
  nextSessionPending: json['next_session_pending'] as bool? ?? false,
  remainingTxCodeAttempts: (json['remaining_tx_code_attempts'] as num?)
      ?.toInt(),
  responseMode: json['response_mode'] as String?,
);

const _$SessionTypeEnumMap = {
  SessionType.disclosure: 'disclosure',
  SessionType.issuance: 'issuance',
  SessionType.signature: 'signature',
};

const _$SessionStatusEnumMap = {
  SessionStatus.requestPermission: 'request_permission',
  SessionStatus.showPairingCode: 'show_pairing_code',
  SessionStatus.success: 'success',
  SessionStatus.error: 'error',
  SessionStatus.dismissed: 'dismissed',
  SessionStatus.requestPin: 'request_pin',
  SessionStatus.requestPreAuthorizedCode: 'request_pre_authorized_code',
  SessionStatus.requestAuthorizationCode: 'request_authorization_code',
};

DisclosurePlan _$DisclosurePlanFromJson(Map<String, dynamic> json) =>
    DisclosurePlan(
      choices:
          (json['choices'] as List<dynamic>?)
              ?.map((e) => DisclosureChoice.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      issuedCredentialIds:
          json['issued_credential_ids'] as Map<String, dynamic>?,
      wrongCredentialIssued: json['wrong_credential_issued'] == null
          ? null
          : Credential.fromJson(
              json['wrong_credential_issued'] as Map<String, dynamic>,
            ),
    );

DisclosureChoice _$DisclosureChoiceFromJson(Map<String, dynamic> json) =>
    DisclosureChoice(
      optional: json['optional'] as bool,
      options:
          (json['options'] as List<dynamic>?)
              ?.map((e) => DisclosureOption.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );

DisclosureOption _$DisclosureOptionFromJson(Map<String, dynamic> json) =>
    DisclosureOption(
      slots:
          (json['slots'] as List<dynamic>?)
              ?.map((e) => DisclosureSlot.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );

DisclosureSlot _$DisclosureSlotFromJson(Map<String, dynamic> json) =>
    DisclosureSlot(
      id: json['id'] as String,
      multiple: json['multiple'] as bool? ?? false,
      candidates:
          (json['candidates'] as List<dynamic>?)
              ?.map(
                (e) => SelectableCredentialInstance.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList() ??
          [],
      obtainable:
          (json['obtainable'] as List<dynamic>?)
              ?.map(
                (e) => CredentialDescriptor.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          [],
    );

SelectableCredentialInstance _$SelectableCredentialInstanceFromJson(
  Map<String, dynamic> json,
) => SelectableCredentialInstance(
  credentialId: json['credential_id'] as String,
  hash: json['hash'] as String,
  name: json['name'] as String,
  issuer: TrustedParty.fromJson(json['issuer'] as Map<String, dynamic>),
  format: $enumDecode(_$CredentialFormatEnumMap, json['format']),
  attributes: (json['attributes'] as List<dynamic>)
      .map((e) => Attribute.fromJson(e as Map<String, dynamic>))
      .toList(),
  revoked: json['revoked'] as bool,
  revocationSupported: json['revocation_supported'] as bool,
  issuanceDate: (json['issuance_date'] as num?)?.toInt(),
  expiryDate: (json['expiry_date'] as num?)?.toInt(),
  imagePath: json['image_path'] as String?,
  image: json['image'] == null
      ? null
      : LogoImage.fromJson(json['image'] as Map<String, dynamic>),
  batchInstanceCountRemaining: (json['batch_instance_count_remaining'] as num?)
      ?.toInt(),
  issueUrl: json['issue_url'] as String?,
  isSingleton: json['is_singleton'] as bool? ?? false,
  deprecated: json['deprecated'] as bool? ?? false,
  usable: json['usable'] as bool? ?? false,
  unusableReason: $enumDecodeNullable(
    _$UnusableReasonEnumMap,
    json['unusable_reason'],
    unknownValue: JsonKey.nullForUndefinedEnumValue,
  ),
);

const _$CredentialFormatEnumMap = {
  CredentialFormat.idemix: 'idemix',
  CredentialFormat.sdjwtvc: 'dc+sd-jwt',
  CredentialFormat.sdjwtVcdm: 'vc+sd-jwt',
  CredentialFormat.msoMdoc: 'mso_mdoc',
};

const _$UnusableReasonEnumMap = {
  UnusableReason.revoked: 'revoked',
  UnusableReason.expired: 'expired',
  UnusableReason.usedUp: 'used_up',
  UnusableReason.notRevocable: 'not_revocable',
};

PreAuthorizationCodeTransactionCodeParameters
_$PreAuthorizationCodeTransactionCodeParametersFromJson(
  Map<String, dynamic> json,
) => PreAuthorizationCodeTransactionCodeParameters(
  inputMode: json['input_mode'] as String,
  length: (json['length'] as num?)?.toInt(),
  description: json['description'] as String?,
);

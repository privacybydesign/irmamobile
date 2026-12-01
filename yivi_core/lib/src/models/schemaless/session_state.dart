import "package:json_annotation/json_annotation.dart";

import "../event.dart";
import "../log_entry.dart";
import "../return_url.dart";
import "../session.dart";
import "credential_store.dart";
import "schemaless_events.dart";

part "session_state.g.dart";

@JsonSerializable(createToJson: false, fieldRename: .snake)
class SessionStateEvent extends Event {
  final SessionState sessionState;

  SessionStateEvent({required this.sessionState});

  factory SessionStateEvent.fromJson(Map<String, dynamic> json) =>
      _$SessionStateEventFromJson(json);
}

@JsonEnum(alwaysCreate: true, fieldRename: .snake)
enum SessionType { disclosure, issuance, signature }

@JsonEnum(alwaysCreate: true, fieldRename: .snake)
enum SessionStatus {
  requestPermission,
  showPairingCode,
  success,
  error,
  dismissed,
  requestPin,
  requestPreAuthorizedCode,
  requestAuthorizationCode,
}

@JsonSerializable(createToJson: false, fieldRename: .snake)
class SessionState {
  final int id;
  final String protocol;
  final SessionType type;
  final SessionStatus status;
  final TrustedParty requestor;
  final String? pairingCode;
  final List<Credential>? offeredCredentials;
  final List<CredentialDescriptor>? offeredCredentialTypes;
  final DisclosurePlan? disclosurePlan;
  final String? messageToSign;
  final SessionError? error;
  final String? clientReturnUrl;
  final bool continueOnSecondDevice;
  final int? remainingPinAttempts;
  final int? pinBlockedTimeSeconds;
  @JsonKey(name: "openid4vci_state")
  final String? openID4VCIState;
  final String? authorizationRequestUrl;
  final PreAuthorizationCodeTransactionCodeParameters?
  transactionCodeParameters;
  final int? remainingTxCodeAttempts;

  SessionState({
    required this.id,
    required this.protocol,
    required this.type,
    required this.status,
    required this.requestor,
    this.pairingCode,
    this.offeredCredentials,
    this.offeredCredentialTypes,
    this.disclosurePlan,
    this.messageToSign,
    this.error,
    this.clientReturnUrl,
    this.continueOnSecondDevice = false,
    this.remainingPinAttempts,
    this.pinBlockedTimeSeconds,
    this.openID4VCIState,
    this.authorizationRequestUrl,
    this.transactionCodeParameters,
    this.remainingTxCodeAttempts,
  });

  factory SessionState.fromJson(Map<String, dynamic> json) =>
      _$SessionStateFromJson(json);

  ReturnURL? get parsedClientReturnUrl => ReturnURL.parse(clientReturnUrl);
}

@JsonSerializable(createToJson: false, fieldRename: .snake)
class DisclosurePlan {
  final IssueDuringDisclosure? issueDuringDisclosure;
  final List<DisclosurePickOne>? disclosureChoicesOverview;

  DisclosurePlan({this.issueDuringDisclosure, this.disclosureChoicesOverview});

  factory DisclosurePlan.fromJson(Map<String, dynamic> json) =>
      _$DisclosurePlanFromJson(json);

  /// Whether the request asks for something the user can neither share nor
  /// obtain, so the session cannot go on. irmago then sends a choice without
  /// any options, for instance when the requested credential type is no
  /// longer issued and the user does not hold it.
  ///
  /// For IRMA requests irmago leaves types that are no longer issued out of
  /// what it offers to obtain, but for OpenID4VP requests it does not.
  /// [isDeprecated] catches those: an option that needs such a type leads
  /// nowhere either.
  bool isUnsatisfiable({bool Function(String credentialId)? isDeprecated}) {
    final deprecated = isDeprecated ?? _notDeprecated;
    final issued =
        issueDuringDisclosure?.issuedCredentialIds ?? const <String, dynamic>{};

    // The user has to obtain every credential in the bundle they pick that
    // was not issued during this session yet.
    bool leadsNowhere(IssuanceBundle bundle) => bundle.credentials.any(
      (c) => !issued.containsKey(c.credentialId) && deprecated(c.credentialId),
    );

    return (issueDuringDisclosure?.steps.any(
              (step) => step.options.every(leadsNowhere),
            ) ??
            false) ||
        (disclosureChoicesOverview?.any(
              (choice) => choice.isUnsatisfiable(isDeprecated: deprecated),
            ) ??
            false);
  }
}

bool _notDeprecated(String credentialId) => false;

@JsonSerializable(createToJson: false, fieldRename: .snake)
class IssueDuringDisclosure {
  final List<IssuanceStep> steps;
  final Map<String, dynamic>? issuedCredentialIds;
  final Credential? wrongCredentialIssued;

  IssueDuringDisclosure({
    required this.steps,
    this.issuedCredentialIds,
    this.wrongCredentialIssued,
  });

  factory IssueDuringDisclosure.fromJson(Map<String, dynamic> json) =>
      _$IssueDuringDisclosureFromJson(json);
}

@JsonSerializable(createToJson: false, fieldRename: .snake)
class IssuanceStep {
  /// Empty when none of the requested credentials can be obtained. A step
  /// like that cannot be rendered or progressed: the session screen shows
  /// [DisclosurePlan.isUnsatisfiable] instead of the issuance steps. Throwing
  /// here would lose the whole session state, and the session with it.
  final List<IssuanceBundle> options;

  IssuanceStep({required this.options});

  factory IssuanceStep.fromJson(Map<String, dynamic> json) =>
      _$IssuanceStepFromJson(json);
}

@JsonSerializable(createToJson: false, fieldRename: .snake)
class IssuanceBundle {
  final List<CredentialDescriptor> credentials;

  IssuanceBundle({required this.credentials});

  factory IssuanceBundle.fromJson(Map<String, dynamic> json) =>
      _$IssuanceBundleFromJson(json);
}

@JsonSerializable(createToJson: false, fieldRename: .snake)
class DisclosurePickOne {
  final bool optional;
  final List<DisclosureBundle>? ownedOptions;
  final List<CredentialDescriptor>? obtainableOptions;

  DisclosurePickOne({
    required this.optional,
    this.ownedOptions,
    this.obtainableOptions,
  });

  /// A required choice with nothing to share and nothing to obtain. An option
  /// for which [isDeprecated] is true counts as nothing to obtain.
  bool isUnsatisfiable({bool Function(String credentialId)? isDeprecated}) =>
      !optional &&
      (ownedOptions?.isEmpty ?? true) &&
      (obtainableOptions ?? const <CredentialDescriptor>[]).every(
        (option) => (isDeprecated ?? _notDeprecated)(option.credentialId),
      );

  factory DisclosurePickOne.fromJson(Map<String, dynamic> json) =>
      _$DisclosurePickOneFromJson(json);
}

@JsonSerializable(createToJson: false, fieldRename: .snake)
class DisclosureBundle {
  final List<SelectableCredentialInstance> credentials;

  DisclosureBundle({required this.credentials});

  factory DisclosureBundle.fromJson(Map<String, dynamic> json) =>
      _$DisclosureBundleFromJson(json);

  Set<String> get credentialHashes => credentials.map((c) => c.hash).toSet();
}

@JsonSerializable(createToJson: false, fieldRename: .snake)
class SelectableCredentialInstance {
  final String credentialId;
  final String hash;
  final String? imagePath;
  final LogoImage? image;
  final String name;
  final TrustedParty issuer;
  final CredentialFormat format;
  final int? batchInstanceCountRemaining;
  final List<Attribute> attributes;
  final int? issuanceDate;
  final int? expiryDate;
  final bool revoked;
  final bool revocationSupported;
  final String? issueUrl;

  SelectableCredentialInstance({
    required this.credentialId,
    required this.hash,
    required this.name,
    required this.issuer,
    required this.format,
    required this.attributes,
    required this.revoked,
    required this.revocationSupported,
    this.issuanceDate,
    this.expiryDate,
    this.imagePath,
    this.image,
    this.batchInstanceCountRemaining,
    this.issueUrl,
  });

  factory SelectableCredentialInstance.fromJson(Map<String, dynamic> json) =>
      _$SelectableCredentialInstanceFromJson(json);
}

@JsonSerializable(createToJson: false, fieldRename: .snake)
class PreAuthorizationCodeTransactionCodeParameters {
  PreAuthorizationCodeTransactionCodeParameters({
    required this.inputMode,
    this.length,
    this.description,
  });
  final String inputMode;
  final int? length;
  final String? description;

  factory PreAuthorizationCodeTransactionCodeParameters.fromJson(
    Map<String, dynamic> json,
  ) => _$PreAuthorizationCodeTransactionCodeParametersFromJson(json);
}

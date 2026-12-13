import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/log_entry.dart";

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
  issueUrl: issueUrl,
  issuanceDate: issuanceDate,
  expiryDate: expiryDate,
  display: display,
  deprecated: deprecated,
);

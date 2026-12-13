import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/credential_store.dart";
import "package:yivi_core/src/models/log_entry.dart";
import "package:yivi_core/src/models/session_state.dart";

import "helpers/credential_factory.dart";

const testSessionId = 1;

CredentialDescriptor testDescriptor(
  String id, {
  String? issueURL = "https://issuer",
}) => CredentialDescriptor(
  credentialId: id,
  name: "Cred $id",
  issuer: testParty("Issuer"),
  category: null,
  attributes: const [],
  issueURL: issueURL,
);

/// A required choice that cannot be answered yet: per option, a slot per
/// descriptor, with no card and the descriptor to add.
DisclosureChoice testMissing(List<List<CredentialDescriptor>> options) =>
    DisclosureChoice(
      optional: false,
      options: [
        for (final o in options)
          DisclosureOption(
            slots: [
              for (final d in o)
                DisclosureSlot(
                  id: d.credentialId,
                  candidates: const [],
                  obtainable: [d],
                ),
            ],
          ),
      ],
    );

SelectableCredentialInstance _instance(String id) =>
    SelectableCredentialInstance(
      credentialId: id,
      hash: "hash-$id",
      name: "Cred $id",
      issuer: testParty("Issuer"),
      format: CredentialFormat.idemix,
      attributes: const [],
      revoked: false,
      revocationSupported: false,
      usable: true,
    );

Credential missingDataCredential(String id) => Credential(
  credentialId: id,
  hash: "hash-$id",
  name: "Cred $id",
  issuer: testParty("Issuer"),
  credentialInstanceIds: const {},
  batchInstanceCountsRemaining: const {},
  attributes: const [],
  revoked: false,
  revocationSupported: false,
  issueUrl: null,
);

/// A disclosure session of "Test Verifier" waiting for permission, with the
/// [missing] choices that cannot be answered yet; [issued] are the types
/// issued for it. With [withChoices] the first option of each of them has its
/// cards, as once nothing is missing, and [wrongCredential] is the credential
/// irmago reports as not matching.
SessionState testSession({
  required List<DisclosureChoice> missing,
  Set<String> issued = const {},
  Credential? wrongCredential,
  bool withChoices = false,
  SessionType type = SessionType.disclosure,
  bool verified = true,
}) => SessionState(
  id: testSessionId,
  protocol: "irma",
  type: type,
  status: SessionStatus.requestPermission,
  requestor: testParty("Test Verifier", verified: verified),
  disclosurePlan: DisclosurePlan(
    choices: [
      for (final choice in missing)
        withChoices
            ? DisclosureChoice(
                optional: choice.optional,
                options: [
                  for (final (k, option) in choice.options.indexed)
                    DisclosureOption(
                      slots: [
                        for (final slot in option.slots)
                          DisclosureSlot(
                            id: slot.id,
                            candidates: k == 0
                                ? [_instance(slot.id)]
                                : const [],
                            obtainable: slot.obtainable,
                          ),
                      ],
                    ),
                ],
              )
            : choice,
    ],
    issuedCredentialIds: {for (final id in issued) id: null},
    wrongCredentialIssued: wrongCredential,
  ),
);

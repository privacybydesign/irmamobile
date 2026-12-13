import "dart:convert";
import "dart:io";

import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/screens/activity/activity_detail_screen.dart";
import "package:yivi_core/src/screens/activity/widgets/activity_card.dart";
import "package:yivi_core/src/screens/activity/widgets/activity_detail_parts.dart";
import "package:yivi_core/src/screens/session/issuance/issuance_permission.dart";
import "package:yivi_core/src/screens/session/result/issuance_success_screen.dart";
import "package:yivi_core/src/util/string.dart";

import "../disclosure_session/disclosure_helpers.dart";
import "../irma_binding.dart";
import "../util.dart";
import "helpers.dart";

const veramoIssuerBaseUrl =
    "https://veramo-issuer.openid4vc.staging.yivi.app/test-issuer";
const veramoBatch2IssuerBaseUrl =
    "https://veramo-issuer.openid4vc.staging.yivi.app/batch2-issuer";
const veramoVerifierBaseUrl =
    "https://veramo-verifier.openid4vc.staging.yivi.app/test-verifier";
const veramoVerifierDisplayName = "test-verifier";
const veramoIssuerAdminToken = "piMmprGSinTFrEJkxNo5jfuU5QbDRbqP";
const veramoVerifierAdminToken = "yxMPqponlkzYRnJ8OiT1POF99VXs221I";

/// VCT URLs for the credential types issued by the veramo-issuer test-issuer.
const veramoEmailCredentialVct =
    "https://veramo-issuer.openid4vc.staging.yivi.app/vct/email";
const veramoPhoneCredentialVct =
    "https://veramo-issuer.openid4vc.staging.yivi.app/vct/phone";
const veramoOrganizationCredentialVct =
    "https://veramo-issuer.openid4vc.staging.yivi.app/vct/organization";
const veramoStatusListCredentialVct =
    "https://veramo-issuer.openid4vc.staging.yivi.app/vct/statuslist";

/// Response from the Veramo issuer's create-offer endpoint.
class OpenID4VCIOfferResponse {
  final String uri;
  final String id;
  final String? txCode;

  OpenID4VCIOfferResponse({required this.uri, required this.id, this.txCode});
}

/// Issues a single OID4VCI credential via the pre-authorized code flow with
/// the wallet at home. Returns to home after success.
///
/// The wallet must be on the home/data tab when called. [onPermissionScreen]
/// runs on the permission screen, before accepting, to check what it shows.
Future<void> issueOpenID4VCICredential(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding, {
  required String credentialConfigId,
  required Map<String, dynamic> credentialData,
  Map<String, dynamic>? presetCredential,
  String issuerBaseUrl = veramoIssuerBaseUrl,
  Future<void> Function()? onPermissionScreen,
}) async {
  final offer = await startOpenID4VCISession(
    credentialConfigId: credentialConfigId,
    credentialData: credentialData,
    presetCredential: presetCredential,
    issuerBaseUrl: issuerBaseUrl,
  );
  irmaBinding.repository.startTestSessionFromUrl(offer.uri);

  // No tx code: auto-grants and lands directly on IssuancePermission.
  await tester.waitFor(find.byType(IssuancePermission));
  await onPermissionScreen?.call();
  await tester.tapAndSettle(find.byKey(const Key("bottom_bar_primary")));

  await tester.waitFor(find.byType(IssuanceSuccessScreen));
  await tester.tapAndSettle(find.text("OK"));
}

/// Issues an `EmailCredentialSdJwt` via OID4VCI pre-authorized code flow.
Future<void> issueEmailViaOpenID4VCI(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding, {
  String email = "test@example.com",
  String domain = "example.com",
}) => issueOpenID4VCICredential(
  tester,
  irmaBinding,
  credentialConfigId: "EmailCredentialSdJwt",
  credentialData: {"email": email, "domain": domain},
);

/// Issues an `EmailCredentialSdJwt` via the staging `batch2-issuer`, which
/// advertises `batch_credential_issuance.batch_size = 2`. Use this to drive
/// the disclosure-time low- and zero-instance-count code paths.
Future<void> issueEmailViaOpenID4VCIBatch2(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding, {
  String email = "test@example.com",
  String domain = "example.com",
}) => issueOpenID4VCICredential(
  tester,
  irmaBinding,
  credentialConfigId: "EmailCredentialSdJwt",
  credentialData: {"email": email, "domain": domain},
  issuerBaseUrl: veramoBatch2IssuerBaseUrl,
);

/// Issues a `PhoneCredentialSdJwt` via OID4VCI pre-authorized code flow.
Future<void> issuePhoneViaOpenID4VCI(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding, {
  String phoneNumber = "0612345678",
}) => issueOpenID4VCICredential(
  tester,
  irmaBinding,
  credentialConfigId: "PhoneCredentialSdJwt",
  credentialData: {"phone_number": phoneNumber},
);

/// Issues an `OrganizationCredentialSdJwt` via OID4VCI pre-authorized code
/// flow. Defaults to a TU Delft fixture mirroring `openid4vci_issuance_test`.
Future<void> issueOrganizationViaOpenID4VCI(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding, {
  Map<String, dynamic>? orgData,
}) => issueOpenID4VCICredential(
  tester,
  irmaBinding,
  credentialConfigId: "OrganizationCredentialSdJwt",
  credentialData: orgData ?? _defaultOrganizationData,
);

const Map<String, dynamic> _defaultOrganizationData = {
  "name": "TU Delft",
  "founded": 1842,
  "faculties": [
    {
      "faculty_name": "EEMCS",
      "departments": [
        {
          "dept_name": "Software Technology",
          "courses": [
            "Compiler Construction",
            "Distributed Systems",
            "Intro to CS",
          ],
        },
        {
          "dept_name": "Data Science",
          "courses": ["Machine Learning"],
        },
      ],
    },
    {
      "faculty_name": "Architecture",
      "departments": [
        {
          "dept_name": "Urbanism",
          "courses": ["City Planning"],
        },
      ],
    },
  ],
};

/// Creates a credential offer via the Veramo issuer using the pre-authorized
/// code flow.
///
/// [presetCredential] is a whole vc+sd-jwt credential body (`@context`,
/// `credentialSubject`, images, ...) that our Veramo fork issues as given,
/// for credentials such as an Open Badge that [credentialData] can't express.
///
/// With [txCodeInputMode] the offer asks for a transaction code
/// ([txCodeLength] long). [ttlSeconds] sets the credential's `exp` claim; a
/// negative value gives a credential that has expired at issuance (the Veramo
/// agent computes `exp = now + ttl`).
Future<OpenID4VCIOfferResponse> startOpenID4VCISession({
  required String credentialConfigId,
  required Map<String, dynamic> credentialData,
  Map<String, dynamic>? presetCredential,
  String issuerBaseUrl = veramoIssuerBaseUrl,
  String? txCodeInputMode,
  int? txCodeLength,
  int? ttlSeconds = 31536000,
}) async {
  // The _ttl field is consumed by the Veramo agent and not included in the
  // credential.
  final dataWithTtl = Map<String, dynamic>.from(credentialData);
  if (ttlSeconds != null) {
    dataWithTtl["_ttl"] = ttlSeconds.toString();
  }

  final body = {
    "credentials": [credentialConfigId],
    "grants": {
      "urn:ietf:params:oauth:grant-type:pre-authorized_code": {
        "pre-authorized_code": "generate",
        if (txCodeInputMode != null)
          "tx_code": {"input_mode": txCodeInputMode, "length": ?txCodeLength},
      },
    },
    "credentialDataSupplierInput": dataWithTtl,
    "credential": ?presetCredential,
  };

  final responseBody = await _postToVeramo(
    issuerBaseUrl,
    veramoIssuerAdminToken,
    "/api/create-offer",
    body,
  );

  final responseObject = jsonDecode(responseBody) as Map<String, dynamic>;
  return OpenID4VCIOfferResponse(
    uri: responseObject["uri"] as String,
    id: responseObject["id"] as String,
    txCode: responseObject["txCode"] as String?,
  );
}

/// A per-run email: the credential's `email` attribute, and the marker that
/// identifies this run's records. Staging is shared, so never revoke by
/// credential type alone — that can hit another run's credential.
String statusListRunMarker() =>
    "statuslist-${DateTime.now().millisecondsSinceEpoch}@example.com";

/// Issues a `StatusListCredentialSdJwt`, the only staging credential wired to a
/// status list (so issuance reserves an index and embeds `status.status_list`).
Future<void> issueStatusListViaOpenID4VCI(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding, {
  required String email,
}) => issueOpenID4VCICredential(
  tester,
  irmaBinding,
  credentialConfigId: "StatusListCredentialSdJwt",
  credentialData: {
    "given_name": "Test",
    "family_name": "StatusList",
    "email": email,
  },
);

/// Revokes (or un-revokes) every status-list credential whose claims carry
/// [markerEmail]; the issuer flips the bit in the status list it hosts itself.
/// Throws when nothing matches — a silent no-match would make the revoked
/// assertions pass for the wrong reason.
Future<void> setStatusListRevocation(
  String markerEmail, {
  required bool revoke,
}) async {
  final records = await _listVeramoCredentials("StatusListCredentialSdJwt");

  var touched = false;
  for (final record in records) {
    final uuid = record["uuid"] as String?;
    if (uuid == null || uuid.isEmpty) continue;
    // Claims come back as a JSON string, so match inside it.
    if (!"${record["claims"]}".contains(markerEmail)) continue;

    await _postToVeramoIssuer("/api/revoke-credential", {
      "uuid": uuid,
      "state": revoke ? "revoke" : "unrevoke",
    });
    touched = true;
  }

  if (!touched) {
    throw Exception(
      "No StatusListCredentialSdJwt records found for $markerEmail; "
      "nothing was ${revoke ? "revoked" : "un-revoked"}",
    );
  }
}

Future<List<Map<String, dynamic>>> _listVeramoCredentials(
  String credentialConfigId,
) async {
  final body = await _postToVeramoIssuer("/api/list-credentials", {
    "credential": credentialConfigId,
  });
  return (jsonDecode(body) as List).cast<Map<String, dynamic>>();
}

Future<String> _postToVeramoIssuer(String path, Map<String, dynamic> body) =>
    _postToVeramo(veramoIssuerBaseUrl, veramoIssuerAdminToken, path, body);

/// One client for every veramo admin call, so repeated calls (such as polling
/// the verifier) reuse the connection instead of a new TLS handshake each.
final _veramoClient = HttpClient();

/// POSTs [body] as JSON to a veramo admin endpoint, or GETs it when [body] is
/// null, and returns the response body, throwing on any non-200.
///
/// join(), not first(): a response can span several chunks, and taking only the
/// first truncates the JSON mid-string.
Future<String> _postToVeramo(
  String baseUrl,
  String adminToken,
  String path,
  Map<String, dynamic>? body,
) async {
  final uri = Uri.parse("$baseUrl$path");
  final request = body == null
      ? await _veramoClient.getUrl(uri)
      : await _veramoClient.postUrl(uri);
  request.headers.set("Authorization", "Bearer $adminToken");
  if (body != null) {
    request.headers.set("Content-Type", "application/json");
    request.write(jsonEncode(body));
  }

  final response = await request.close();
  final responseBody = await response.transform(utf8.decoder).join();
  if (response.statusCode != 200) {
    throw Exception(
      "veramo $path failed: status ${response.statusCode}, $responseBody",
    );
  }
  return responseBody;
}

/// Taps the share button on the share screen and dismisses the success
/// feedback screen.
Future<void> shareAndFinishEudiDisclosure(WidgetTester tester) async {
  await tapShare(tester);
  await evaluateFeedback(tester);
}

/// Opens the activity tab, taps the most recent [ActivityCard], and runs
/// [evaluateCredentialCard] against each credential card on the resulting
/// [ActivityDetailsScreen].
///
/// `expectedCredentials` lists one spec per card in the order they're
/// rendered. Pass an empty list for empty disclosures (just verifies a log
/// entry exists and is openable).
Future<void> verifyMostRecentActivityLog(
  WidgetTester tester, {
  required List<
    ({String credentialName, String issuerName, List<AttrRow> attributes})
  >
  expectedCredentials,
}) async {
  await tester.tap(
    find.byKey(const Key("nav_button_activity"), skipOffstage: false),
  );
  await tester.pump(const Duration(seconds: 1));
  await tester.tapAndSettle(
    find.byType(ActivityCard, skipOffstage: false).first,
  );
  expect(find.byType(ActivityDetailsScreen), findsOneWidget);

  if (expectedCredentials.isEmpty) {
    return;
  }

  await openActivityCards(tester);
  final cardsFinder = find.byType(ActivityCredentialTile);
  expect(cardsFinder, findsNWidgets(expectedCredentials.length));

  for (var i = 0; i < expectedCredentials.length; i++) {
    final spec = expectedCredentials[i];
    await evaluateCredentialCard(
      tester,
      cardsFinder.at(i),
      credentialName: spec.credentialName,
      issuerName: spec.issuerName,
      attributes: spec.attributes,
    );
  }
}

/// Opens the most recent activity entry and asserts it represents an empty
/// disclosure: the "no data" card is shown, and the
/// [ActivityHeroHeader] contains [expectedRequestorName] (i.e. the log records *who* the
/// transaction was with, even though no data was shared).
Future<void> verifyEmptyDisclosureActivityLog(
  WidgetTester tester, {
  required String expectedRequestorName,
}) async {
  await tester.tap(
    find.byKey(const Key("nav_button_activity"), skipOffstage: false),
  );
  await tester.pump(const Duration(seconds: 1));
  await tester.tapAndSettle(
    find.byType(ActivityCard, skipOffstage: false).first,
  );
  expect(find.byType(ActivityDetailsScreen), findsOneWidget);
  expect(find.byKey(const Key("activity_no_data")), findsOneWidget);

  final requestorHeaderFinder = find.byType(ActivityHeroHeader);
  expect(requestorHeaderFinder, findsOneWidget);
  // The name is shown with non-breaking hyphens.
  expect(
    find.descendant(
      of: requestorHeaderFinder,
      matching: find.text(expectedRequestorName.replaceBreakingHyphens()),
    ),
    findsOneWidget,
  );
}

/// Taps the activity tab and asserts no log entries exist (the empty-state
/// placeholder is shown).
Future<void> verifyEmptyActivityLog(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const Key("nav_button_activity"), skipOffstage: false),
  );
  await tester.pump(const Duration(seconds: 1));
  expect(find.text("There are no logged activities yet"), findsOneWidget);
  expect(find.byType(ActivityCard), findsNothing);
}

/// Taps the activity tab and asserts that exactly [expected] log entries
/// exist (`ActivityCard`s on the activity tab).
Future<void> verifyActivityLogCount(WidgetTester tester, int expected) async {
  await tester.tap(
    find.byKey(const Key("nav_button_activity"), skipOffstage: false),
  );
  await tester.pump(const Duration(seconds: 1));
  expect(
    find.byType(ActivityCard, skipOffstage: false),
    findsNWidgets(expected),
  );
}

/// Posts a DCQL query to the veramo-verifier and returns the wallet-facing
/// `openid4vp://...` request URL.
Future<String> startVeramoVPSession(Map<String, dynamic> dcql) async =>
    (await startVeramoVerifierSession(dcql)).requestUri;

/// Posts a DCQL query to the veramo-verifier. Returns the wallet-facing
/// `openid4vp://...` request URL and the session's state, with which
/// [awaitVeramoVerifierResult] reads what the verifier received.
Future<({String state, String requestUri})> startVeramoVerifierSession(
  Map<String, dynamic> dcql,
) async {
  final responseBody = await _postToVeramo(
    veramoVerifierBaseUrl,
    veramoVerifierAdminToken,
    "/api/create-dcql-offer",
    {"dcql": dcql},
  );

  final json = jsonDecode(responseBody) as Map<String, dynamic>;
  final requestUri = json["requestUri"] as String?;
  if (requestUri == null || requestUri.isEmpty) {
    throw Exception("veramo-verifier returned no requestUri: $responseBody");
  }
  return (state: json["state"] as String, requestUri: requestUri);
}

/// Message codes with which the veramo verifier rejects a presentation; its
/// other messages are informational. `VCDM2` is left out on purpose: the
/// verifier uses it both for the "formatted according to VCDM2" notice and for
/// a credential without credentialSubject (which then leaves no claims).
const _veramoRejectionCodes = {
  "INVALID_PRESENTATION",
  "INVALID_JWT",
  "VC_ERROR",
  "NBF_ERROR",
  "IAT_ERROR",
  "EXP_ERROR",
  "NO_CREDENTIALS_FOUND",
  "INVALID_RESPONSE",
  "INVALID_STATE",
};

/// What the veramo verifier made of a session: its status, the claims it
/// received per DCQL credential query id (for vc+sd-jwt the contents of
/// `credentialSubject`), and the codes of the messages that reject it.
typedef VeramoVerifierResult = ({
  String status,
  Map<String, List<Map<String, dynamic>>> credentials,
  List<String> rejectionCodes,
});

/// The verifier's view of the session, waiting (up to [timeout]) while it is
/// still processing a response it received: the verifier (v1.6.4+) answers the
/// wallet first and only then validates the vp_token.
Future<VeramoVerifierResult> awaitVeramoVerifierResult(
  String state, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (true) {
    final json =
        jsonDecode(
              await _postToVeramo(
                veramoVerifierBaseUrl,
                veramoVerifierAdminToken,
                "/api/check-offer/$state",
                null,
              ),
            )
            as Map<String, dynamic>;
    final status = json["status"] as String;
    if (status != "RESPONSE_PROCESSING") {
      final result = json["result"] as Map<String, dynamic>?;
      final creds = (result?["credentials"] as Map<String, dynamic>?) ?? {};
      return (
        status: status,
        credentials: {
          for (final MapEntry(:key, :value) in creds.entries)
            key: [
              for (final c in (value as List).cast<Map<String, dynamic>>())
                c["claims"] as Map<String, dynamic>,
            ],
        },
        rejectionCodes: [
          for (final m in ((result?["messages"] as List?) ?? []))
            if (_veramoRejectionCodes.contains(m["code"])) m["code"] as String,
        ],
      );
    }
    if (DateTime.now().isAfter(deadline)) {
      throw Exception("veramo verifier still processing after $timeout");
    }
    await Future.delayed(const Duration(milliseconds: 200));
  }
}

import "dart:convert";

import "package:flutter_i18n/flutter_i18n_delegate.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:yivi_core/src/data/irma_bridge.dart";
import "package:yivi_core/src/data/irma_preferences.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/event.dart";
import "package:yivi_core/src/models/schemaless/credential_store.dart";
import "package:yivi_core/src/models/schemaless/schemaless_events.dart";
import "package:yivi_core/src/models/schemaless/session_state.dart";
import "package:yivi_core/src/models/schemaless/session_user_interaction.dart";
import "package:yivi_core/src/models/session.dart";
import "package:yivi_core/src/providers/irma_repository_provider.dart";
import "package:yivi_core/src/screens/error/session_error_cause.dart";
import "package:yivi_core/src/screens/session/session_screen.dart";
import "package:yivi_core/src/theme/theme.dart";

import "helpers/test_translation_loader.dart";

const _sessionId = 7;

/// The session state irmago sends when a request asks for a credential type
/// that is no longer issued and the user does not hold it (YIV-752: PubHubs
/// with a DeprecatedSince). irmago offers no deprecated type as something to
/// obtain, so the requested choice has no options at all.
Map<String, dynamic> _deprecatedRequestState({
  String status = "request_permission",
}) => {
  "id": _sessionId,
  "protocol": "irma",
  "type": "disclosure",
  "status": status,
  "requestor": {
    "id": "pbdf-requestors.pubhubs",
    "name": "PubHubs",
    "url": null,
    "parent": null,
    "verified": true,
  },
  "disclosure_plan": {
    "issue_during_disclosure": {
      "steps": [
        {"options": <Object>[]},
      ],
    },
    "disclosure_choices_overview": [
      {"optional": false, "owned_options": null, "obtainable_options": null},
    ],
  },
  "continue_on_second_device": false,
};

class _RecordingBridge extends IrmaBridge {
  final dispatched = <Event>[];

  @override
  void dispatch(Event event) => dispatched.add(event);

  void receive(Event event) => addEvent(event);
}

void main() {
  group("DisclosurePlan.isUnsatisfiable", () {
    test("irmago's state for a deprecated request parses", () {
      // This used to throw in IssuanceStep, so the bridge dropped the state
      // and the session screen kept showing its loading spinner.
      final event = SessionStateEvent.fromJson({
        "session_state": jsonDecode(jsonEncode(_deprecatedRequestState())),
      });

      expect(event.sessionState.disclosurePlan!.isUnsatisfiable, isTrue);
    });

    test("a required choice without options", () {
      expect(
        DisclosurePlan(
          disclosureChoicesOverview: [DisclosurePickOne(optional: false)],
        ).isUnsatisfiable,
        isTrue,
      );
    });

    test("an issuance step without options", () {
      expect(
        DisclosurePlan(
          issueDuringDisclosure: IssueDuringDisclosure(
            steps: [IssuanceStep(options: const [])],
          ),
        ).isUnsatisfiable,
        isTrue,
      );
    });

    test("an optional choice without options can be left out", () {
      expect(
        DisclosurePlan(
          disclosureChoicesOverview: [DisclosurePickOne(optional: true)],
        ).isUnsatisfiable,
        isFalse,
      );
    });

    test("a choice with something to obtain", () {
      expect(
        DisclosurePlan(
          disclosureChoicesOverview: [
            DisclosurePickOne(
              optional: false,
              obtainableOptions: [
                CredentialDescriptor(
                  credentialId: "pbdf.sidn-pbdf.email",
                  name: "Email",
                  issuer: TrustedParty(
                    id: "pbdf.sidn-pbdf",
                    name: "Yivi",
                    url: null,
                    parent: null,
                    verified: true,
                  ),
                  category: null,
                  attributes: const [],
                  issueURL: "https://example.com",
                ),
              ],
            ),
          ],
        ).isUnsatisfiable,
        isFalse,
      );
    });
  });

  test("an unsatisfiable request is the organisation's to fix", () {
    final error = SessionError(
      errorType: SessionError.unsatisfiableRequest,
      info: "",
    );
    expect(sessionErrorCause(error), SessionErrorCause.organisation);
    expect(error.reportable, isFalse);
  });

  testWidgets("the session screen says the request cannot be completed, and "
      "closing it dismisses the session", (tester) async {
    SharedPreferences.setMockInitialValues({});
    final bridge = _RecordingBridge();
    final repo = IrmaRepository(
      client: bridge,
      preferences: await IrmaPreferences.fromInstance(
        mostRecentTermsUrlNl: "",
        mostRecentTermsUrlEn: "",
      ),
    );
    addTearDown(repo.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [irmaRepositoryProvider.overrideWithValue(repo)],
        child: IrmaTheme(
          builder: (_) => MaterialApp(
            localizationsDelegates: [
              FlutterI18nDelegate(
                translationLoader: TestTranslationLoader(
                  basePath: "assets/locales",
                  forcedLocale: const Locale("en", "US"),
                ),
              ),
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SessionScreen(
                        sessionId: _sessionId,
                        // Closing pops back here rather than going home
                        // through the router.
                        hasUnderlyingSession: true,
                      ),
                    ),
                  ),
                  child: const Text("start"),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text("start"));
    // The session screen spins until the first state arrives, so it never
    // settles here.
    await tester.pump(const Duration(seconds: 1));

    bridge.receive(
      SessionStateEvent.fromJson({"session_state": _deprecatedRequestState()}),
    );
    await tester.pumpAndSettle();

    expect(find.text("You cannot complete this request"), findsOneWidget);
    expect(find.textContaining("PubHubs asks for data"), findsOneWidget);

    await tester.tap(find.text("OK"));
    await tester.pumpAndSettle();

    expect(find.byType(SessionScreen), findsNothing);
    final dismissed = bridge.dispatched
        .whereType<SessionUserInteractionEvent>()
        .where((e) => e.type == UserInteractionType.dismiss)
        .map((e) => e.sessionId);
    expect(dismissed, contains(_sessionId));
  });
}

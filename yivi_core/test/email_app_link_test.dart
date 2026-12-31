import "dart:async";
import "dart:convert";

import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:go_router/go_router.dart";
import "package:http/http.dart" as http;
import "package:http/testing.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:yivi_core/routing.dart";
import "package:yivi_core/src/data/irma_bridge.dart";
import "package:yivi_core/src/data/irma_preferences.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/authentication_events.dart";
import "package:yivi_core/src/models/email_code_pointer.dart";
import "package:yivi_core/src/models/event.dart";
import "package:yivi_core/src/models/handle_url_event.dart";
import "package:yivi_core/src/models/protocol.dart";
import "package:yivi_core/src/models/schemaless/credential_store.dart";
import "package:yivi_core/src/models/schemaless/schemaless_events.dart";
import "package:yivi_core/src/models/session.dart";
import "package:yivi_core/src/models/session_events.dart";
import "package:yivi_core/src/providers/email_issuance_provider.dart";
import "package:yivi_core/src/providers/irma_repository_provider.dart";
import "package:yivi_core/src/providers/preferences_provider.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/email/email_issuance_screen.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/email/widgets/enter_email_screen.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/email/widgets/verify_email_screen.dart";
import "package:yivi_core/src/screens/home/widgets/pending_pointer_listener.dart";
import "package:yivi_core/src/theme/theme.dart";
import "package:yivi_core/src/util/navigation.dart";
import "package:yivi_core/src/util/test_detection.dart";
import "package:yivi_core/src/widgets/irma_app_bar.dart";
import "package:yivi_core/src/widgets/legacy_material_bridge.dart";

import "helpers/document_flow_test_app.dart";

const _credential = "pbdf.sidn-pbdf.email";
const _link =
    "https://open.yivi.app/-/email#code=ABC123&credential=$_credential";
const _email = "jan@example.com";
const _issuer = "https://email-issuer.example";

class _RecordingBridge extends IrmaBridge {
  final dispatched = <Event>[];

  @override
  void dispatch(Event event) => dispatched.add(event);
}

/// Accepts [validCode] for [_email] only, as the e-mail issuer does.
class _FakeApi implements EmailIssuerApi {
  String validCode = "ABC123";
  final sent = <String>[];
  final verified = <(String, String)>[];

  /// When set, sending an e-mail and checking a code wait for this.
  Completer<void>? gate;

  @override
  Future<void> sendEmail({
    required String emailAddress,
    required String language,
  }) async {
    sent.add(emailAddress);
    await gate?.future;
  }

  @override
  Future<SessionPointer> verifyCode({
    required String email,
    required String verificationCode,
  }) async {
    verified.add((email, verificationCode));
    await gate?.future;
    if (email != _email || verificationCode != validCode) {
      throw EmailIssuanceInvalidCodeError();
    }
    return SessionPointer(
      u: "https://example.com/irma/session/abc",
      irmaqr: "issuing",
      protocol: Protocol.irma,
      continueOnSecondDevice: true,
    );
  }
}

Future<IrmaPreferences> _loadPrefs() => IrmaPreferences.fromInstance(
  mostRecentTermsUrlNl: "",
  mostRecentTermsUrlEn: "",
);

Future<IrmaPreferences> _freshPrefs() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await _loadPrefs();
  await prefs.clearAll();
  return prefs;
}

/// The cursor of the code field keeps blinking, so pumpAndSettle never returns.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group("link", () {
    test("reads the code, in upper case, and the credential", () {
      for (final path in ["email", "email/"]) {
        final pointer = Pointer.fromString(
          "https://open.yivi.app/-/$path#code=abc123&credential=$_credential",
        );
        expect(pointer, isA<EmailCodePointer>());
        expect((pointer as EmailCodePointer).code, "ABC123");
        expect(pointer.credentialId, _credential);
      }
    });

    test("without a credential still has its code", () {
      final pointer = Pointer.fromString(
        "https://open.staging.yivi.app/-/email#code=ABC123",
      );
      expect((pointer as EmailCodePointer).code, "ABC123");
      expect(pointer.credentialId, isNull);
    });

    test("without a valid code is rejected", () {
      for (final url in [
        "https://open.yivi.app/-/email",
        "https://open.yivi.app/-/email?code=ABC123",
        "https://open.yivi.app/-/email#code=ABC12",
        "https://open.yivi.app/-/email#code=ABC1234",
        "https://open.yivi.app/-/email#code=%ZZ",
        "http://open.yivi.app/-/email#code=ABC123",
        "https://example.com/-/email#code=ABC123",
      ]) {
        expect(
          () => Pointer.fromString(url),
          throwsA(isA<MissingPointer>()),
          reason: url,
        );
      }
    });
  });

  test("asks the issuer for an e-mail with the app link", () async {
    late http.Request request;
    await http.runWithClient(
      () => DefaultEmailIssuerApi(
        host: _issuer,
      ).sendEmail(emailAddress: _email, language: "nl"),
      () => MockClient((r) async {
        request = r;
        return http.Response("", 200);
      }),
    );

    expect(request.url.toString(), "$_issuer/api/embedded/send");
    expect(jsonDecode(request.body), {
      "email": _email,
      "language": "nl",
      "app_link": true,
    });
  });

  group("remembered address", () {
    test("is there after a restart, until 24 hours have passed", () async {
      final prefs = await _freshPrefs();
      final now = DateTime.now();

      await prefs.setEmailRequest(
        email: _email,
        issuerUrl: _issuer,
        requestedAt: now.subtract(const Duration(hours: 23, minutes: 59)),
      );
      expect((await _loadPrefs()).emailRequest, (
        email: _email,
        issuerUrl: _issuer,
      ));

      await prefs.setEmailRequest(
        email: _email,
        issuerUrl: _issuer,
        requestedAt: now.subtract(const Duration(hours: 24)),
      );
      expect(prefs.emailRequest, isNull);

      // Not only ignored but wiped, at the next start of the app.
      await _loadPrefs();
      await pumpEventQueue();
      final stored = await SharedPreferences.getInstance();
      await stored.reload();
      expect(stored.getString("preference.email_request"), isNull);
    });
  });

  group("opened link", () {
    late IrmaPreferences prefs;
    late _RecordingBridge bridge;
    late IrmaRepository repo;
    late _FakeApi api;
    late ProviderContainer container;

    Future<void> pumpApp(WidgetTester tester) async {
      // Opening a link closes the in-app browser.
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel("plugins.flutter.io/url_launcher"),
        (_) async => null,
      );
      tester.view
        ..physicalSize = documentFlowPhone
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      prefs = await _freshPrefs();
      bridge = _RecordingBridge();
      repo = IrmaRepository(client: bridge, preferences: prefs);
      api = _FakeApi();
      container = ProviderContainer(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          emailIssuerApiProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);

      final router = GoRouter(
        initialLocation: "/home",
        observers: [routeObserver],
        routes: [
          GoRoute(
            path: "/home",
            builder: (_, _) => const PendingPointerListener(
              child: Scaffold(body: Text("home")),
            ),
          ),
          GoRoute(
            path: "/issue_email",
            builder: (_, _) => const EmailIssuanceScreen(),
          ),
          GoRoute(
            path: "/issue_email/verify",
            builder: (_, state) {
              final args = VerifyEmailRouteParams.fromQueryParams(
                state.uri.queryParameters,
              );
              return VerifyEmailScreen(email: args.email, code: args.code);
            },
          ),
          GoRoute(
            path: "/session",
            builder: (_, _) => const Scaffold(body: Text("session")),
          ),
          GoRoute(
            path: "/error",
            builder: (_, state) => Scaffold(body: Text("error ${state.extra}")),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: IrmaRepositoryProvider(
            repository: repo,
            child: TestContext(
              child: IrmaTheme(
                builder: (_) => MaterialApp.router(
                  localizationsDelegates: documentFlowDelegates(
                    const Locale("en", "US"),
                  ),
                  builder: (_, child) => LegacyMaterialBridge(child: child!),
                  routerConfig: router,
                ),
              ),
            ),
          ),
        ),
      );
      await _settle(tester);
    }

    Future<void> unlock(WidgetTester tester) async {
      repo.dispatch(AuthenticationSuccessEvent());
      await _settle(tester);
    }

    Future<void> openLink(WidgetTester tester, [String url = _link]) async {
      repo.dispatch(HandleURLEvent(url: url));
      await _settle(tester);
    }

    void fillStore(List<String> credentialIds) => repo.dispatch(
      SchemalessCredentialStoreEvent(
        credentials: [
          for (final id in credentialIds)
            CredentialStoreItem(
              credential: CredentialDescriptor(
                credentialId: id,
                name: id,
                issuer: TrustedParty(
                  id: "issuer",
                  name: "Issuer",
                  url: null,
                  parent: null,
                  verified: true,
                ),
                category: null,
                attributes: [],
                issueURL: "$_issuer/nl/",
              ),
              faq: Faq(intro: "", purpose: "", content: "", howTo: ""),
            ),
        ],
      ),
    );

    int sessions() => bridge.dispatched.whereType<NewSessionEvent>().length;

    testWidgets("waits for the PIN, then goes on after a restart", (
      tester,
    ) async {
      await pumpApp(tester);
      await prefs.setEmailRequest(email: _email, issuerUrl: _issuer);

      await openLink(tester);
      expect(api.verified, isEmpty);

      await unlock(tester);
      expect(api.verified, [(_email, "ABC123")]);
      expect(api.sent, isEmpty);
      expect(container.read(emailIssuerUrlProvider), _issuer);
      expect(find.text("session"), findsOneWidget);
      expect(sessions(), 1);
      expect(prefs.emailRequest, isNull);
      expect(repo.pendingPointer, isNull);
    });

    testWidgets("goes on in the open flow, for the address typed there", (
      tester,
    ) async {
      await pumpApp(tester);
      await unlock(tester);
      container.read(emailIssuerUrlProvider.notifier).set(_issuer);
      tester.element(find.text("home")).push("/issue_email");
      await _settle(tester);
      await tester.enterText(
        find.byKey(const Key("email_input_field")),
        _email,
      );
      await _settle(tester);
      await tester.tap(find.text("Send email"));
      await _settle(tester);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
      expect(prefs.emailRequest, (email: _email, issuerUrl: _issuer));

      await openLink(tester);

      expect(
        find.byType(VerifyEmailScreen, skipOffstage: false),
        findsOneWidget,
      );
      expect(api.verified, [(_email, "ABC123")]);
      expect(sessions(), 1);
    });

    testWidgets("with a code for another address adds nothing", (tester) async {
      await pumpApp(tester);
      await unlock(tester);
      await prefs.setEmailRequest(email: _email, issuerUrl: _issuer);

      await openLink(tester, "https://open.yivi.app/-/email#code=EVIL99");

      expect(api.verified, [(_email, "EVIL99")]);
      expect(sessions(), 0);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
      // The user's own link still works afterwards, also when tapped twice.
      expect(prefs.emailRequest, isNotNull);
      await openLink(tester);
      await openLink(tester);
      expect(sessions(), 1);
    });

    testWidgets("does not cover its session when opened again", (tester) async {
      await pumpApp(tester);
      await unlock(tester);
      await prefs.setEmailRequest(email: _email, issuerUrl: _issuer);

      await openLink(tester);
      await openLink(tester);

      expect(find.text("session"), findsOneWidget);
      expect(sessions(), 1);

      // Leaving the session gives a fresh start: the code has been used.
      tester.element(find.text("session")).pop();
      await _settle(tester);
      expect(find.byType(EnterEmailScreen), findsOneWidget);
    });

    testWidgets("is checked once when opened again during the check", (
      tester,
    ) async {
      await pumpApp(tester);
      await unlock(tester);
      await prefs.setEmailRequest(email: _email, issuerUrl: _issuer);
      final gate = api.gate = Completer<void>();

      await openLink(tester);
      await openLink(tester);
      expect(api.verified, hasLength(1));

      gate.complete();
      await _settle(tester);
      expect(find.text("session"), findsOneWidget);
      expect(sessions(), 1);
    });

    testWidgets("leaves room for a new flow on top of its session", (
      tester,
    ) async {
      await pumpApp(tester);
      await unlock(tester);
      await prefs.setEmailRequest(email: _email, issuerUrl: _issuer);
      await openLink(tester);

      tester.element(find.text("session")).pushEmailIssuanceScreen();
      await _settle(tester);
      expect(find.byType(EnterEmailScreen), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key("email_input_field")),
        _email,
      );
      await _settle(tester);
      await tester.tap(find.text("Send email"));
      await _settle(tester);
      expect(api.sent, [_email]);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
    });

    testWidgets("keeps a session that opens while the e-mail is sent", (
      tester,
    ) async {
      await pumpApp(tester);
      await unlock(tester);
      tester.element(find.text("home")).pushEmailIssuanceScreen();
      await _settle(tester);
      await tester.enterText(
        find.byKey(const Key("email_input_field")),
        _email,
      );
      await _settle(tester);
      final gate = api.gate = Completer<void>();
      await tester.tap(find.text("Send email"));
      await _settle(tester);

      tester.element(find.byType(EmailWaitingScreen)).push("/session");
      await _settle(tester);
      gate.complete();
      await _settle(tester);
      expect(find.text("session"), findsOneWidget);

      // Back in the flow, the user can enter the code.
      tester.element(find.text("session")).pop();
      await _settle(tester);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
    });

    testWidgets("can be left to correct the address or get a new code", (
      tester,
    ) async {
      await pumpApp(tester);
      await unlock(tester);
      await prefs.setEmailRequest(email: _email, issuerUrl: _issuer);
      await openLink(tester, "https://open.yivi.app/-/email#code=EVIL99");

      await tester.tap(find.text("No email received?"));
      await _settle(tester);
      await tester.tap(find.text("Send email"));
      await _settle(tester);
      expect(api.sent, [_email]);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
      // The code of the link is not submitted again.
      expect(api.verified, hasLength(1));

      await tester.tap(find.byType(YiviBackButton));
      await _settle(tester);
      await tester.tap(find.byKey(const Key("dialog_confirm_button")));
      await _settle(tester);
      expect(find.byType(EnterEmailScreen), findsOneWidget);
      expect(find.text(_email), findsOneWidget);
    });

    testWidgets("asks for the address when none is known", (tester) async {
      await pumpApp(tester);
      await unlock(tester);
      fillStore([_credential]);

      await openLink(tester);
      // Stream.first completes outside the fake clock of the test.
      await tester.runAsync(pumpEventQueue);
      await _settle(tester);

      expect(find.byType(EnterEmailScreen), findsOneWidget);
      expect(container.read(emailIssuerUrlProvider), _issuer);
      expect(api.verified, isEmpty);
      expect(sessions(), 0);

      // Entering an address does not use the code of that link either.
      await tester.enterText(
        find.byKey(const Key("email_input_field")),
        _email,
      );
      await _settle(tester);
      await tester.tap(find.text("Send email"));
      await _settle(tester);
      expect(api.sent, [_email]);
      expect(api.verified, isEmpty);
    });

    testWidgets("does nothing without a known address or e-mail credential", (
      tester,
    ) async {
      await pumpApp(tester);
      await unlock(tester);
      fillStore([_credential, "pbdf.sidn-pbdf.mobilenumber"]);

      for (final credential in [
        "",
        // Not in the store.
        "&credential=pbdf-staging.sidn-pbdf.email",
        // In the store, but its issuer must not get an e-mail address.
        "&credential=pbdf.sidn-pbdf.mobilenumber",
      ]) {
        await openLink(
          tester,
          "https://open.yivi.app/-/email#code=ABC123$credential",
        );
        await tester.runAsync(pumpEventQueue);
        await _settle(tester);
        expect(find.text("home"), findsOneWidget, reason: credential);
        expect(repo.pendingPointer, isNull);
      }
      expect(api.verified, isEmpty);
    });
  });
}

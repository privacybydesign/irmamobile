import "package:camera/camera.dart" show CameraImage;
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:yivi_core/src/data/irma_bridge.dart";
import "package:yivi_core/src/data/irma_preferences.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/event.dart";
import "package:yivi_core/src/models/schemaless/credential_store.dart";
import "package:yivi_core/src/models/schemaless/schemaless_events.dart";
import "package:yivi_core/src/providers/irma_repository_provider.dart";
import "package:yivi_core/src/providers/nfc_availability_provider.dart";
import "package:yivi_core/src/providers/ocr_processor_provider.dart";
import "package:yivi_core/src/providers/preferences_provider.dart";
import "package:yivi_core/src/providers/schemaless_credential_store_provider.dart";
import "package:yivi_core/src/screens/add_data/schemaless_add_data_screen.dart";
import "package:yivi_core/src/theme/theme.dart";
import "package:yivi_core/src/util/test_detection.dart";
import "package:yivi_core/src/widgets/irma_app_bar.dart";

import "helpers/document_flow_test_app.dart";

class _SilentBridge extends IrmaBridge {
  @override
  void dispatch(Event event) {}
}

/// Stands for a build with text recognition, which opens the camera.
class _FakeOcrProcessor implements OcrProcessor {
  @override
  Future<OcrResult> processImage({
    required CameraImage inputImage,
    required int imageRotation,
  }) async => const OcrResult();
}

CredentialStoreItem _item(String credentialId, String name) =>
    CredentialStoreItem(
      credential: CredentialDescriptor(
        credentialId: credentialId,
        name: name,
        issuer: TrustedParty(
          id: "issuer",
          name: "Issuer",
          url: null,
          parent: null,
          verified: true,
        ),
        category: "Personal",
        attributes: [],
        issueURL: "https://issuer.example/$name",
      ),
      faq: Faq(
        intro: "intro",
        purpose: "purpose",
        content: "content",
        howTo: "howto",
      ),
    );

final _store = [
  CredentialStoreCategory(
    category: "Personal",
    items: [
      _item("pbdf.pbdf.passport", "Passport"),
      _item("pbdf.pbdf.idcard", "IdCard"),
      _item("pbdf.pbdf.residencepermit", "ResidencePermit"),
      _item("pbdf.pbdf.drivinglicence", "DrivingLicence"),
      _item("pbdf.sidn-pbdf.email", "Email"),
    ],
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late IrmaPreferences prefs;

  setUpAll(() => SharedPreferences.setMockInitialValues({}));

  // StreamingSharedPreferences.instance is a process-wide singleton, so
  // clearAll() is what gives each test a clean store.
  setUp(() async {
    prefs = await IrmaPreferences.fromInstance(
      mostRecentTermsUrlNl: "",
      mostRecentTermsUrlEn: "",
    );
    await prefs.clearAll();
  });

  // Mirrors the nesting in routing.dart: the real router builds the whole home
  // screen, which needs far more setup than this test. The camera and manual
  // entry are stand-ins that show which document they were opened for.
  Future<void> pumpAddData(
    WidgetTester tester, {
    OcrProcessor? ocrProcessor,
  }) async {
    final router = GoRouter(
      initialLocation: "/home/add_data",
      routes: [
        GoRoute(
          path: "/home",
          builder: (context, state) => const SizedBox(),
          routes: [
            GoRoute(
              path: "add_data",
              builder: (context, state) => SchemalessAddDataScreen(),
              routes: [
                GoRoute(
                  path: "details",
                  builder: (context, state) => const Text("details page"),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: "/mrz/reader/:type",
          builder: (context, state) => Scaffold(
            appBar: IrmaAppBar(titleString: "camera"),
            body: Text("camera ${state.pathParameters["type"]}"),
          ),
        ),
        GoRoute(
          path: "/mrz/manual_entry/:type",
          builder: (context, state) =>
              Text("manual entry ${state.pathParameters["type"]}"),
        ),
      ],
    );

    final widget = ProviderScope(
      overrides: [
        preferencesProvider.overrideWithValue(prefs),
        groupedCredentialStoreProvider.overrideWith(
          (ref) => Stream.value(_store),
        ),
        nfcAvailableProvider.overrideWith((ref) => Future.value(true)),
        ocrProcessorProvider.overrideWithValue(ocrProcessor),
      ],
      child: IrmaRepositoryProvider(
        repository: IrmaRepository(client: _SilentBridge(), preferences: prefs),
        child: TestContext(
          child: IrmaTheme(
            builder: (_) => MaterialApp.router(
              localizationsDelegates: documentFlowDelegates(
                const Locale("en", "US"),
              ),
              routerConfig: router,
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(widget);
  }

  // Preference reads finish on the real event loop.
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  Future<void> tapCredential(WidgetTester tester, String credentialId) async {
    await tester.tap(find.byKey(Key("${credentialId}_tile")));
    await settle(tester);
  }

  group("adding a document", () {
    for (final (credentialId, document) in [
      ("pbdf.pbdf.passport", "passport"),
      ("pbdf.pbdf.idcard", "id_card"),
      ("pbdf.pbdf.residencepermit", "residence_permit"),
      ("pbdf.pbdf.drivinglicence", "driving_licence"),
    ]) {
      testWidgets("$credentialId opens the camera straight away", (
        tester,
      ) async {
        await pumpAddData(tester, ocrProcessor: _FakeOcrProcessor());
        await settle(tester);

        await tapCredential(tester, credentialId);

        expect(find.text("details page"), findsNothing);
        expect(find.text("camera $document"), findsOneWidget);
      });

      testWidgets("$credentialId opens manual entry in a build without text "
          "recognition", (tester) async {
        await pumpAddData(tester);
        await settle(tester);

        await tapCredential(tester, credentialId);

        expect(find.text("details page"), findsNothing);
        expect(find.text("manual entry $document"), findsOneWidget);
      });
    }

    testWidgets("a credential that needs no NFC still has a details page", (
      tester,
    ) async {
      await pumpAddData(tester, ocrProcessor: _FakeOcrProcessor());
      await settle(tester);

      await tapCredential(tester, "pbdf.sidn-pbdf.email");

      expect(find.text("details page"), findsOneWidget);
      expect(find.textContaining("camera"), findsNothing);
    });

    testWidgets("Back from the camera returns to the list", (tester) async {
      await pumpAddData(tester, ocrProcessor: _FakeOcrProcessor());
      await settle(tester);

      await tapCredential(tester, "pbdf.pbdf.passport");
      expect(find.text("camera passport"), findsOneWidget);

      await tester.tap(find.byType(YiviBackButton));
      await settle(tester);

      expect(find.text("camera passport"), findsNothing);
      expect(find.byType(SchemalessAddDataScreen), findsOneWidget);
    });
  });
}

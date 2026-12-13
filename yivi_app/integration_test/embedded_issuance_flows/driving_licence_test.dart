import "dart:async";

import "package:cupertino_ui/cupertino_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:integration_test/integration_test.dart";
import "package:mrz_parser/mrz_parser.dart";
import "package:vcmrtd/vcmrtd.dart";
import "package:yivi_core/src/providers/document_reader_providers.dart";
import "package:yivi_core/src/providers/passport_issuer_provider.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/document_scan_host.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/nfc_reading_screen.dart";

import "../helpers/document_reading_helpers.dart";
import "../irma_binding.dart";
import "../util.dart";

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // this line makes sure the text entering works on Firebase iOS on-device integration tests
  binding.testTextInput.register();

  final irmaBinding = IntegrationTestIrmaBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;

  group("driving_licence", () {
    setUp(() => irmaBinding.setUp());
    tearDown(() => irmaBinding.tearDown());

    testWidgets("adding driving licence credential opens MRZ scanner screen", (
      tester,
    ) async {
      await openDrivingLicenceInstructionScreen(tester, irmaBinding);

      await tester.tapAndSettle(find.byKey(const Key("bottom_bar_primary")));

      await tester.waitFor(find.byKey(const ValueKey("document_stage_camera")));
      // Back in the sheet's bar: to the instruction, the camera off.
      await sheetBack(tester);
      await tester.waitFor(find.byKey(const ValueKey("document_stage_intro")));
    });

    testWidgets(
      "scanning MRZ for Dutch driving licence starts NFC reading flow",
      (tester) async {
        final fakeReader = FakeDrivingLicenceReader(
          statesDuringRead: [
            DocumentReaderConnecting(),
            DocumentReaderReadingCardAccess(),
            DocumentReaderReadingDataGroup(dataGroup: "DG1", progress: 0.0),
            DocumentReaderActiveAuthentication(),
            DocumentReaderSuccess(),
          ],
        );
        final fakeIssuer = FakePassportIssuer();

        await openDrivingLicenceInstructionScreen(
          tester,
          irmaBinding,
          overrides: [
            drivingLicenceReaderProvider.overrideWith2((mrz) {
              fakeReader.setMrz(mrz);
              return fakeReader;
            }),
            passportIssuerProvider.overrideWithValue(fakeIssuer),
          ],
        );

        await tester.tapAndSettle(find.byKey(const Key("bottom_bar_primary")));
        await tester.waitFor(
          find.byKey(const ValueKey("document_stage_camera")),
        );

        final fakeMrz = DrivingLicenceMrzResult(
          documentType: "dl",
          configuration: "config",
          countryCode: "NLD",
          version: "version",
          documentNumber: "doc",
          randomData: "rand",
        );

        final scannerState = tester.state<DocumentScanHostState>(
          find.byType(DocumentScanHost),
        );
        scannerState.readFromCamera(fakeMrz);

        await tester.pumpAndSettle();

        await startNfcRead(tester);

        expect(fakeReader.readCallCount, greaterThanOrEqualTo(1));
        expect(fakeReader.lastDocumentNumber, fakeMrz.documentNumber);
        expect(fakeReader.lastConfiguration, fakeMrz.configuration);
        expect(fakeReader.lastRandomData, fakeMrz.randomData);
        expect(fakeReader.lastCountryCode, fakeMrz.countryCode);
        expect(fakeReader.lastVersion, fakeMrz.version);
      },
    );

    testWidgets("back from the camera returns to the instructions", (
      tester,
    ) async {
      await openDrivingLicenceInstructionScreen(tester, irmaBinding);

      await tester.tapAndSettle(find.byKey(const Key("bottom_bar_primary")));
      await tester.waitFor(find.byKey(const ValueKey("document_stage_camera")));

      // No Cancel in the sheet: its back goes to the instruction.
      await sheetBack(tester);

      await tester.waitFor(find.byKey(const ValueKey("document_stage_intro")));
    });

    testWidgets("nfc failure after MRZ scan shows retry option", (
      tester,
    ) async {
      final fakeReader = FakeDrivingLicenceReader(
        statesDuringRead: [
          DocumentReaderConnecting(),
          DocumentReaderFailed(
            error: .timeoutWaitingForTag,
            logs: "",
            sensitiveLogs: "",
          ),
        ],
      );
      final fakeIssuer = FakePassportIssuer();

      await openDrivingLicenceInstructionScreen(
        tester,
        irmaBinding,
        overrides: [
          drivingLicenceReaderProvider.overrideWith2((mrz) => fakeReader),
          passportIssuerProvider.overrideWithValue(fakeIssuer),
        ],
      );

      await tester.tapAndSettle(find.byKey(const Key("bottom_bar_primary")));
      await tester.waitFor(find.byKey(const ValueKey("document_stage_camera")));

      final fakeMrz = DrivingLicenceMrzResult(
        documentType: "dl",
        configuration: "config",
        countryCode: "NLD",
        version: "version",
        documentNumber: "doc",
        randomData: "rand",
      );

      final scannerState = tester.state<DocumentScanHostState>(
        find.byType(DocumentScanHost),
      );

      scannerState.readFromCamera(fakeMrz);

      await tester.pumpAndSettle();

      await startNfcRead(tester);

      await tester.waitFor(
        find.text("Could not read driving licence. Please try again."),
      );
      // A timeout waiting for the chip asks to hold the driving licence again.
      await tester.waitFor(
        find.text(
          "Take your driving licence away for a moment, then hold it against the back "
          "again and keep it still.",
        ),
      );

      expect(fakeReader.readCallCount, 1);

      final retryButton = find.byKey(const Key("bottom_bar_primary"));
      await tester.tapAndSettle(retryButton);

      await tester.pumpAndSettle();

      expect(fakeReader.cancelCount, 1);
      expect(fakeReader.readCallCount, 2);
    });

    testWidgets("manual entry continues to NFC flow when NFC is enabled", (
      tester,
    ) async {
      final readCompleter = Completer();
      final fakeReader = FakeDrivingLicenceReader(
        readDelayCompleter: readCompleter,
        statesDuringRead: [
          DocumentReaderConnecting(),
          DocumentReaderReadingCardAccess(),
          DocumentReaderReadingDataGroup(dataGroup: "DG1", progress: 0.0),
          DocumentReaderActiveAuthentication(),
          DocumentReaderSuccess(),
        ],
      );
      final fakeIssuer = FakePassportIssuer();

      await navigateToDrivingLicenceNfcReadingScreen(
        tester,
        irmaBinding,
        fakeReader,
        fakeIssuer,
      );

      // The read started from Start on the chip introduction.
      // The read runs behind a privacy-screen suspension, so it takes a
      // platform-channel round trip to get going — more than the microtasks
      // the tap itself drains.
      await tester.pumpUntil(() => fakeReader.readCalled);

      expect(fakeIssuer.startSessionCount, 1);
      expect(fakeReader.readCalled, isTrue);

      // The stage cross-fades to its end (things stand still in these
      // tests).
      await tester.waitFor(find.text("Done"));
      expect(find.text("Your driving licence has been read."), findsOneWidget);

      readCompleter.complete();
    });

    testWidgets("nfc disabled asks to turn NFC on", (tester) async {
      final fakeReader = FakeDrivingLicenceReader(
        initialState: DocumentReaderNfcUnavailable(),
      );
      final fakeIssuer = FakePassportIssuer();

      await navigateToDrivingLicenceNfcReadingScreen(
        tester,
        irmaBinding,
        fakeReader,
        fakeIssuer,
      );

      expect(find.text("Turn on NFC"), findsOneWidget);
      expect(
        find.text(
          "Your phone uses it to read the chip in your driving licence.",
        ),
        findsOneWidget,
      );
      // Nothing is read until NFC is on.
      expect(fakeReader.readCallCount, 0);
    });

    testWidgets("back from the chip ends the read", (tester) async {
      final cancelCompleter = Completer<void>();
      final fakeReader = FakeDrivingLicenceReader(
        statesDuringRead: [DocumentReaderConnecting()],
        readDelayCompleter: cancelCompleter,
        onCancelCompleter: cancelCompleter,
      );
      final fakeIssuer = FakePassportIssuer();

      await navigateToDrivingLicenceNfcReadingScreen(
        tester,
        irmaBinding,
        fakeReader,
        fakeIssuer,
      );

      await startNfcRead(tester);

      // No Cancel in the sheet: back from the chip ends the read, and the
      // chip introduction is up again.
      await sheetBack(tester);
      await tester.waitFor(
        find.byKey(const ValueKey("document_stage_chipIntro")),
      );
      expect(find.byType(NfcReadingScreen, skipOffstage: false), findsNothing);
    });

    testWidgets("creating issuance session fails should show error", (
      tester,
    ) async {
      final fakeReader = FakeDrivingLicenceReader(
        statesDuringRead: [
          DocumentReaderConnecting(),
          DocumentReaderReadingCardAccess(),
          DocumentReaderReadingDataGroup(dataGroup: "DG1", progress: 0.0),
          DocumentReaderActiveAuthentication(),
          DocumentReaderSuccess(),
        ],
      );
      final fakeIssuer = FakePassportIssuer(
        errorToThrowOnIssuance: "Failed to create issuance session",
      );

      await navigateToDrivingLicenceNfcReadingScreen(
        tester,
        irmaBinding,
        fakeReader,
        fakeIssuer,
      );

      await startNfcRead(tester);

      await tester.waitFor(
        find.text("Could not read driving licence. Please try again."),
      );
    });
  });
}

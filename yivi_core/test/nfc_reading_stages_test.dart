import "dart:async";

import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:vcmrtd/extensions.dart";
import "package:vcmrtd/vcmrtd.dart";
import "package:yivi_core/src/models/mrz.dart";
import "package:yivi_core/src/providers/document_reader_providers.dart";
import "package:yivi_core/src/providers/nfc_availability_provider.dart";
import "package:yivi_core/src/providers/nfc_settings_provider.dart";
import "package:yivi_core/src/providers/passport_issuer_provider.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/nfc_reading_screen.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/nfc_stage_view.dart";
import "package:yivi_core/src/util/nfc_settings.dart";

import "helpers/document_flow_test_app.dart";

final _mrz = ScannedPassportMrz(
  documentNumber: "AB1234567",
  countryCode: "NLD",
  dateOfBirth: DateTime(1990, 1, 1),
  dateOfExpiry: DateTime(2030, 12, 31),
);

final _idCardMrz = ScannedIdCardMrz(
  documentNumber: "AB1234567",
  countryCode: "NLD",
  dateOfBirth: DateTime(1990, 1, 1),
  dateOfExpiry: DateTime(2030, 12, 31),
);

final _residencePermitMrz = ScannedIdCardMrz(
  documentNumber: "AB1234567",
  countryCode: "NLD",
  dateOfBirth: DateTime(1990, 1, 1),
  dateOfExpiry: DateTime(2030, 12, 31),
  documentType: .residencePermit,
);

/// A state a later vcmrtd could add, which this app does not know.
class _FutureReaderState extends DocumentReaderState {}

/// The percentage the screen shows for [state]. vcmrtd decides how the steps
/// divide the ring, so the tests ask it rather than repeat its numbers.
String _percent(DocumentReaderState state) =>
    "${(progressForState(state) * 100).round()}%";

final _readingPhoto = DocumentReaderReadingDataGroup(
  dataGroup: "DG2",
  progress: 0.4,
);

/// A reader whose state the test drives, and whose read never finishes.
class _ScriptedReader extends DocumentReader<PassportData> {
  _ScriptedReader()
    : super(
        nfc: NfcProvider(),
        documentParser: PassportParser(),
        config: DocumentReaderConfig(readIfAvailable: {DataGroups.dg1}),
        dataGroupReader: DataGroupReader(
          NfcProvider(),
          "".parseHex(),
          paceAccessKey: DBAKey("", DateTime(1990), DateTime(2030)),
        ),
      );

  int readCount = 0;
  int resumeCount = 0;
  IosNfcMessageMapper? iosMessages;

  @override
  void resumeAfterSessionEnded() => resumeCount += 1;

  void emit(DocumentReaderState next) => state = next;

  @override
  DocumentReaderState build() => DocumentReaderPending();

  @override
  Future<void> checkNfcAvailability() async {}

  @override
  Future<void> cancel() async {}

  @override
  void reset() => state = DocumentReaderPending();

  @override
  Future<(PassportData, RawDocumentData)?> readDocument({
    required IosNfcMessageMapper iosNfcMessages,
    NonceAndSessionId? activeAuthenticationParams,
  }) {
    readCount += 1;
    iosMessages = iosNfcMessages;
    return Completer<(PassportData, RawDocumentData)?>().future;
  }
}

/// A reader that reads the passport as soon as it is started.
class _SucceedingReader extends _ScriptedReader {
  @override
  Future<(PassportData, RawDocumentData)?> readDocument({
    required IosNfcMessageMapper iosNfcMessages,
    NonceAndSessionId? activeAuthenticationParams,
  }) async {
    readCount += 1;
    state = DocumentReaderSuccess();
    return (_passportData(), RawDocumentData(dataGroups: const {}, efSod: ""));
  }
}

/// A DG1 blob the real parser accepts, the fixture the integration helpers use.
PassportData _passportData() {
  const dg1Hex =
      "615D5F1F5A503C4E4C44584938353933354638363939393939393939303C3C3C3C3C"
      "3C3732303831343846313130383236384E4C443C3C3C3C3C3C3C3C3C3C3C3856414E"
      "3C4445523C535445454E3C3C4D415249414E4E453C4C4F55495345";
  return PassportData(
    mrz: PassportParser().parseDG1(dg1Hex.parseHex())!.mrz,
    photoImageData: Uint8List(0),
    photoImageType: .jpeg2000,
    photoImageWidth: 0,
    photoImageHeight: 0,
  );
}

class _StubIssuer implements PassportIssuer {
  @override
  Future<StartValidationResult> startSessionAtPassportIssuer() async =>
      StartValidationResult(
        nonceAndSessionId: NonceAndSessionId(
          nonce: "d4e5f6a7d4e5f6a7",
          sessionId: "4f3c2a1b5e6d7c8f9a0b1c2d3e4f5a6b",
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Counts the issuance sessions it is asked to start. Each then fails, which
/// ends the flow on the screen's error state.
class _RecordingIssuer extends _StubIssuer {
  int issuances = 0;

  @override
  Future<IrmaSessionPointer> startIrmaIssuanceSession(
    RawDocumentData documentDataResult,
    DocumentType docType,
  ) async {
    issuances += 1;
    throw Exception("issuance stops here in this test");
  }
}

class _RecordingSettingsOpener implements NfcSettingsOpener {
  int opened = 0;

  @override
  Future<void> open() async => opened += 1;
}

NfcReadingTranslationKeys _translationKeys(String document) {
  final key = "$document.nfc";
  return NfcReadingTranslationKeys(
    cancelDialogTitle: "$key.cancel_dialog.title",
    cancelDialogExplanation: "$key.cancel_dialog.explanation",
    cancelDialogDecline: "$key.cancel_dialog.decline",
    cancelDialogConfirm: "$key.cancel_dialog.confirm",
    error: "$key.error",
    errorGeneric: "$key.error_generic",
    title: "$key.title",
    cancelledByUser: "$key.cancelled_by_user",
    cancelled: "$key.cancelled",
    cancelling: "$key.cancelling",
    failedToInitiateSession: "$key.failed_initiate_session",
  );
}

const _androidOnly = TargetPlatformVariant({TargetPlatform.android});
const _iosOnly = TargetPlatformVariant({TargetPlatform.iOS});

void main() {
  late _ScriptedReader reader;
  late _RecordingSettingsOpener settingsOpener;
  var nfcStatus = NfcStatus.enabled;
  Object? nfcStatusError;

  setUp(() {
    reader = _ScriptedReader();
    settingsOpener = _RecordingSettingsOpener();
    nfcStatus = NfcStatus.enabled;
    nfcStatusError = null;

    // The read runs inside PrivacyScreen.suspendDuring.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel("privacy_screen"),
          (call) async => true,
        );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel("privacy_screen"),
            null,
          ),
    );
  });

  Future<void> pumpScreen(
    WidgetTester tester, {
    ScannedMrz? mrz,
    String document = "passport",
    PassportIssuer? issuer,
    Size surface = documentFlowPhone,
    Locale locale = const Locale("en", "US"),
    VoidCallback? onBackToMrz,
  }) => pumpDocumentFlow(
    tester,
    NfcReadingScreen(
      mrz: mrz ?? _mrz,
      translationKeys: _translationKeys(document),
      onBackToMrz: onBackToMrz,
    ),
    surface: surface,
    locale: locale,
    overrides: [
      passportReaderProvider.overrideWith2((mrz) => reader),
      idCardReaderProvider.overrideWith2((mrz) => reader),
      passportIssuerProvider.overrideWithValue(issuer ?? _StubIssuer()),
      nfcStatusReaderProvider.overrideWithValue(() async {
        final error = nfcStatusError;
        if (error != null) throw error;
        return nfcStatus;
      }),
      nfcSettingsOpenerProvider.overrideWithValue(settingsOpener),
    ],
  );

  Future<void> emit(WidgetTester tester, DocumentReaderState state) async {
    reader.emit(state);
    await tester.pumpAndSettle();
  }

  Finder primaryButton() => find.byKey(const Key("bottom_bar_primary"));
  Finder cancelButton() => find.byKey(const Key("bottom_bar_secondary"));

  group("before contact", () {
    testWidgets("Android starts listening at once and offers Cancel only", (
      tester,
    ) async {
      await pumpScreen(tester);

      expect(reader.readCount, 1);
      expect(find.text("Place your phone on your passport"), findsOneWidget);
      expect(find.text("Your passport can stay closed."), findsOneWidget);
      expect(primaryButton(), findsNothing);
      expect(cancelButton(), findsOneWidget);
    }, variant: _androidOnly);

    testWidgets("iOS waits for one tap on Start, which opens the NFC sheet", (
      tester,
    ) async {
      await pumpScreen(tester);

      expect(reader.readCount, 0);
      expect(find.text("Place your phone on your passport"), findsOneWidget);
      expect(find.text("Start"), findsOneWidget);
      expect(cancelButton(), findsNothing);

      await tester.tap(primaryButton());
      await tester.pumpAndSettle();
      expect(reader.readCount, 1);

      // The sheet is up: nothing left to start, so the button is Cancel.
      await emit(tester, DocumentReaderConnecting());
      expect(primaryButton(), findsNothing);
      expect(cancelButton(), findsOneWidget);
    }, variant: _iosOnly);

    testWidgets("the passport's picture says what it shows", (tester) async {
      await pumpScreen(tester);

      expect(
        find.bySemanticsLabel(
          "Animation: place the back of your phone on your closed passport",
        ),
        findsOneWidget,
      );
    }, variant: _androidOnly);

    testWidgets("a card's picture is left out of the semantics", (
      tester,
    ) async {
      await pumpScreen(tester, mrz: _idCardMrz, document: "id_card");

      expect(find.bySemanticsLabel(RegExp("closed passport")), findsNothing);
    }, variant: _androidOnly);

    testWidgets("a card says to hold the phone against it, not that it can "
        "stay closed", (tester) async {
      await pumpScreen(tester, mrz: _idCardMrz, document: "id_card");

      expect(find.text("Read ID-card"), findsOneWidget);
      expect(find.text("Place your phone on your ID-card"), findsOneWidget);
      expect(
        find.text("Hold the back of your phone against the card."),
        findsOneWidget,
      );
      expect(find.text("Your passport can stay closed."), findsNothing);
    }, variant: _androidOnly);

    testWidgets("a residence permit is named as such", (tester) async {
      await pumpScreen(
        tester,
        mrz: _residencePermitMrz,
        document: "residence_permit",
      );

      expect(find.text("Read residence permit"), findsOneWidget);
      expect(
        find.text("Place your phone on your residence permit"),
        findsOneWidget,
      );
    }, variant: _androidOnly);

    testWidgets("waiting for the tag is still before contact", (tester) async {
      await pumpScreen(tester);

      await emit(tester, DocumentReaderConnecting());

      expect(find.text("Place your phone on your passport"), findsOneWidget);
    }, variant: _androidOnly);
  });

  group("connected", () {
    testWidgets("shows a progress ring with a percentage", (tester) async {
      await pumpScreen(tester);

      await emit(tester, DocumentReaderAuthenticating());

      expect(find.text("Don't move"), findsOneWidget);
      expect(find.text("Your passport is being read."), findsOneWidget);
      expect(find.byType(NfcProgressRing), findsOneWidget);
      expect(
        find.text(_percent(DocumentReaderAuthenticating())),
        findsOneWidget,
      );
      expect(cancelButton(), findsOneWidget);

      await emit(tester, _readingPhoto);
      expect(find.text(_percent(_readingPhoto)), findsOneWidget);
    }, variant: _androidOnly);

    testWidgets("the ring announces its value to assistive technology", (
      tester,
    ) async {
      await pumpScreen(tester);

      await emit(tester, DocumentReaderReadingSOD());

      expect(
        tester.getSemantics(find.byType(NfcProgressRing)),
        matchesSemantics(
          label: "Reading passport",
          value: _percent(DocumentReaderReadingSOD()),
        ),
      );
    }, variant: _androidOnly);
  });

  group("connection lost", () {
    testWidgets("reconnecting asks to put the phone back and keeps the "
        "progress of the step it retries", (tester) async {
      await pumpScreen(tester);
      await emit(tester, _readingPhoto);

      await emit(tester, DocumentReaderReconnecting(_readingPhoto));

      expect(tester.takeException(), isNull);
      expect(find.text("Passport: looking for it again…"), findsOneWidget);
      expect(
        find.text(
          "Lift your phone off your passport for a moment and put it back. "
          "Then hold it still.",
        ),
        findsOneWidget,
      );
      expect(find.text(_percent(_readingPhoto)), findsOneWidget);
      expect(cancelButton(), findsOneWidget);
    }, variant: _androidOnly);

    testWidgets("the read carries on where it was once the chip is back", (
      tester,
    ) async {
      await pumpScreen(tester);
      await emit(
        tester,
        DocumentReaderReconnecting(DocumentReaderReadingCOM()),
      );
      expect(find.text("Passport: looking for it again…"), findsOneWidget);

      await emit(tester, DocumentReaderReadingCOM());

      expect(find.text("Passport: looking for it again…"), findsNothing);
      expect(find.text("Don't move"), findsOneWidget);
      expect(find.text(_percent(DocumentReaderReadingCOM())), findsOneWidget);
    }, variant: _androidOnly);

    testWidgets("a retry before the phone touched the document is still the "
        "wait for the tag", (tester) async {
      await pumpScreen(tester);

      await emit(
        tester,
        DocumentReaderReconnecting(DocumentReaderConnecting()),
      );

      expect(find.text("Passport: looking for it again…"), findsNothing);
      expect(find.text("Place your phone on your passport"), findsOneWidget);
    }, variant: _androidOnly);

    testWidgets("reconnecting in Dutch", (tester) async {
      await pumpScreen(tester, locale: const Locale("nl", "NL"));

      await emit(
        tester,
        DocumentReaderReconnecting(DocumentReaderReadingSOD()),
      );

      expect(find.text("Paspoort opnieuw zoeken…"), findsOneWidget);
      expect(
        find.text(
          "Til je telefoon even van je paspoort en leg hem terug. "
          "Houd hem dan stil.",
        ),
        findsOneWidget,
      );
    }, variant: _androidOnly);

    for (final error in [
      DocumentReadingError.tagLost,
      DocumentReadingError.timeoutWaitingForTag,
    ]) {
      testWidgets("a read that failed with $error gets the same request", (
        tester,
      ) async {
        await pumpScreen(tester);

        await emit(
          tester,
          DocumentReaderFailed(error: error, logs: "", sensitiveLogs: ""),
        );

        expect(
          find.text("Could not read passport. Please try again."),
          findsOne,
        );
        expect(
          find.textContaining("Lift your phone off your passport"),
          findsOneWidget,
        );
        expect(primaryButton(), findsOneWidget);
      }, variant: _androidOnly);
    }

    testWidgets("a read that failed while reconnecting gets the same request, "
        "although vcmrtd calls the error unknown", (tester) async {
      await pumpScreen(tester);
      await emit(
        tester,
        DocumentReaderReconnecting(DocumentReaderReadingCOM()),
      );

      await emit(
        tester,
        DocumentReaderFailed(
          error: DocumentReadingError.unknown,
          logs: "",
          sensitiveLogs: "",
        ),
      );

      expect(
        find.textContaining("Lift your phone off your passport"),
        findsOneWidget,
      );
    }, variant: _androidOnly);

    testWidgets("any other unknown failure keeps the generic text", (
      tester,
    ) async {
      await pumpScreen(tester);
      await emit(tester, DocumentReaderReadingCOM());

      await emit(
        tester,
        DocumentReaderFailed(
          error: DocumentReadingError.unknown,
          logs: "",
          sensitiveLogs: "",
        ),
      );

      expect(
        find.text("An error has occurred while reading passport."),
        findsOneWidget,
      );
      expect(find.textContaining("Lift your phone"), findsNothing);
    }, variant: _androidOnly);

    testWidgets("a key the chip refused sends the user back to the scan "
        "instead of trying the same data again", (tester) async {
      var wentBack = 0;
      await pumpScreen(tester, onBackToMrz: () => wentBack += 1);
      await emit(tester, DocumentReaderAuthenticating());
      final reads = reader.readCount;

      await emit(
        tester,
        DocumentReaderFailed(
          error: DocumentReadingError.accessKeyRejected,
          logs: "",
          sensitiveLogs: "",
        ),
      );

      expect(find.text("The details don't match the chip"), findsOneWidget);
      expect(
        find.textContaining("Go back and scan your passport again"),
        findsOneWidget,
      );
      expect(
        find.descendant(of: primaryButton(), matching: find.text("Go back")),
        findsOneWidget,
      );
      expect(find.text("Try again"), findsNothing);

      await tester.tap(primaryButton());
      await tester.pumpAndSettle();

      expect(wentBack, 1);
      expect(reader.readCount, reads);
    }, variant: _androidOnly);

    // The longest document name in each language, so the text has to fit.
    for (final (locale, title, tip) in const [
      (
        Locale("en", "US"),
        "The details don't match the chip",
        "Go back and scan your residence permit again",
      ),
      (
        Locale("nl", "NL"),
        "De gegevens passen niet bij de chip",
        "Ga terug en scan je verblijfsvergunning opnieuw",
      ),
      (
        Locale("de", "DE"),
        "Die Daten passen nicht zum Chip",
        "scannen Sie Ihren Aufenthaltstitel erneut",
      ),
      (
        Locale("fr", "FR"),
        "Les données ne correspondent pas à la puce",
        "scannez de nouveau votre titre de séjour",
      ),
    ]) {
      testWidgets("a refused key in ${locale.languageCode}", (tester) async {
        await pumpScreen(
          tester,
          mrz: _residencePermitMrz,
          document: "residence_permit",
          locale: locale,
          onBackToMrz: () {},
        );

        await emit(
          tester,
          DocumentReaderFailed(
            error: DocumentReadingError.accessKeyRejected,
            logs: "",
            sensitiveLogs: "",
          ),
        );

        expect(find.text(title), findsOneWidget);
        expect(find.textContaining(tip), findsOneWidget);
      }, variant: _androidOnly);
    }

    testWidgets("a refused key keeps the retry where there is no way back", (
      tester,
    ) async {
      await pumpScreen(tester);

      await emit(
        tester,
        DocumentReaderFailed(
          error: DocumentReadingError.accessKeyRejected,
          logs: "",
          sensitiveLogs: "",
        ),
      );

      expect(find.text("The details don't match the chip"), findsOneWidget);
      expect(
        find.descendant(of: primaryButton(), matching: find.text("Try again")),
        findsOneWidget,
      );
    }, variant: _androidOnly);

    testWidgets("when iOS ended the session it asks to carry on and keeps the "
        "progress", (tester) async {
      await pumpScreen(tester);
      await emit(tester, _readingPhoto);

      await emit(tester, DocumentReaderSessionEnded(_readingPhoto));

      expect(tester.takeException(), isNull);
      expect(
        find.text("Place your phone on your passport again"),
        findsOneWidget,
      );
      expect(
        find.text(
          "Your iPhone interrupted the reading. "
          "You'll carry on where you left off.",
        ),
        findsOneWidget,
      );
      expect(find.text(_percent(_readingPhoto)), findsOneWidget);
      expect(cancelButton(), findsOneWidget);

      await tester.tap(primaryButton());
      await tester.pump();

      expect(reader.resumeCount, 1);
    }, variant: _androidOnly);

    testWidgets("while iOS keeps NFC to itself it says it waits for NFC", (
      tester,
    ) async {
      await pumpScreen(tester);
      await emit(tester, _readingPhoto);

      reader.emit(
        DocumentReaderReconnecting(_readingPhoto, waitingForNfc: true),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text("Waiting for NFC…"), findsOneWidget);
      expect(
        find.text(
          "Your iPhone will free up NFC shortly. "
          "Keep your phone on your passport.",
        ),
        findsOneWidget,
      );
      // The progress so far stays visible, without a button to press.
      expect(find.text(_percent(_readingPhoto)), findsOneWidget);
      expect(primaryButton(), findsNothing);
      expect(cancelButton(), findsOneWidget);

      // The new session is open: back to looking for the document.
      reader.emit(DocumentReaderReconnecting(_readingPhoto));
      await tester.pump();

      expect(find.text("Waiting for NFC…"), findsNothing);
      expect(find.text("Passport: looking for it again…"), findsOneWidget);
    }, variant: _androidOnly);

    testWidgets("on the iOS NFC sheet", (tester) async {
      await pumpScreen(tester);
      await tester.tap(primaryButton());
      await tester.pumpAndSettle();

      expect(
        reader.iosMessages!(
          DocumentReaderReconnecting(DocumentReaderReadingSOD()),
        ),
        // The same as the first attempt.
        "Place your phone on your passport",
      );
    }, variant: _iosOnly);
  });

  group("a state the app does not know", () {
    testWidgets("shows the reading stage at the last progress", (tester) async {
      await pumpScreen(tester);
      await emit(tester, DocumentReaderReadingSOD());

      await emit(tester, _FutureReaderState());

      expect(tester.takeException(), isNull);
      expect(find.text("Don't move"), findsOneWidget);
      expect(find.text(_percent(DocumentReaderReadingSOD())), findsOneWidget);
    }, variant: _androidOnly);

    testWidgets("also while reconnecting", (tester) async {
      await pumpScreen(tester);
      await emit(tester, DocumentReaderAuthenticating());

      await emit(tester, DocumentReaderReconnecting(_FutureReaderState()));

      expect(tester.takeException(), isNull);
      expect(find.text("Passport: looking for it again…"), findsOneWidget);
      expect(
        find.text(_percent(DocumentReaderAuthenticating())),
        findsOneWidget,
      );
    }, variant: _androidOnly);

    testWidgets("and on the iOS NFC sheet", (tester) async {
      await pumpScreen(tester);
      await tester.tap(primaryButton());
      await tester.pumpAndSettle();

      expect(reader.iosMessages!(_FutureReaderState()), "Don't move · 0%");
    }, variant: _iosOnly);
  });

  group("done", () {
    testWidgets("the check stays up until it has drawn, then the flow moves "
        "on", (tester) async {
      final issuer = _RecordingIssuer();
      reader = _SucceedingReader();
      await pumpScreen(tester, issuer: issuer);

      await tester.tap(primaryButton());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(NfcDoneCheck), findsOneWidget);
      expect(issuer.issuances, 0);

      await tester.pump(NfcDoneCheck.holdDuration);
      await tester.pump();

      expect(issuer.issuances, 1);
    }, variant: _iosOnly);

    testWidgets("the ring becomes a check, with no button left", (
      tester,
    ) async {
      await pumpScreen(tester);

      await emit(tester, DocumentReaderSuccess());

      expect(find.text("Your passport has been read"), findsOneWidget);
      expect(find.text("You can pick up your phone again."), findsOneWidget);
      expect(find.byType(NfcDoneCheck), findsOneWidget);
      expect(find.byType(NfcProgressRing), findsNothing);
      expect(cancelButton().hitTestable(), findsNothing);
    }, variant: _androidOnly);
  });

  testWidgets("the picture, the text and the bar stay where they are in every "
      "state", (tester) async {
    await pumpScreen(tester);

    Rect rectOf(Key key) => tester.getRect(find.byKey(key));
    Rect barRect() => tester.getRect(find.byType(NfcStageScaffold));
    Offset titlePosition(String text) => tester.getTopLeft(find.text(text));

    final picture = rectOf(const Key("nfc_stage_picture"));
    final text = rectOf(const Key("nfc_stage_text"));
    final screen = barRect();
    // The Cancel button's place in the bar, for the states that have one.
    final cancel = tester.getRect(cancelButton());

    await emit(tester, DocumentReaderAuthenticating());
    expect(rectOf(const Key("nfc_stage_picture")), picture);
    expect(rectOf(const Key("nfc_stage_text")), text);
    expect(tester.getRect(cancelButton()), cancel);
    expect(
      titlePosition("Don't move").dy,
      tester.getTopLeft(find.byKey(const Key("nfc_stage_text"))).dy,
    );

    await emit(tester, DocumentReaderReconnecting(DocumentReaderReadingCOM()));
    expect(rectOf(const Key("nfc_stage_picture")), picture);
    expect(rectOf(const Key("nfc_stage_text")), text);
    expect(tester.getRect(cancelButton()), cancel);

    await emit(tester, DocumentReaderSuccess());
    expect(rectOf(const Key("nfc_stage_picture")), picture);
    expect(rectOf(const Key("nfc_stage_text")), text);
    // Hidden, not removed: the bar still takes its place.
    expect(tester.getRect(cancelButton()), cancel);
    expect(barRect(), screen);
  }, variant: _androidOnly);

  testWidgets("in landscape the text and the picture sit side by side", (
    tester,
  ) async {
    await pumpScreen(tester, surface: const Size(844, 390));

    final picture = tester.getRect(find.byKey(const Key("nfc_stage_picture")));
    final text = tester.getRect(find.byKey(const Key("nfc_stage_text")));
    expect(text.right, lessThanOrEqualTo(picture.left));
    expect(find.text("Place your phone on your passport"), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: _androidOnly);

  group("NFC off", () {
    testWidgets("Android offers the NFC settings and Cancel", (tester) async {
      await pumpScreen(tester);

      await emit(tester, DocumentReaderNfcUnavailable());

      expect(find.text("Turn on NFC"), findsOneWidget);
      expect(
        find.text("Your phone uses it to read the chip in your passport."),
        findsOneWidget,
      );
      expect(find.text("Open NFC settings"), findsOneWidget);
      expect(cancelButton(), findsOneWidget);

      await tester.tap(primaryButton());
      await tester.pumpAndSettle();
      expect(settingsOpener.opened, 1);
    }, variant: _androidOnly);

    testWidgets("iOS has no settings to open, only Cancel", (tester) async {
      await pumpScreen(tester);

      await emit(tester, DocumentReaderNfcUnavailable());

      expect(find.text("Turn on NFC"), findsOneWidget);
      expect(primaryButton(), findsNothing);
      expect(cancelButton(), findsOneWidget);
    }, variant: _iosOnly);

    testWidgets("returning from the settings with NFC on carries on", (
      tester,
    ) async {
      await pumpScreen(tester);
      await emit(tester, DocumentReaderNfcUnavailable());
      final readsBefore = reader.readCount;

      nfcStatus = NfcStatus.enabled;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text("Turn on NFC"), findsNothing);
      expect(find.text("Place your phone on your passport"), findsOneWidget);
      expect(reader.readCount, readsBefore + 1);
    }, variant: _androidOnly);

    testWidgets("returning from the settings with NFC still off stays", (
      tester,
    ) async {
      await pumpScreen(tester);
      await emit(tester, DocumentReaderNfcUnavailable());

      nfcStatus = NfcStatus.disabled;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text("Turn on NFC"), findsOneWidget);
    }, variant: _androidOnly);

    testWidgets("switched off during the read: the NFC-off stage, not the "
        "error", (tester) async {
      await pumpScreen(tester);
      await emit(
        tester,
        DocumentReaderReconnecting(DocumentReaderReadingCOM()),
      );

      nfcStatus = NfcStatus.disabled;
      await emit(
        tester,
        DocumentReaderFailed(
          error: DocumentReadingError.unknown,
          logs: "",
          sensitiveLogs: "",
        ),
      );

      expect(find.text("Turn on NFC"), findsOneWidget);
      expect(find.text("Open NFC settings"), findsOneWidget);
      expect(find.textContaining("Lift your phone"), findsNothing);
    }, variant: _androidOnly);

    testWidgets("switched off during the read: carries on once it is back on", (
      tester,
    ) async {
      await pumpScreen(tester);
      nfcStatus = NfcStatus.disabled;
      await emit(
        tester,
        DocumentReaderFailed(
          error: DocumentReadingError.unknown,
          logs: "",
          sensitiveLogs: "",
        ),
      );
      final readsBefore = reader.readCount;

      nfcStatus = NfcStatus.enabled;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text("Turn on NFC"), findsNothing);
      expect(find.text("Place your phone on your passport"), findsOneWidget);
      expect(reader.readCount, readsBefore + 1);
    }, variant: _androidOnly);

    testWidgets("returning from the settings with a failing status check "
        "stays", (tester) async {
      await pumpScreen(tester);
      await emit(tester, DocumentReaderNfcUnavailable());

      nfcStatusError = StateError("no NFC status");
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text("Turn on NFC"), findsOneWidget);
    }, variant: _androidOnly);
  });

  group("the message on the iOS NFC sheet", () {
    testWidgets("follows the stage, with the percentage while reading", (
      tester,
    ) async {
      await pumpScreen(tester);
      await tester.tap(primaryButton());
      await tester.pumpAndSettle();
      final message = reader.iosMessages!;

      expect(
        message(DocumentReaderConnecting()),
        "Place your phone on your passport",
      );
      expect(
        message(DocumentReaderAuthenticating()),
        "Don't move · ${_percent(DocumentReaderAuthenticating())}",
      );
      expect(message(_readingPhoto), "Don't move · ${_percent(_readingPhoto)}");
      expect(message(DocumentReaderSuccess()), "Your passport has been read");
      expect(message(DocumentReaderCancelled()), "Cancelled");
    }, variant: _iosOnly);
  });

  testWidgets("a card's read carries on when the screen is built again with "
      "the same details", (tester) async {
    // The route makes the MRZ object anew every time the router builds it, and
    // the reader belongs to that object. Equal details must give the same
    // reader, or the screen swaps a running read for one that has not started.
    final readers = <_ScriptedReader>[];
    final overrides = [
      idCardReaderProvider.overrideWith2((mrz) {
        final reader = _ScriptedReader();
        readers.add(reader);
        return reader;
      }),
      passportIssuerProvider.overrideWithValue(_StubIssuer()),
      nfcStatusReaderProvider.overrideWithValue(() async => NfcStatus.enabled),
      nfcSettingsOpenerProvider.overrideWithValue(settingsOpener),
    ];
    Future<void> buildScreen() => pumpDocumentFlow(
      tester,
      NfcReadingScreen(
        mrz: ScannedIdCardMrz(
          documentNumber: "AB1234567",
          countryCode: "NLD",
          dateOfBirth: DateTime(1990, 1, 1),
          dateOfExpiry: DateTime(2030, 12, 31),
        ),
        translationKeys: _translationKeys("id_card"),
      ),
      overrides: overrides,
    );

    await buildScreen();
    readers.single.emit(_readingPhoto);
    await tester.pumpAndSettle();
    expect(find.text(_percent(_readingPhoto)), findsOneWidget);

    await buildScreen();

    expect(readers, hasLength(1));
    expect(find.text(_percent(_readingPhoto)), findsOneWidget);
  }, variant: _androidOnly);

  testWidgets("a failed read keeps the error layout, with retry", (
    tester,
  ) async {
    await pumpScreen(tester);

    await emit(
      tester,
      DocumentReaderFailed(
        error: DocumentReadingError.unknown,
        logs: "log",
        sensitiveLogs: "sensitive log",
      ),
    );

    expect(find.byType(NfcStageScaffold), findsNothing);
    expect(primaryButton(), findsOneWidget);
    expect(cancelButton(), findsOneWidget);
  }, variant: _androidOnly);

  testWidgets("a cancelled read says so and offers a retry", (tester) async {
    await pumpScreen(tester);

    await emit(tester, DocumentReaderCancelled());

    expect(find.byType(NfcStageScaffold), findsNothing);
    expect(find.text("Cancelled"), findsOneWidget);
    expect(find.text("You cancelled the scanning process."), findsOneWidget);
    expect(primaryButton(), findsOneWidget);
  }, variant: _androidOnly);
}

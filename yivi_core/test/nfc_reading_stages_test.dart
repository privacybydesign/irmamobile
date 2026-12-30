import "dart:async";

import "package:flutter_svg/svg.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:vcmrtd/extensions.dart";
import "package:vcmrtd/vcmrtd.dart";
import "package:yivi_core/src/models/mrz.dart";
import "package:yivi_core/src/platform/nfc_settings.dart";
import "package:yivi_core/src/providers/document_reader_providers.dart";
import "package:yivi_core/src/providers/nfc_availability_provider.dart";
import "package:yivi_core/src/providers/nfc_settings_provider.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/document_step_scaffold.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/nfc_error_dialog.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/nfc_stage_scaffold.dart";

import "support/devices.dart";
import "support/document_fakes.dart";
import "support/document_sheet_harness.dart";
import "support/waits.dart";

final _mrz = ScannedPassportMrz(
  documentNumber: "AB1234567",
  countryCode: "NLD",
  dateOfBirth: DateTime(1990, 1, 1),
  dateOfExpiry: DateTime(2030, 12, 31),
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
  int resumes = 0;
  IosNfcMessageMapper? iosMessages;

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
  void resumeAfterSessionEnded() => resumes += 1;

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

class _RecordingSettingsOpener implements NfcSettingsOpener {
  int opened = 0;

  @override
  Future<void> open() async => opened += 1;
}

const _androidOnly = TargetPlatformVariant({TargetPlatform.android});
const _iosOnly = TargetPlatformVariant({TargetPlatform.iOS});

/// The chip read on the stage (`DocumentScanHost`): from Start, the read
/// with only the ring, done, NFC off, a failed read, the iOS sheet's words.
void main() {
  late _ScriptedReader reader;
  late _RecordingSettingsOpener settingsOpener;
  var nfcStatus = NfcStatus.enabled;
  Object? nfcStatusError;
  final h = DocumentSheetHarness();

  setUp(() {
    reader = _ScriptedReader();
    settingsOpener = _RecordingSettingsOpener();
    nfcStatus = NfcStatus.enabled;
    nfcStatusError = null;
  });
  DocumentSheetHarness.mockPrivacyScreen();

  Future<void> pumpScreen(
    WidgetTester tester, {
    ScannedMrz? mrz,
    PassportIssuer? issuer,
    Size size = iphone14,
  }) async {
    final scanned = mrz ?? _mrz;
    await h.pump(
      tester,
      size: size,
      type: scanned.documentType,
      issuer: issuer ?? _StubIssuer(),
      reader: () => reader,
      overrides: [
        idCardReaderProvider.overrideWith2((mrz) => reader),
        nfcStatusReaderProvider.overrideWithValue(() async {
          final error = nfcStatusError;
          if (error != null) throw error;
          return nfcStatus;
        }),
        nfcSettingsOpenerProvider.overrideWithValue(settingsOpener),
      ],
    );
    await h.toChipDirect(tester, scanned);
    await tester.pumpAndSettle();
  }

  Finder primaryButton() => find.byKey(const Key("bottom_bar_primary"));
  Finder cancelButton() => find.byKey(const Key("bottom_bar_secondary"));

  group("ready", () {
    testWidgets("Android starts listening at once, without a button", (
      tester,
    ) async {
      await pumpScreen(tester);

      expect(reader.readCount, 1);
      expect(find.text("Hold it in place"), findsOneWidget);
      expect(find.text("Reading starts by itself."), findsOneWidget);
      expect(primaryButton(), findsNothing);
      expect(cancelButton(), findsNothing);
    }, variant: _androidOnly);

    testWidgets("iOS: Start on the chip introduction opens the NFC sheet at "
        "once; then only the ring", (tester) async {
      await pumpScreen(tester);

      expect(reader.readCount, 1);
      expect(primaryButton(), findsNothing);
      reader.emit(DocumentReaderConnecting());
      await tester.pumpAndSettle();
      expect(primaryButton(), findsNothing);
      expect(find.text("Hold it in place"), findsNothing);
    }, variant: _iosOnly);

    testWidgets("iOS: the sheet cancelled, the chip introduction again; its "
        "Start reads again", (tester) async {
      await pumpScreen(tester);
      reader.emit(DocumentReaderCancelled());
      await frames(tester);

      expect(find.byKey(const ValueKey("document_stage_chipIntro")), findsOne);
      expect(find.text("Start"), findsOneWidget);
      // The cancelled read's reader went with it: a new one reads.
      final first = reader;
      reader = _ScriptedReader();
      await tester.tap(primaryButton());
      await h.readChip(tester);
      expect(first.readCount, 1);
      expect(reader.readCount, 1);
    }, variant: _iosOnly);

    testWidgets("waiting for the tag is still ready", (tester) async {
      await pumpScreen(tester);

      reader.emit(DocumentReaderConnecting());
      await tester.pumpAndSettle();

      expect(find.text("Hold it in place"), findsOneWidget);
    }, variant: _androidOnly);

    testWidgets("not found for 6 s: a reminder under the ring, gone again "
        "once it reads", (tester) async {
      await pumpScreen(tester);
      const reminder =
          "Keep your passport flat against the back of your phone.";
      reader.emit(DocumentReaderConnecting());
      await tester.pumpAndSettle();
      expect(find.text(reminder), findsNothing);

      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.text(reminder), findsOneWidget);

      reader.emit(DocumentReaderAuthenticating());
      await tester.pumpAndSettle();
      expect(find.text(reminder), findsNothing);
    }, variant: _androidOnly);
  });

  group("reading", () {
    testWidgets("only the ring, named, with the percentage as its value", (
      tester,
    ) async {
      await pumpScreen(tester);
      final state = DocumentReaderReadingDataGroup(
        dataGroup: "DG2",
        progress: 0.4,
      );
      reader.emit(state);
      await tester.pumpAndSettle();

      expect(find.text("Hold it in place"), findsNothing);
      expect(primaryButton(), findsNothing);
      final ring = tester.getSemantics(
        find.bySemanticsLabel("Reading passport"),
      );
      expect(ring.value, _percent(state));
    }, variant: _androidOnly);

    testWidgets("stalled for 4 s: the reminder; progress takes it away", (
      tester,
    ) async {
      await pumpScreen(tester);
      const reminder =
          "Keep your passport flat against the back of your phone.";
      reader.emit(
        DocumentReaderReadingDataGroup(dataGroup: "DG1", progress: 0.2),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text(reminder), findsOneWidget);

      reader.emit(
        DocumentReaderReadingDataGroup(dataGroup: "DG2", progress: 0.6),
      );
      await tester.pumpAndSettle();
      expect(find.text(reminder), findsNothing);
    }, variant: _androidOnly);
  });

  testWidgets("done: the words, no button", (tester) async {
    await pumpScreen(tester, issuer: WaitingIssuanceIssuer());
    reader.emit(DocumentReaderSuccess());
    await tester.pumpAndSettle();

    expect(find.text("Done"), findsOneWidget);
    expect(find.text("Your passport has been read."), findsOneWidget);
    expect(primaryButton(), findsNothing);
  }, variant: _androidOnly);

  group("NFC off", () {
    testWidgets("Android offers the NFC settings", (tester) async {
      await pumpScreen(tester);

      reader.emit(DocumentReaderNfcUnavailable());
      await tester.pumpAndSettle();

      expect(find.text("Turn on NFC"), findsOneWidget);
      expect(
        find.text("Your phone uses it to read the chip in your passport."),
        findsOneWidget,
      );
      expect(find.text("Open NFC settings"), findsOneWidget);
      expect(cancelButton(), findsNothing);

      await tester.tap(primaryButton().last);
      await tester.pumpAndSettle();
      expect(settingsOpener.opened, 1);
    }, variant: _androidOnly);

    testWidgets("returning from the settings with NFC on carries on", (
      tester,
    ) async {
      await pumpScreen(tester);
      reader.emit(DocumentReaderNfcUnavailable());
      await tester.pumpAndSettle();
      final readsBefore = reader.readCount;

      nfcStatus = NfcStatus.enabled;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      // The read starts after the issuer call and a privacy screen call, which
      // finish on the real event loop.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.text("Turn on NFC"), findsNothing);
      expect(find.text("Hold it in place"), findsOneWidget);
      expect(reader.readCount, readsBefore + 1);
    }, variant: _androidOnly);

    testWidgets("returning from the settings with NFC still off stays", (
      tester,
    ) async {
      await pumpScreen(tester);
      reader.emit(DocumentReaderNfcUnavailable());
      await tester.pumpAndSettle();

      nfcStatus = NfcStatus.disabled;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text("Turn on NFC"), findsOneWidget);
    }, variant: _androidOnly);

    testWidgets("returning from the settings with a failing status check "
        "stays", (tester) async {
      await pumpScreen(tester);
      reader.emit(DocumentReaderNfcUnavailable());
      await tester.pumpAndSettle();

      nfcStatusError = StateError("no NFC status");
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text("Turn on NFC"), findsOneWidget);
    }, variant: _androidOnly);
  });

  group("the message on the iOS NFC sheet", () {
    testWidgets("follows the read, with the percentage while reading", (
      tester,
    ) async {
      await pumpScreen(tester);
      final message = reader.iosMessages!;

      expect(message(DocumentReaderConnecting()), "Hold still");
      final authenticating = DocumentReaderAuthenticating();
      expect(
        message(authenticating),
        "Hold still. Reading the chip: ${_percent(authenticating)}",
      );
      final reading = DocumentReaderReadingDataGroup(
        dataGroup: "DG2",
        progress: 0.4,
      );
      expect(
        message(reading),
        "Hold still. Reading the chip: ${_percent(reading)}",
      );
      expect(message(DocumentReaderSuccess()), "Done");
    }, variant: _iosOnly);
  });

  group("an interrupted read", () {
    const reposition =
        "Take your passport away for a moment, then hold it against the back "
        "again and keep it still.";
    final reading = DocumentReaderReadingDataGroup(
      dataGroup: "DG2",
      progress: 0.4,
    );

    testWidgets("the connection drops while reading: the ring keeps its "
        "progress and asks to hold the passport back; no error", (
      tester,
    ) async {
      await pumpScreen(tester);
      reader.emit(reading);
      await tester.pumpAndSettle();

      reader.emit(DocumentReaderReconnecting(reading));
      await tester.pumpAndSettle();

      expect(find.byType(NfcStageScaffold), findsNothing);
      expect(find.text(reposition), findsOneWidget);
      final ring = tester.getSemantics(
        find.bySemanticsLabel("Reading passport"),
      );
      expect(ring.value, _percent(reading));

      reader.emit(
        DocumentReaderReadingDataGroup(dataGroup: "DG2", progress: 0.6),
      );
      await tester.pumpAndSettle();
      expect(find.text(reposition), findsNothing);
    }, variant: _androidOnly);

    testWidgets("dropped before the chip answered: still the wait for it", (
      tester,
    ) async {
      await pumpScreen(tester);
      reader.emit(DocumentReaderReconnecting(DocumentReaderConnecting()));
      await tester.pumpAndSettle();

      expect(find.text("Hold it in place"), findsOneWidget);
      expect(find.text(reposition), findsNothing);
    }, variant: _androidOnly);

    testWidgets("a read that failed because the chip was lost asks the same, "
        "under Try again", (tester) async {
      await pumpScreen(tester);
      reader.emit(_failed(DocumentReadingError.tagLost));
      await tester.pumpAndSettle();

      expect(find.byType(NfcStageScaffold), findsOneWidget);
      expect(find.text(reposition), findsOneWidget);
      expect(primaryButton(), findsOneWidget);
    }, variant: _androidOnly);

    testWidgets("an unknown failure right after reconnecting asks the same; "
        "one out of the blue does not", (tester) async {
      await pumpScreen(tester);
      reader.emit(DocumentReaderReconnecting(reading));
      await tester.pumpAndSettle();
      reader.emit(_failed(DocumentReadingError.unknown));
      await tester.pumpAndSettle();
      expect(find.text(reposition), findsOneWidget);

      reader.emit(reading);
      await tester.pumpAndSettle();
      reader.emit(_failed(DocumentReadingError.unknown));
      await tester.pumpAndSettle();
      expect(find.byType(NfcStageScaffold), findsOneWidget);
      expect(find.text(reposition), findsNothing);
    }, variant: _androidOnly);

    testWidgets("NFC switched off during the read: Turn on NFC instead of "
        "the error, and the read starts again once it is on", (tester) async {
      await pumpScreen(tester);
      reader.emit(reading);
      await tester.pumpAndSettle();

      nfcStatus = NfcStatus.disabled;
      reader.emit(_failed(DocumentReadingError.unknown));
      await tester.pumpAndSettle();
      expect(find.text("Turn on NFC"), findsOneWidget);
      expect(find.text("Open NFC settings"), findsOneWidget);
      final readsBefore = reader.readCount;

      nfcStatus = NfcStatus.enabled;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.text("Turn on NFC"), findsNothing);
      expect(find.text("Hold it in place"), findsOneWidget);
      expect(reader.readCount, readsBefore + 1);
    }, variant: _androidOnly);

    testWidgets("a failure with a failing NFC check keeps the error", (
      tester,
    ) async {
      await pumpScreen(tester);
      nfcStatusError = StateError("no NFC status");
      reader.emit(_failed(DocumentReadingError.unknown));
      await tester.pumpAndSettle();

      expect(find.text("Turn on NFC"), findsNothing);
      expect(find.byType(NfcStageScaffold), findsOneWidget);
    }, variant: _androidOnly);

    testWidgets("iOS ended the session: the ring keeps its progress, the "
        "words say to hold the passport back, Continue reading carries on", (
      tester,
    ) async {
      await pumpScreen(tester);
      reader.emit(reading);
      await tester.pumpAndSettle();

      reader.emit(DocumentReaderSessionEnded(reading));
      await tester.pumpAndSettle();

      expect(
        find.text("Hold your passport against your phone again"),
        findsOneWidget,
      );
      expect(
        find.text(
          "Your iPhone interrupted the reading. You'll carry on where you "
          "left off.",
        ),
        findsOneWidget,
      );
      final ring = tester.getSemantics(
        find.bySemanticsLabel("Reading passport"),
      );
      expect(ring.value, _percent(reading));
      // Only reading on: the bar's close still stops the flow.
      expect(find.text("Cancel"), findsNothing);

      await tester.tap(find.text("Continue reading"));
      await tester.pumpAndSettle();
      expect(reader.resumes, 1);
    }, variant: _iosOnly);

    testWidgets("iOS keeps NFC for a moment: waiting for it, with Cancel", (
      tester,
    ) async {
      await pumpScreen(tester);
      reader.emit(reading);
      await tester.pumpAndSettle();

      reader.emit(DocumentReaderReconnecting(reading, waitingForNfc: true));
      await tester.pumpAndSettle();

      expect(find.text("Waiting for NFC…"), findsOneWidget);
      expect(
        find.text(
          "Your iPhone will free up NFC shortly. Keep your passport against "
          "your phone.",
        ),
        findsOneWidget,
      );
      expect(find.text("Continue reading"), findsNothing);
      expect(find.text("Cancel"), findsOneWidget);
    }, variant: _iosOnly);

    testWidgets("the iOS sheet asks to hold the passport back while the "
        "reader tries again", (tester) async {
      await pumpScreen(tester);
      final message = reader.iosMessages!;

      expect(message(DocumentReaderReconnecting(reading)), reposition);
      expect(
        message(DocumentReaderReconnecting(DocumentReaderConnecting())),
        "Hold still",
      );
      expect(message(DocumentReaderSessionEnded(reading)), "Hold still");
    }, variant: _iosOnly);
  });

  group("a key the chip refused", () {
    Future<void> pumpTyped(WidgetTester tester) async {
      await h.pump(
        tester,
        issuer: _StubIssuer(),
        reader: () => reader,
        overrides: [
          nfcStatusReaderProvider.overrideWithValue(() async => nfcStatus),
          nfcSettingsOpenerProvider.overrideWithValue(settingsOpener),
        ],
      );
      await h.toChip(tester);
      await tester.pumpAndSettle();
    }

    testWidgets("says the details don't match and offers Go back, not Try "
        "again", (tester) async {
      await pumpScreen(tester);
      reader.emit(_failed(DocumentReadingError.accessKeyRejected));
      await tester.pumpAndSettle();

      expect(find.byType(NfcStageScaffold), findsOneWidget);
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
    }, variant: _androidOnly);

    testWidgets("Go back is where the details were typed, and the same "
        "details are not read again", (tester) async {
      await pumpTyped(tester);
      reader.emit(_failed(DocumentReadingError.accessKeyRejected));
      await tester.pumpAndSettle();
      expect(find.text("The details don't match the chip"), findsOneWidget);
      final reads = reader.readCount;

      await tester.tap(primaryButton().last);
      await tester.pumpAndSettle();

      expect(find.text("The details don't match the chip"), findsNothing);
      expect(find.byKey(const Key("document_nr_input_field")), findsOneWidget);
      expect(reader.readCount, reads);
    }, variant: _androidOnly);
  });

  testWidgets("a failed read is a layout of its own: its picture, the text, "
      "a way to the logs and Try again", (tester) async {
    await pumpScreen(tester);

    reader.emit(
      DocumentReaderFailed(
        error: DocumentReadingError.unknown,
        logs: "log",
        sensitiveLogs: "sensitive log",
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NfcStageScaffold), findsOneWidget);
    // The error's picture in the stage's picture area, 240 square.
    final picture = find.descendant(
      of: find.byKey(const Key("nfc_stage_picture")),
      matching: find.byType(SvgPicture),
    );
    expect(tester.getSize(picture), const Size(240, 240));
    // Try again; the sheet's close is the way out.
    expect(primaryButton(), findsOneWidget);
    expect(cancelButton(), findsNothing);

    await tester.tap(find.text("Show technical details"));
    await tester.pumpAndSettle();
    expect(find.byType(NfcErrorDialog), findsOneWidget);

    // Try again: ready again, and a new read.
    Navigator.of(tester.element(find.byType(NfcErrorDialog))).pop();
    await tester.pumpAndSettle();
    final before = reader.readCount;
    reader.reset();
    await tester.tap(primaryButton());
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(reader.readCount, greaterThan(before));
  }, variant: _androidOnly);

  testWidgets("a failed read on a tablet held sideways: the upright single "
      "column, as the sheet is as narrow as upright", (tester) async {
    await pumpScreen(tester, size: ipadAirSideways);
    reader.emit(
      DocumentReaderFailed(
        error: DocumentReadingError.unknown,
        logs: "log",
        sensitiveLogs: "sensitive log",
      ),
    );
    await tester.pumpAndSettle();
    final picture = tester.getRect(find.byKey(const Key("nfc_stage_picture")));
    final text = tester.getRect(find.byKey(const Key("nfc_stage_text")));
    // The picture above the words, not beside them.
    expect(text.top, greaterThanOrEqualTo(picture.bottom));
    expect(find.byType(SheetPictureCard), findsNothing);
  }, variant: _androidOnly);
}

/// The percentage the stage shows for [state], as vcmrtd weighs it.
String _percent(DocumentReaderState state) =>
    "${(progressForState(state) * 100).round()}%";

DocumentReaderFailed _failed(DocumentReadingError error) =>
    DocumentReaderFailed(error: error, logs: "log", sensitiveLogs: "");

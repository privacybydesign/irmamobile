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
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/nfc_error_dialog.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/nfc_stage_view.dart";

import "support/document_fakes.dart";
import "support/document_sheet_harness.dart";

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

/// The chip read on the stage (`DocumentScanHost`): ready, the read with
/// only the ring, done, NFC off, a failed read, the iOS sheet's words.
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
  }) async {
    final scanned = mrz ?? _mrz;
    await h.pump(
      tester,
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

    testWidgets("iOS waits for one tap on Start, which opens the NFC sheet; "
        "then only the ring", (tester) async {
      await pumpScreen(tester);

      expect(reader.readCount, 0);
      expect(find.text("Ready?"), findsOneWidget);
      expect(
        find.text(
          "Hold your passport against the back of your phone, then tap "
          "Start.",
        ),
        findsOneWidget,
      );
      expect(find.text("Start"), findsOneWidget);

      await tester.tap(primaryButton());
      await tester.pumpAndSettle();
      expect(reader.readCount, 1);

      // The sheet is up: nothing left to start, no words.
      reader.emit(DocumentReaderConnecting());
      await tester.pumpAndSettle();
      expect(primaryButton(), findsNothing);
      expect(find.text("Ready?"), findsNothing);
    }, variant: _iosOnly);

    testWidgets("iOS: the sheet cancelled, Ready? and Start again, which "
        "reads again", (tester) async {
      await pumpScreen(tester);
      await tester.tap(primaryButton());
      await tester.pumpAndSettle();
      reader.emit(DocumentReaderCancelled());
      await tester.pumpAndSettle();

      expect(find.text("Ready?"), findsOneWidget);
      await tester.tap(primaryButton());
      await tester.pumpAndSettle();
      expect(reader.readCount, 2);
    }, variant: _iosOnly);

    testWidgets("a card says to hold the card against the phone", (
      tester,
    ) async {
      await pumpScreen(tester, mrz: _idCardMrz);

      expect(
        find.text(
          "Hold your ID-card against the back of your phone, then tap Start.",
        ),
        findsOneWidget,
      );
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
      await tester.tap(primaryButton());
      await tester.pumpAndSettle();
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
}

/// The percentage the stage shows for [state], as vcmrtd weighs it.
String _percent(DocumentReaderState state) =>
    "${(progressForState(state) * 100).round()}%";

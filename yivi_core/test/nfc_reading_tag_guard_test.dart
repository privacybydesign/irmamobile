import "dart:async";

import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:vcmrtd/extensions.dart";
import "package:vcmrtd/vcmrtd.dart";
import "package:yivi_core/src/models/mrz.dart";
import "package:yivi_core/src/providers/document_reader_providers.dart";
import "package:yivi_core/src/providers/nfc_tag_guard_provider.dart";
import "package:yivi_core/src/providers/passport_issuer_provider.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/nfc_reading_screen.dart";
import "package:yivi_core/src/util/nfc_tag_guard.dart";

import "helpers/document_flow_test_app.dart";

const _guardChannel = MethodChannel("test/nfc_tag_guard");
const _nfcKitChannel = MethodChannel("flutter_nfc_kit/method");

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

/// A reader whose reads the test ends. Everything else is vcmrtd's, so
/// dropping the reader cleans up its NFC session as in the app.
class _ControlledReader extends DocumentReader<PassportData> {
  _ControlledReader(this.log, NfcProvider nfc)
    : super(
        nfc: nfc,
        documentParser: PassportParser(),
        config: DocumentReaderConfig(readIfAvailable: {DataGroups.dg1}),
        dataGroupReader: DataGroupReader(
          nfc,
          "".parseHex(),
          paceAccessKey: DBAKey("", DateTime(1990), DateTime(2030)),
        ),
      );

  final List<String> log;
  Completer<(PassportData, RawDocumentData)?>? _read;

  @override
  Future<(PassportData, RawDocumentData)?> readDocument({
    required IosNfcMessageMapper iosNfcMessages,
    NonceAndSessionId? activeAuthenticationParams,
  }) {
    log.add("read");
    return (_read = Completer()).future;
  }

  void succeed() {
    state = DocumentReaderSuccess();
    _read!.complete((
      _passportData(),
      RawDocumentData(dataGroups: const {}, efSod: ""),
    ));
  }

  void fail() {
    state = DocumentReaderFailed(
      error: .unknown,
      logs: "log",
      sensitiveLogs: "sensitive log",
    );
    _read!.complete(null);
  }
}

/// Starts the read, and fails at issuance, which ends the flow on the
/// screen's error.
class _FailingIssuer implements PassportIssuer {
  @override
  Future<StartValidationResult> startSessionAtPassportIssuer() async =>
      StartValidationResult(
        nonceAndSessionId: NonceAndSessionId(
          nonce: "d4e5f6a7d4e5f6a7",
          sessionId: "4f3c2a1b5e6d7c8f9a0b1c2d3e4f5a6b",
        ),
      );

  @override
  Future<IrmaSessionPointer> startIrmaIssuanceSession(
    RawDocumentData documentDataResult,
    DocumentType docType,
  ) async => throw Exception("issuance stops here in this test");

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

NfcReadingTranslationKeys _translationKeys() {
  const key = "passport.nfc";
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

const _android = TargetPlatformVariant({TargetPlatform.android});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// What the guard asked of the platform, the reads, and the finishes of
  /// flutter_nfc_kit, in order.
  late List<String> log;
  late NfcTagGuard guard;
  late _ControlledReader reader;

  setUp(() {
    log = [];
    guard = NfcTagGuard(channel: _guardChannel);
    reader = _ControlledReader(log, GuardedNfcProvider(guard));
    messenger.setMockMethodCallHandler(_guardChannel, (call) async {
      log.add(call.method);
      return null;
    });
    messenger.setMockMethodCallHandler(_nfcKitChannel, (call) async {
      if (call.method == "finish") log.add("finish");
      return call.method == "getNFCAvailability" ? "available" : "";
    });
    // The read runs inside PrivacyScreen.suspendDuring.
    messenger.setMockMethodCallHandler(
      const MethodChannel("privacy_screen"),
      (call) async => true,
    );
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(_guardChannel, null);
    messenger.setMockMethodCallHandler(_nfcKitChannel, null);
    messenger.setMockMethodCallHandler(
      const MethodChannel("privacy_screen"),
      null,
    );
  });

  Future<void> pumpScreen(WidgetTester tester) => pumpDocumentFlow(
    tester,
    NfcReadingScreen(
      mrz: ScannedPassportMrz(
        documentNumber: "AB1234567",
        countryCode: "NLD",
        dateOfBirth: DateTime(1990, 1, 1),
        dateOfExpiry: DateTime(2030, 12, 31),
      ),
      translationKeys: _translationKeys(),
    ),
    overrides: [
      passportReaderProvider.overrideWith2((mrz) => reader),
      passportIssuerProvider.overrideWithValue(_FailingIssuer()),
      nfcTagGuardProvider.overrideWithValue(guard),
      nfcDoneHoldProvider.overrideWithValue(Duration.zero),
    ],
  );

  testWidgets("the document is ignored from the start, the read takes over, "
      "and after it the document is ignored again", (tester) async {
    await pumpScreen(tester);
    expect(log, ["ignoreTags", "stopIgnoringTags", "read"]);

    reader.fail();
    await tester.pumpAndSettle();
    expect(log, ["ignoreTags", "stopIgnoringTags", "read", "ignoreTags"]);
  }, variant: _android);

  testWidgets("a retry takes over again", (tester) async {
    await pumpScreen(tester);
    reader.fail();
    await tester.pumpAndSettle();
    log.clear();

    await tester.tap(find.byKey(const Key("bottom_bar_primary")));
    await tester.pumpAndSettle();

    // The retry cancels the failed read, which finishes its NFC session once
    // more; the new read starts once the guard stepped aside.
    expect(log, contains("finish"));
    expect(log.sublist(log.lastIndexOf("stopIgnoringTags")), [
      "stopIgnoringTags",
      "read",
    ]);
  }, variant: _android);

  testWidgets("the document stays ignored when the screen drops the reader "
      "for an error after the read", (tester) async {
    await pumpScreen(tester);
    reader.succeed();
    await tester.pumpAndSettle();

    expect(find.text("Show technical details"), findsOneWidget);
    // Dropping the reader finishes its NFC session, which turns all reader
    // mode off; the guard asks for its own again.
    expect(log.sublist(log.lastIndexOf("finish")), ["finish", "ignoreTags"]);
  }, variant: _android);

  testWidgets("leaving the screen gives NFC back to Android", (tester) async {
    await pumpScreen(tester);
    reader.fail();
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    expect(log.where((call) => call != "finish").last, "stopIgnoringTags");
  }, variant: _android);
}

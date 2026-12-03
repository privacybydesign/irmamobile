import "dart:async";
import "dart:typed_data";

import "package:cupertino_ui/cupertino_ui.dart";
import "package:flutter/foundation.dart"
    show TargetPlatform, defaultTargetPlatform;
import "package:flutter_riverpod/misc.dart";
import "package:flutter_test/flutter_test.dart";
import "package:vcmrtd/extensions.dart";
import "package:vcmrtd/vcmrtd.dart";
import "package:yivi_core/src/models/mrz.dart";
import "package:yivi_core/src/providers/document_reader_providers.dart";
import "package:yivi_core/src/providers/passport_issuer_provider.dart";
import "package:yivi_core/src/providers/regula_face_service_provider.dart";

import "../irma_binding.dart";
import "../util.dart";
import "helpers.dart";
import "issuance_helpers.dart";

Future<void> navigateToDrivingLicenceNfcReadingScreen(
  WidgetTester tester,
  IntegrationTestIrmaBinding binding,
  FakeDrivingLicenceReader reader,
  FakePassportIssuer issuer,
) async {
  // Through the Add data sheet, as a user would.
  await openDrivingLicenceInstructionScreen(
    tester,
    binding,
    overrides: [
      drivingLicenceReaderProvider.overrideWith2((mrz) {
        reader.setMrz(mrz);
        return reader;
      }),
      passportIssuerProvider.overrideWithValue(issuer),
    ],
  );

  // "Open camera" on the camera introduction; the camera has no access in
  // these tests, so its fallback shows, with "Enter manually" as its only
  // button.
  await tester.tapAndSettle(find.byKey(const Key("bottom_bar_primary")));
  await tester.tapAndSettle(find.byKey(const Key("bottom_bar_primary")));

  await tester.enterText(
    find.byKey(const Key("driving_licence_mrz_input_field")),
    // Fake MRZ found in Dutch EDL spec
    "D1NLD11234567890AG5R98GT5IN2L4",
  );

  final continueButton = find.byKey(const Key("bottom_bar_primary"));
  await tester.waitFor(continueButton.hitTestable());
  await tester.tapAndSettle(continueButton);

  // The chip introduction; Next reads the chip.
  await nextToChip(tester);
  await tester.pump(const Duration(seconds: 1));
}

Future<void> navigateToIdCardNfcReadingScreen(
  WidgetTester tester,
  IntegrationTestIrmaBinding binding,
  FakePassportReader reader,
  FakePassportIssuer issuer,
) async {
  // Through the Add data sheet, as a user would.
  await openIdCardInstructionScreen(
    tester,
    binding,
    overrides: [
      idCardReaderProvider.overrideWith2((mrz) {
        reader.setMrz(mrz);
        return reader;
      }),
      passportIssuerProvider.overrideWithValue(issuer),
    ],
  );

  // "Open camera" on the camera introduction; the camera has no access in
  // these tests, so its fallback shows, with "Enter manually" as its only
  // button.
  await tester.tapAndSettle(find.byKey(const Key("bottom_bar_primary")));
  await tester.tapAndSettle(find.byKey(const Key("bottom_bar_primary")));

  await tester.enterText(
    find.byKey(const Key("document_nr_input_field")),
    "AB1234567",
  );
  await tester.enterText(
    find.byKey(const Key("passport_dob_field")),
    "1990-01-01",
  );
  await tester.enterText(
    find.byKey(const Key("passport_expiry_date_field")),
    "2030-12-31",
  );

  final continueButton = find.byKey(const Key("bottom_bar_primary"));
  await tester.waitFor(continueButton.hitTestable());
  await tester.tapAndSettle(continueButton);

  // The chip introduction; Next reads the chip.
  await nextToChip(tester);
  await tester.pump(const Duration(seconds: 1));
}

Future<void> navigateToPassportNfcReadingScreen(
  WidgetTester tester,
  IntegrationTestIrmaBinding binding,
  FakePassportReader reader,
  FakePassportIssuer issuer, {
  RegulaFaceService? regulaFaceService,
}) async {
  // Through the Add data sheet, as a user would.
  await openPassportInstructionScreen(
    tester,
    binding,
    overrides: [
      passportReaderProvider.overrideWith2((mrz) {
        reader.setMrz(mrz);
        return reader;
      }),
      passportIssuerProvider.overrideWithValue(issuer),
      if (regulaFaceService != null)
        regulaFaceServiceProvider.overrideWithValue(regulaFaceService),
    ],
  );

  // "Open camera" on the camera introduction; the camera has no access in
  // these tests, so its fallback shows, with "Enter manually" as its only
  // button.
  await tester.tapAndSettle(find.byKey(const Key("bottom_bar_primary")));
  await tester.tapAndSettle(find.byKey(const Key("bottom_bar_primary")));

  await tester.enterText(
    find.byKey(const Key("document_nr_input_field")),
    "AB1234567",
  );
  await tester.enterText(
    find.byKey(const Key("passport_dob_field")),
    "1990-01-01",
  );
  await tester.enterText(
    find.byKey(const Key("passport_expiry_date_field")),
    "2030-12-31",
  );

  final continueButton = find.byKey(const Key("bottom_bar_primary"));
  await tester.waitFor(continueButton.hitTestable());
  await tester.tapAndSettle(continueButton);

  // The chip introduction; Next reads the chip.
  await nextToChip(tester);
  await tester.pump(const Duration(seconds: 1));
}

/// Taps the document in the Add data sheet, then "Add" on its details,
/// which opens its instructions in the sheet.
Future<void> openDocumentScanHost(
  WidgetTester tester,
  IntegrationTestIrmaBinding binding, {
  required String fullCredentialId,
  List<Override> overrides = const [],
}) async {
  await openAddCredentialDetailsScreen(
    tester,
    binding,
    fullCredentialId: fullCredentialId,
    overrides: overrides,
  );
  await tester.tap(find.byKey(const Key("sheet_go_button")));
  await tester.waitFor(find.byKey(const ValueKey("document_stage_intro")));
}

Future<void> openDrivingLicenceInstructionScreen(
  WidgetTester tester,
  IntegrationTestIrmaBinding binding, {
  List<Override> overrides = const [],
}) => openDocumentScanHost(
  tester,
  binding,
  fullCredentialId: "pbdf-staging.pbdf.drivinglicence",
  overrides: overrides,
);

Future<void> openIdCardInstructionScreen(
  WidgetTester tester,
  IntegrationTestIrmaBinding binding, {
  List<Override> overrides = const [],
}) => openDocumentScanHost(
  tester,
  binding,
  fullCredentialId: "pbdf-staging.pbdf.idcard",
  overrides: overrides,
);

Future<void> openPassportInstructionScreen(
  WidgetTester tester,
  IntegrationTestIrmaBinding binding, {
  List<Override> overrides = const [],
}) => openDocumentScanHost(
  tester,
  binding,
  fullCredentialId: "pbdf-staging.pbdf.passport",
  overrides: overrides,
);

/// On the chip introduction (after the camera or typing the details in):
/// Next, to the chip read.
Future<void> nextToChip(WidgetTester tester) async {
  final intro = find.byKey(const ValueKey("document_stage_chipIntro"));
  await tester.waitFor(intro);
  await tester.tapAndSettle(find.byKey(const Key("bottom_bar_primary")));
}

/// Starts the chip read from the chip introduction: Next; then Android
/// starts it by itself, iOS waits for a tap on Start, which opens Apple's
/// NFC sheet.
Future<void> startNfcRead(WidgetTester tester) async {
  if (find
      .byKey(const ValueKey("document_stage_chipIntro"))
      .evaluate()
      .isNotEmpty) {
    await nextToChip(tester);
  }
  await tapNfcStartOnIos(tester);
  await tester.pumpAndSettle();
}

/// On iOS: waits for the chip read's Start ("Ready?") and taps it. On
/// Android nothing: the read starts as it shows and a fake read can be over
/// before a wait sees it; a primary button on screen then is the next
/// step's (Retry, the face check's Start).
Future<void> tapNfcStartOnIos(WidgetTester tester) async {
  if (defaultTargetPlatform != TargetPlatform.iOS) return;
  await tester.waitFor(find.byKey(const ValueKey("document_stage_ready")));
  await tester.tap(find.byKey(const Key("bottom_bar_primary")));
}

class FakePassportIssuer implements PassportIssuer {
  int startSessionCount = 0;
  final String? errorToThrowOnIssuance;

  /// The face verification announcement this issuer makes at session start.
  /// The shared NFC flow runs the face verification step only when an
  /// announcement is present (the issuer decides, never the wallet), so it
  /// defaults to present here to keep the face-path tests on the face path;
  /// pass null to fake an issuer whose policy disables face verification.
  final FaceVerificationConfig? faceVerification;

  /// The [RawDocumentData] passed to the most recent
  /// [startIrmaIssuanceSession] call, so tests can assert the liveness
  /// transaction id (or its absence) was threaded through.
  RawDocumentData? lastIssuedData;

  FakePassportIssuer({
    this.errorToThrowOnIssuance,
    this.faceVerification = const FaceVerificationConfig(
      faceApiUrl: "https://faceapi.fake.yivi.app",
    ),
  });

  @override
  Future<StartValidationResult> startSessionAtPassportIssuer() async {
    startSessionCount += 1;
    return StartValidationResult(
      nonceAndSessionId: NonceAndSessionId(
        nonce: "d4e5f6a7d4e5f6a7",
        sessionId: "4f3c2a1b5e6d7c8f9a0b1c2d3e4f5a6b",
      ),
      faceVerification: faceVerification,
    );
  }

  @override
  Future<IrmaSessionPointer> startIrmaIssuanceSession(
    RawDocumentData passportDataResult,
    DocumentType documentType,
  ) async {
    lastIssuedData = passportDataResult;
    if (errorToThrowOnIssuance != null) {
      throw Exception(errorToThrowOnIssuance);
    }
    final attributes = createMunicipalityPersonalDataAttributes(
      const Locale("en"),
    );
    final session = await createIssuanceSession(attributes: attributes);
    return IrmaSessionPointer(u: session.u, irmaqr: session.irmaqr);
  }

  @override
  Future<VerificationResponse> verifyPassport(
    RawDocumentData passportDataResult,
  ) {
    throw UnimplementedError();
  }

  @override
  Future<VerificationResponse> verifyDrivingLicence(
    RawDocumentData drivingLicenceDataResult,
  ) {
    throw UnimplementedError();
  }
}

// ====================================================================================

/// Fake liveness service that returns a fixed transaction id without touching
/// the native Regula SDK, so the face-verification threading can be exercised
/// in tests.
class FakeRegulaFaceService implements RegulaFaceService {
  FakeRegulaFaceService({this.transactionId = "fake-txn-id", this.error});

  final String? transactionId;
  final Object? error;

  int captureCount = 0;
  String? lastLanguageCode;

  @override
  Future<void> initialize() async {}

  @override
  Future<RegulaLivenessResult> captureLiveness({String? languageCode}) async {
    captureCount += 1;
    lastLanguageCode = languageCode;
    if (error != null) throw error!;
    return RegulaLivenessResult(isLive: true, transactionId: transactionId);
  }
}

// ====================================================================================

class FakeDrivingLicenceReader extends DocumentReader<DrivingLicenceData> {
  FakeDrivingLicenceReader({
    DocumentReaderState? initialState,
    List<DocumentReaderState> statesDuringRead = const [],
    this.readDelayCompleter,
    this.onCancelCompleter,
  }) : _initialState = initialState,
       _statesDuringRead = statesDuringRead,
       super(
         nfc: _FakeNfcProvider(),
         documentParser: DrivingLicenceParser(
           failDg1CategoriesGracefully: true,
         ),
         config: DocumentReaderConfig(
           readIfAvailable: {DataGroups.dg1, DataGroups.dg2, DataGroups.dg15},
         ),
         dataGroupReader: DataGroupReader(
           _FakeNfcProvider(),
           "".parseHex(),
           paceAccessKey: DBAKey("", DateTime.now(), DateTime.now()),
           bacAccessKey: DBAKey("", DateTime.now(), DateTime.now()),
         ),
       );

  @override
  DocumentReaderState build() {
    // The reading screen stops watching this provider while the face
    // verification intro is in front, which would auto-dispose it. The real
    // factory would just build a second reader, but riverpod refuses to
    // re-associate an already-used Notifier instance, and these fakes are
    // handed back by the override every time. Pin the element so the one
    // instance the test asserts on outlives the gap.
    ref.keepAlive();
    ref.onDispose(cancel);
    if (_initialState != null) {
      return _initialState;
    }
    checkNfcAvailability();
    return DocumentReaderPending();
  }

  @override
  Future<void> checkNfcAvailability() async {
    await Future.delayed(Duration.zero);
  }

  final DocumentReaderState? _initialState;
  final List<DocumentReaderState> _statesDuringRead;
  final Completer<void>? readDelayCompleter;
  final Completer<void>? onCancelCompleter;

  bool readCalled = false;
  int readCallCount = 0;
  int cancelCount = 0;
  String? lastDocumentNumber;
  String? lastCountryCode;
  String? lastVersion;
  String? lastRandomData;
  String? lastConfiguration;

  void setMrz(ScannedDrivingLicenceMrz mrz) {
    lastCountryCode = mrz.countryCode;
    lastDocumentNumber = mrz.documentNumber;
    lastVersion = mrz.version;
    lastRandomData = mrz.randomData;
    lastConfiguration = mrz.configuration;
  }

  @override
  Future<(DrivingLicenceData, RawDocumentData)?> readDocument({
    required IosNfcMessageMapper iosNfcMessages,
    NonceAndSessionId? activeAuthenticationParams,
  }) async {
    readCalled = true;
    readCallCount += 1;

    if (state is DocumentReaderNfcUnavailable) {
      return null;
    }

    for (final next in _statesDuringRead) {
      state = next;
      await Future<void>.delayed(Duration(milliseconds: 10));
    }

    if (readDelayCompleter != null) {
      await readDelayCompleter!.future;
    }

    if (state case DocumentReaderSuccess()) {
      return (
        _fakeDrivingLicenceData(),
        RawDocumentData(dataGroups: {}, efSod: ""),
      );
    }

    return null;
  }

  @override
  Future<void> cancel() async {
    if (!ref.mounted) {
      return;
    }
    cancelCount += 1;
    state = DocumentReaderCancelling();
    await Future<void>.delayed(Duration.zero);
    state = DocumentReaderCancelled();
    if (onCancelCompleter != null && !onCancelCompleter!.isCompleted) {
      onCancelCompleter!.complete();
    }
  }

  @override
  void reset() {
    if (!ref.mounted) {
      return;
    }
    super.reset();
  }
}

// ====================================================================================

class FakePassportReader extends DocumentReader<PassportData> {
  FakePassportReader({
    required this.mrzResult,
    DocumentReaderState? initialState,
    List<DocumentReaderState> statesDuringRead = const [],
    this.readDelayCompleter,
    this.onCancelCompleter,
  }) : _initialState = initialState,
       _statesDuringRead = statesDuringRead,
       super(
         nfc: _FakeNfcProvider(),
         documentParser: PassportParser(),
         config: DocumentReaderConfig(
           readIfAvailable: {DataGroups.dg1, DataGroups.dg2, DataGroups.dg15},
         ),
         dataGroupReader: DataGroupReader(
           _FakeNfcProvider(),
           "".parseHex(),
           paceAccessKey: DBAKey("", DateTime.now(), DateTime.now()),
           bacAccessKey: DBAKey("", DateTime.now(), DateTime.now()),
         ),
       );

  @override
  DocumentReaderState build() {
    // The reading screen stops watching this provider while the face
    // verification intro is in front, which would auto-dispose it. The real
    // factory would just build a second reader, but riverpod refuses to
    // re-associate an already-used Notifier instance, and these fakes are
    // handed back by the override every time. Pin the element so the one
    // instance the test asserts on outlives the gap.
    ref.keepAlive();
    ref.onDispose(cancel);
    if (_initialState != null) {
      return _initialState;
    }
    checkNfcAvailability();
    return DocumentReaderPending();
  }

  @override
  Future<void> checkNfcAvailability() async {
    await Future.delayed(Duration.zero);
  }

  final DocumentReaderState? _initialState;
  final List<DocumentReaderState> _statesDuringRead;
  final Completer<void>? readDelayCompleter;
  final Completer<void>? onCancelCompleter;
  final String mrzResult;

  bool readCalled = false;
  int readCallCount = 0;
  int cancelCount = 0;
  String? lastDocumentNumber;
  DateTime? lastBirthDate;
  DateTime? lastExpiryDate;
  String? lastCountryCode;

  void setMrz(ScannedMrz mrz) {
    switch (mrz) {
      case ScannedIdCardMrz():
        lastCountryCode = mrz.countryCode;
        lastExpiryDate = mrz.dateOfExpiry;
        lastBirthDate = mrz.dateOfBirth;
        lastDocumentNumber = mrz.documentNumber;
      case ScannedPassportMrz():
        lastCountryCode = mrz.countryCode;
        lastExpiryDate = mrz.dateOfExpiry;
        lastBirthDate = mrz.dateOfBirth;
        lastDocumentNumber = mrz.documentNumber;
      case ScannedDrivingLicenceMrz():
        throw UnimplementedError();
    }
  }

  @override
  Future<(PassportData, RawDocumentData)?> readDocument({
    required IosNfcMessageMapper iosNfcMessages,
    NonceAndSessionId? activeAuthenticationParams,
  }) async {
    readCalled = true;
    readCallCount += 1;

    if (state is DocumentReaderNfcUnavailable) {
      return null;
    }

    for (final next in _statesDuringRead) {
      state = next;
      await Future<void>.delayed(Duration(milliseconds: 10));
    }

    if (readDelayCompleter != null) {
      await readDelayCompleter!.future;
    }

    if (state case DocumentReaderSuccess()) {
      return (
        _fakePassportData(mrzResult),
        RawDocumentData(dataGroups: {}, efSod: ""),
      );
    }

    return null;
  }

  @override
  Future<void> cancel() async {
    if (!ref.mounted) {
      return;
    }
    cancelCount += 1;
    state = DocumentReaderCancelling();
    await Future<void>.delayed(Duration.zero);
    state = DocumentReaderCancelled();
    if (onCancelCompleter != null && !onCancelCompleter!.isCompleted) {
      onCancelCompleter!.complete();
    }
  }

  @override
  void reset() {
    if (!ref.mounted) {
      return;
    }
    super.reset();
  }
}

class _FakeNfcProvider extends NfcProvider {
  bool _connected = false;

  @override
  Future<void> connect({Duration? timeout, String iosAlertMessage = ""}) async {
    _connected = true;
  }

  @override
  Future<void> disconnect({
    String? iosAlertMessage,
    String? iosErrorMessage,
  }) async {
    _connected = false;
  }

  @override
  bool isConnected() => _connected;

  @override
  Future<void> setIosAlertMessage(String message) async {
    // Do nothing.
  }
}

DrivingLicenceData _fakeDrivingLicenceData() {
  return DrivingLicenceData(
    issuingMemberState: "NLD",
    holderSurname: "Clooney",
    holderOtherName: "George",
    dateOfBirth: "1980-01-10",
    placeOfBirth: "Utrecht",
    dateOfIssue: "2018-10-10",
    dateOfExpiry: "2028-10-10",
    issuingAuthority: "Gemeente Meppel",
    documentNumber: "1234567890",
    photoImageData: Uint8List(0),
    bapInputString: "1234",
    saiType: "1234",
    aaPublicKey: null,
    categories: [],
  );
}

const fakeIdCardMrz =
    "615D5F1F5A493C4E4C44584938353933354638363939393939393939303C3C3C3C3C3C3732303831343846313130383236384E4C443C3C3C3C3C3C3C3C3C3C3C3856414E3C4445523C535445454E3C3C4D415249414E4E453C4C4F55495345";

const fakePassportMrz =
    "615D5F1F5A503C4E4C44584938353933354638363939393939393939303C3C3C3C3C3C3732303831343846313130383236384E4C443C3C3C3C3C3C3C3C3C3C3C3856414E3C4445523C535445454E3C3C4D415249414E4E453C4C4F55495345";

PassportData _fakePassportData(String mrzHex) {
  final p = PassportParser();

  final fakeDg1 = mrzHex.parseHex();
  final mrz = p.parseDG1(fakeDg1)!.mrz;
  return PassportData(
    mrz: mrz,
    photoImageData: Uint8List(0),
    photoImageType: .jpeg2000,
    photoImageWidth: 0,
    photoImageHeight: 0,
  );
}

/// Back in the sheet's own bar: a screen back in the document step.
Future<void> sheetBack(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel("Go back").last);
  await tester.pumpAndSettle();
}

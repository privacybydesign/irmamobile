import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:vcmrtd/vcmrtd.dart";
import "package:yivi_core/src/providers/document_reader_providers.dart";
import "package:yivi_core/src/providers/passport_issuer_provider.dart";
import "package:yivi_core/src/providers/regula_face_service_provider.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/document_flow.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/document_issuance.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/document_scan_host.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/document_sheet_step.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/nfc_reading_screen.dart";
import "package:yivi_core/src/util/test_detection.dart";
import "package:yivi_core/src/widgets/sheet/sheet.dart";

import "support/document_fakes.dart";
import "support/pump_translated.dart";
import "support/test_app.dart";

/// Adding a passport in a sheet as it works today: which screen is on top,
/// the step and the total in the progress, the bar's title, back, the face
/// check and reading again. Phase 7 moves this onto a notifier; these must
/// keep passing.
void main() {
  // The read runs inside PrivacyScreen.suspendDuring, over a method channel.
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel("privacy_screen"),
          (call) async => true,
        );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel("privacy_screen"), null);
  });

  late BuildContext home;
  var backs = 0;

  /// How often the issuer asked for a face check (its intro came on top).
  var faceChecks = 0;

  Future<void> pump(
    WidgetTester tester, {
    PassportIssuer? issuer,
    RegulaFaceService? face,
    Size size = const Size(390, 844),
  }) async {
    backs = faceChecks = 0;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    await pumpTranslated(
      tester,
      ProviderScope(
        overrides: [
          passportReaderProvider.overrideWith2(
            (_) => SucceedingPassportReader(),
          ),
          passportIssuerProvider.overrideWithValue(
            issuer ?? WaitingIssuanceIssuer(),
          ),
          regulaFaceServiceProvider.overrideWithValue(face),
          nfcDoneHoldProvider.overrideWithValue(Duration.zero),
        ],
        child: TestContext(
          child: testApp(
            Builder(
              builder: (context) {
                home = context;
                return const Scaffold(body: Text("home"));
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    showSheet<void>(
      context: home,
      builder: (_) => StatefulBuilder(
        builder: (context, setState) {
          return SheetPages(
            onBack: () => backs++,
            pages: [
              DocumentSheetStep(
                key: const ValueKey("document"),
                type: DocumentType.passport,
                onBack: () => backs++,
              ),
            ],
          );
        },
      ),
    );
    await frames(tester);
    ProviderScope.containerOf(home).listen(
      documentFlowProvider(
        DocumentType.passport,
      ).select((s) => s.top is FaceIntroStep),
      (before, now) {
        if (now && before != true) faceChecks++;
      },
    );
  }

  (int, int)? progress(WidgetTester tester) {
    for (final e
        in find
            .byWidgetPredicate(
              (w) =>
                  w.key is ValueKey<(String, int, int)> &&
                  (w.key! as ValueKey<(String, int, int)>).value.$1 ==
                      "issue_sheet_progress",
            )
            .evaluate()) {
      final v = (e.widget.key! as ValueKey<(String, int, int)>).value;
      return (v.$2, v.$3);
    }
    return null;
  }

  Future<void> manualEntry(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key("bottom_bar_primary")).last);
    await frames(tester);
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
    await frames(tester);
  }

  /// Typed in and Continue: the chip introduction; Start: the chip.
  Future<void> toChip(WidgetTester tester) async {
    await manualEntry(tester);
    await tester.tap(find.byKey(const Key("bottom_bar_primary")).last);
    await frames(tester);
    await tester.tap(find.byKey(const Key("bottom_bar_primary")).last);
    await frames(tester);
  }

  /// The read (on Android it starts by itself) and the issuer's answers.
  Future<void> readChip(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await frames(tester);
    }
  }

  testWidgets("the camera introduction is named after the document, without "
      "the step's progress (its picture is the whole sheet); back leaves the "
      "step", (tester) async {
    await pump(tester);
    expect(progress(tester), isNull);
    expect(find.text("Scan your passport"), findsOneWidget);
    expect(find.bySemanticsLabel("Scan passport"), findsWidgets);
    await tester.tap(find.bySemanticsLabel("Go back").last);
    await frames(tester);
    expect(backs, 1);
  });

  testWidgets("without a camera, Start types it in, without a step progress", (
    tester,
  ) async {
    await pump(tester);
    await manualEntry(tester);
    expect(progress(tester), isNull);
    expect(find.byKey(const Key("document_nr_input_field")), findsOneWidget);
  });

  testWidgets("the details read and Start: the chip on the stage, named for "
      "it, without the step's progress", (tester) async {
    await pump(tester);
    await toChip(tester);
    expect(find.byType(NfcReadingScreen, skipOffstage: false), findsOneWidget);
    expect(find.byType(DocumentScanHost), findsOneWidget);
    expect(progress(tester), isNull);
    expect(find.bySemanticsLabel("Read passport"), findsWidgets);
  });

  testWidgets("a face check: its intro is on the stage, after Done by "
      "itself; Start, the data is fetched (no step progress)", (tester) async {
    await pump(
      tester,
      issuer: WaitingIssuanceIssuer(),
      face: PassingFaceService(),
    );
    await toChip(tester);
    await readChip(tester);
    expect(find.byKey(const ValueKey("document_stage_face")), findsOneWidget);
    expect(faceChecks, 1);
    expect(progress(tester), isNull);
    expect(find.text("Quick face check"), findsOneWidget);
    expect(find.bySemanticsLabel("Face verification"), findsWidgets);

    await tester.tap(find.byKey(const Key("bottom_bar_primary")).last);
    await frames(tester);
    expect(find.byKey(const ValueKey("document_stage_face")), findsNothing);
    expect(find.bySemanticsLabel("Getting your data"), findsWidgets);
    expect(progress(tester), isNull);
  });

  testWidgets("back on the face intro: the chip again, which on Android "
      "reads again by itself and asks again", (tester) async {
    await pump(
      tester,
      issuer: WaitingIssuanceIssuer(),
      face: PassingFaceService(),
    );
    await toChip(tester);
    await readChip(tester);
    expect(find.byKey(const ValueKey("document_stage_face")), findsOneWidget);
    expect(faceChecks, 1);
    await tester.tap(find.bySemanticsLabel("Go back"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // On the chip for a moment.
    expect(find.byType(NfcReadingScreen, skipOffstage: false), findsOneWidget);
    await readChip(tester);
    // Asked again: the intro is back.
    expect(find.byKey(const ValueKey("document_stage_face")), findsOneWidget);
  });

  testWidgets("read again: the chip on top again, the screens after it gone", (
    tester,
  ) async {
    await pump(tester);
    await toChip(tester);
    final before = tester.state(
      find.byType(NfcReadingScreen, skipOffstage: false),
    );
    // What the issue flow does on back from adding it.
    ProviderScope.containerOf(
      home,
    ).read(documentFlowProvider(DocumentType.passport).notifier).readAgain();
    await frames(tester);
    expect(find.byType(NfcReadingScreen, skipOffstage: false), findsOneWidget);
    expect(
      identical(
        tester.state(find.byType(NfcReadingScreen, skipOffstage: false)),
        before,
      ),
      isFalse,
    );
    expect(progress(tester), isNull);
  });

  testWidgets("system back steps back a screen, not out of the step", (
    tester,
  ) async {
    await pump(tester);
    await manualEntry(tester);
    expect(progress(tester), isNull);
    await tester.binding.handlePopRoute();
    await frames(tester);
    expect(progress(tester), isNull);
    expect(find.text("Scan your passport"), findsOneWidget);
    expect(backs, 0);
  });

  testWidgets("typed in: the chip introduction on the same stage, named for "
      "the chip; Start reads it; back from it is the camera introduction", (
    tester,
  ) async {
    await pump(tester);
    await manualEntry(tester);
    await tester.tap(find.byKey(const Key("bottom_bar_primary")).last);
    await frames(tester);
    expect(find.byType(DocumentScanHost), findsOneWidget);
    expect(find.text("Passport behind your phone"), findsOneWidget);
    expect(find.text("Start"), findsOneWidget);
    expect(find.bySemanticsLabel("Read passport"), findsWidgets);
    expect(progress(tester), isNull);

    await tester.tap(find.bySemanticsLabel("Go back").last);
    await frames(tester);
    expect(find.text("Scan your passport"), findsOneWidget);
    expect(backs, 0);
  });

  testWidgets("held sideways: the words in the start column, left-aligned; "
      "the picture's place is the end column", (tester) async {
    await pump(tester, size: const Size(874, 402));
    final title = tester.getRect(find.text("Scan your passport"));
    final picture = tester.getRect(
      find.bySemanticsLabel(RegExp("^Animation: a closed passport")),
    );
    expect(title.left, lessThan(80));
    expect(picture.left, greaterThan(title.right));
    expect(progress(tester), isNull);
  });
}

/// A fixed number of frames: the pictures animate on, so pumpAndSettle
/// would not end.
Future<void> frames(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

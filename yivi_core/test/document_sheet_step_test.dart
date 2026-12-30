import "dart:io";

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
import "package:yivi_core/src/theme/back_swipe_transitions.dart";
import "package:yivi_core/src/util/test_detection.dart";
import "package:yivi_core/src/widgets/buttons/pill_buttons.dart";
import "package:yivi_core/src/widgets/sheet/sheet.dart";

import "support/devices.dart";
import "support/document_fakes.dart";
import "support/pump_translated.dart";
import "support/test_app.dart";
import "support/waits.dart";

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
    Size size = iphone14,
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
    expect(find.byKey(const Key("document_nr_input_field")), findsOneWidget);

    // The fields look as the e-mail and phone fields do.
    final date = find.byKey(const Key("passport_dob_field"));
    final look = tester
        .widget<InputDecorator>(
          find.descendant(of: date, matching: find.byType(InputDecorator)),
        )
        .decoration;
    expect(
      look.contentPadding,
      const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
    );
    expect(
      (look.enabledBorder! as OutlineInputBorder).borderRadius,
      BorderRadius.circular(18),
    );
    // The calendar button in the middle of the field's height.
    final button = tester.getRect(
      find.descendant(of: date, matching: find.byType(YiviIconButton)),
    );
    final field = tester.getRect(date);
    expect(button.center.dy, closeTo(field.center.dy, 0.5));
    expect(button.right, lessThanOrEqualTo(field.right));
  });

  testWidgets("the details read and Start: the chip on the stage, named for "
      "it, without the step's progress", (tester) async {
    await pump(tester);
    await toChip(tester);
    expect(find.byType(NfcReadingScreen, skipOffstage: false), findsOneWidget);
    expect(find.byType(DocumentScanHost), findsOneWidget);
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
    expect(find.text("Quick face check"), findsOneWidget);
    expect(find.bySemanticsLabel("Face verification"), findsWidgets);

    await tester.tap(find.byKey(const Key("bottom_bar_primary")).last);
    await frames(tester);
    expect(find.byKey(const ValueKey("document_stage_face")), findsNothing);
    expect(find.bySemanticsLabel("Getting your data"), findsWidgets);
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
  });

  /// How far the typed-in page is to the right of its place, as a part of
  /// the width; 1 once it is gone.
  final field = find.byKey(const Key("document_nr_input_field"));
  double away(WidgetTester tester, double rest) => field.evaluate().isEmpty
      ? 1
      : (tester.getTopLeft(field).dx - rest) / iphone14.width;

  testWidgets("typing it in slides as the sheet's own pages: as long, on "
      "their curve, without a shadow", (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key("bottom_bar_primary")).last);
    await tester.pump();
    await tester.pump(SheetPages.slideDuration * 0.2);
    expect(find.byType(SheetInnerSlide), findsWidgets);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            ((w.decoration as BoxDecoration).boxShadow ?? const []).any(
              (s) => s.blurRadius == 16,
            ),
      ),
      findsNothing,
    );
    final early = tester.getTopLeft(field).dx;
    await tester.pump(SheetPages.slideDuration * 0.75);
    await tester.pump(SheetPages.slideDuration * 0.05);
    final rest = tester.getTopLeft(field).dx;
    expect(
      (early - rest) / iphone14.width,
      moreOrLessEquals(
        1 - PushCurves.top(reverse: false).transform(0.2),
        epsilon: 0.01,
      ),
    );
    await frames(tester);
    expect(tester.getTopLeft(field).dx, rest);
  });

  testWidgets("going back from typing it in, the page covers the scan from "
      "the first frame", (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key("bottom_bar_primary")).last);
    await frames(tester);
    Color colour() => tester
        .widgetList<ColoredBox>(
          find.ancestor(of: field, matching: find.byType(ColoredBox)),
        )
        .first
        .color;
    expect(colour().a, 0);
    Navigator.of(tester.element(field)).pop();
    // The frame of the tap: the scan under it shows again, nothing has
    // moved yet.
    await tester.pump();
    expect(colour().a, 1);
    await frames(tester);
  });

  testWidgets("the typed-in page swiped back lands on the pages' spring; "
      "before half way it stays, flung a width a second it goes", (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key("bottom_bar_primary")).last);
    await frames(tester);
    final rest = tester.getTopLeft(field).dx;
    // On the label: a field keeps a drag for selecting its text.
    final from = tester.getTopLeft(field) + const Offset(40, -14);
    Future<void> swipe(double dx, double speed) async {
      await tester.timedDragFrom(
        from,
        Offset(dx, 0),
        Duration(milliseconds: (dx / speed * 1000).round()),
      );
      await frames(tester);
    }

    await swipe(150, 200);
    expect(away(tester, rest), 0);

    // Held still past half, then let go: from there on the spring, not at
    // one speed.
    final gesture = await tester.startGesture(from);
    await gesture.moveBy(const Offset(20, 0));
    await gesture.moveBy(const Offset(230, 0));
    await tester.pump();
    final held = away(tester, rest);
    expect(held, moreOrLessEquals(230 / iphone14.width, epsilon: 0.06));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // Critically damped, stiffness 220: 56% of the way is left after 100 ms.
    expect(
      1 - away(tester, rest),
      moreOrLessEquals((1 - held) * 0.564, epsilon: 0.01),
    );
    await frames(tester);
    expect(field, findsNothing);
    expect(backs, 0);

    await tester.tap(find.byKey(const Key("bottom_bar_primary")).last);
    await frames(tester);
    await swipe(100, 350);
    expect(away(tester, rest), 0);
    await swipe(100, 450);
    expect(field, findsNothing);
    expect(backs, 0);
  });

  testWidgets("a swipe on the stage steps back on the pages' rule", (
    tester,
  ) async {
    await pump(tester);
    await manualEntry(tester);
    await tester.tap(find.byKey(const Key("bottom_bar_primary")).last);
    await frames(tester);
    final chip = find.text("Passport behind your phone");
    Future<void> swipe(double dx, double speed) async {
      await tester.timedDragFrom(
        const Offset(60, 500),
        Offset(dx, 0),
        Duration(milliseconds: (dx / speed * 1000).round()),
      );
      await frames(tester);
    }

    await swipe(150, 200);
    expect(chip, findsOneWidget);
    await swipe(100, 350);
    expect(chip, findsOneWidget);
    await swipe(100, 450);
    expect(chip, findsNothing);
    expect(find.text("Scan your passport"), findsOneWidget);
    expect(backs, 0);
  });

  testWidgets("system back steps back a screen, not out of the step", (
    tester,
  ) async {
    await pump(tester);
    await manualEntry(tester);
    await tester.binding.handlePopRoute();
    await frames(tester);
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

    await tester.tap(find.bySemanticsLabel("Go back").last);
    await frames(tester);
    expect(find.text("Scan your passport"), findsOneWidget);
    expect(backs, 0);
  });

  testWidgets("held sideways: the words in the start column, left-aligned; "
      "the picture's place is the end column", (tester) async {
    await pump(tester, size: iphone16ProSideways);
    final title = tester.getRect(find.text("Scan your passport"));
    final picture = tester.getRect(
      find.bySemanticsLabel(RegExp("^Animation: a closed passport")),
    );
    expect(title.left, lessThan(80));
    expect(picture.left, greaterThan(title.right));
  });

  testWidgets("held sideways a whole date fits in its field beside the "
      "other", (tester) async {
    // The real font: the test font is a square for every digit.
    await tester.runAsync(() async {
      final regular = File("fonts/open-sans/OpenSans-Regular.ttf");
      await (FontLoader("Open Sans")..addFont(
            Future.value(ByteData.sublistView(regular.readAsBytesSync())),
          ))
          .load();
    });
    for (final size in [iphone14Sideways, iphone16ProSideways]) {
      await pump(tester, size: size);
      // The camera island at one side, and the same room kept at the other.
      tester.view.padding = const FakeViewPadding(left: 62, right: 62);
      await tester.pump();
      await tester.tap(find.byKey(const Key("bottom_bar_primary")).last);
      await frames(tester);
      final date = find.byKey(const Key("passport_dob_field"));
      await tester.enterText(date, "1990-01-01");
      await frames(tester);
      final editable = tester.widget<EditableText>(
        find.descendant(of: date, matching: find.byType(EditableText)),
      );
      final text = TextPainter(
        text: TextSpan(text: "1990-01-01", style: editable.style),
        textDirection: TextDirection.ltr,
      )..layout();
      final room = tester
          .getSize(
            find.descendant(of: date, matching: find.byType(EditableText)),
          )
          .width;
      // The cursor has its place after the last digit.
      expect(text.width + editable.cursorWidth, lessThanOrEqualTo(room));
      text.dispose();
      await tester.pumpWidget(const SizedBox());
    }
  });
}

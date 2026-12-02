import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:vcmrtd/vcmrtd.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/document_colors.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/document_face.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/document_instruction_illustration.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/document_scan_scene.dart";

import "support/pump_translated.dart";
import "support/test_app.dart";

void main() {
  Future<void> pump(
    WidgetTester tester,
    DocumentType type, {
    bool still = true,
    ThemeMode mode = ThemeMode.light,
  }) async {
    await pumpTranslated(
      tester,
      testApp(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 844),
            disableAnimations: still,
          ),
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 256,
                child: DocumentInstructionIllustration(documentType: type),
              ),
            ),
          ),
        ),
        brightness: mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
      ),
    );
  }

  /// The place in the loop the picture shows, in ms.
  double shownAt(WidgetTester tester) =>
      tester.widget<DocumentScanScene>(find.byType(DocumentScanScene)).ms.value;

  group("the loop", () {
    test("each document runs its own loop", () {
      expect(DocumentScanTimeline.main, 4400);
      // The licence: only the phone's part.
      expect(DocumentScanTimeline.of(DocumentType.drivingLicence).loop, 4400);
      // Rest 1100, turn over 1600, the phone, turn back 1000.
      for (final type in [
        DocumentType.identityCard,
        DocumentType.residencePermit,
      ]) {
        final timeline = DocumentScanTimeline.of(type);
        expect(timeline.lead, 2700);
        expect(timeline.loop, 8100);
      }
      // Rest 1100, quarter turn 1100, open 1500, the phone, close 700,
      // turn back 600.
      final passport = DocumentScanTimeline.of(DocumentType.passport);
      expect(passport.lead, 3700);
      expect(passport.loop, 9400);
    });

    test("the ID card starts front up, is turned over before the phone "
        "comes, and turns back after it has left", () {
      const timeline = DocumentScanTimeline.card;
      DocumentScanFrame at(double ms) => DocumentScanFrame.at(timeline, ms);

      expect(at(0).angle, 0);
      expect(at(1100).angle, 0);
      expect(at(1900).angle, moreOrLessEquals(90));
      expect(at(timeline.lead).angle, 180);
      expect(at(timeline.lead).phoneOpacity, 0);
      expect(at(timeline.end).angle, 180);
      expect(at(timeline.end).phoneOpacity, 0);
      expect(at(timeline.end + 500).angle, moreOrLessEquals(90));
      expect(at(timeline.loop).angle, 0);
    });

    test("the passport rests closed and upright, turns a quarter, then "
        "opens; closes and turns back after the phone has left", () {
      const timeline = DocumentScanTimeline.passport;
      DocumentScanFrame at(double ms) => DocumentScanFrame.at(timeline, ms);

      expect(at(1100).quarterTurn, 0);
      expect(at(1100).angle, 0);
      // The quarter turn is done before the cover lifts.
      expect(at(2200).quarterTurn, 1);
      expect(at(2200).angle, 0);
      expect(at(timeline.lead).angle, 180);
      expect(at(timeline.end).angle, 180);
      expect(at(timeline.end + 700).angle, 0);
      expect(at(timeline.end + 700).quarterTurn, 1);
      expect(at(timeline.loop).quarterTurn, 0);
    });

    test("the phone's part: in, framed, one blue sweep, green, away", () {
      const timeline = DocumentScanTimeline.drivingLicence;
      DocumentScanFrame at(double part) =>
          DocumentScanFrame.at(timeline, DocumentScanTimeline.main * part);

      // It comes in from the side and from above, and ends in its place.
      expect(at(0).phoneOpacity, 0);
      expect(at(0).phoneOffset, const Offset(80, -120));
      expect(at(0.2).phoneOffset, Offset.zero);
      expect(at(0.2).phoneOpacity, 1);
      // The marks close around the document.
      expect(at(0.18).framed, 0);
      expect(at(0.3).framed, 1);
      // One sweep, in blue, from left of the zone to right of it.
      expect(at(0.3).zone.bandOpacity, 0);
      expect(at(0.44).zone.bandOpacity, 0.75);
      expect(at(0.44).zone.bandAt, moreOrLessEquals(0.39));
      expect(at(0.44).zone.color, DocumentColors.scanBlue);
      expect(at(0.58).zone.bandOpacity, moreOrLessEquals(0));
      expect(at(0.8).zone.bandOpacity, 0);
      // Read: green, held.
      expect(at(0.58).read, 0);
      expect(at(0.66).read, 1);
      expect(at(0.66).zone.color, DocumentColors.scanGreen);
      expect(at(0.9).read, 1);
      expect(at(0.9).phoneOpacity, 1);
      // Away: up and out.
      expect(at(0.95).phoneLift, greaterThan(at(0.9).phoneLift));
      expect(at(1).phoneOpacity, 0);
    });
  });

  group("the two sides of a leaf swap when it is edge-on to the viewer", () {
    test("the ID card: front before, back after", () {
      // Edge-on about 51° into the turn in this view, not at 90°.
      expect(DocumentScanScene.cardFrontFacesViewer(0), isTrue);
      expect(DocumentScanScene.cardFrontFacesViewer(50), isTrue);
      expect(DocumentScanScene.cardFrontFacesViewer(52), isFalse);
      expect(DocumentScanScene.cardFrontFacesViewer(90), isFalse);
      expect(DocumentScanScene.cardFrontFacesViewer(180), isFalse);
    });

    test("the passport's cover: outside before, inside after", () {
      // Edge-on about 40° into the swing in this view, not at 90°.
      expect(DocumentScanScene.coverOutsideFacesViewer(0), isTrue);
      expect(DocumentScanScene.coverOutsideFacesViewer(40), isTrue);
      expect(DocumentScanScene.coverOutsideFacesViewer(41), isFalse);
      expect(DocumentScanScene.coverOutsideFacesViewer(90), isFalse);
      expect(DocumentScanScene.coverOutsideFacesViewer(180), isFalse);
    });

    test("a layer flat on the table faces the viewer, turned over it "
        "does not", () {
      expect(DocumentScanScene.facesViewer(Matrix4.identity()), isTrue);
      expect(
        DocumentScanScene.facesViewer(Matrix4.identity()..rotateY(3.14159)),
        isFalse,
      );
    });
  });

  for (final type in DocumentType.values) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets("$type, $mode: the scene fills the picture and stands "
          "still on the read moment when motion is reduced", (tester) async {
        await pump(tester, type, mode: mode);
        // pumpAndSettle would time out on a running loop.
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(DocumentScanScene)),
          DocumentScanScene.size,
        );
        expect(tester.hasRunningAnimations, isFalse);

        final timeline = DocumentScanTimeline.of(type);
        expect(shownAt(tester), moreOrLessEquals(timeline.readAt));
        await tester.pump(const Duration(milliseconds: 1600));
        expect(shownAt(tester), moreOrLessEquals(timeline.readAt));

        // Read: the document in its scanned position, the phone in place,
        // marks and zone green, the check shown.
        final frame = DocumentScanFrame.at(timeline, shownAt(tester));
        expect(frame.angle, 180);
        expect(frame.quarterTurn, 1);
        expect(frame.phoneOpacity, 1);
        expect(frame.phoneOffset, Offset.zero);
        expect(frame.framed, 1);
        expect(frame.read, 1);
        expect(frame.leave, 0);
        expect(frame.zone.color, DocumentColors.scanGreen);
      });
    }
  }

  testWidgets("moving: one loop, which starts again at its end", (
    tester,
  ) async {
    await pump(tester, DocumentType.identityCard, still: false);
    expect(shownAt(tester), 0);
    await tester.pump(const Duration(milliseconds: 3000));
    expect(shownAt(tester), moreOrLessEquals(3000, epsilon: 1));
    await tester.pump(const Duration(milliseconds: 5000));
    expect(shownAt(tester), moreOrLessEquals(8000, epsilon: 1));
    await tester.pump(const Duration(milliseconds: 600));
    expect(shownAt(tester), moreOrLessEquals(500, epsilon: 1));
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets("another document: its own loop, from the start", (tester) async {
    await pump(tester, DocumentType.identityCard, still: false);
    await tester.pump(const Duration(milliseconds: 3000));
    await pump(tester, DocumentType.drivingLicence, still: false);
    expect(shownAt(tester), 0);
    await tester.pump(const Duration(milliseconds: 4500));
    expect(shownAt(tester), moreOrLessEquals(100, epsilon: 1));
  });

  testWidgets("the document drawings stand on their own, at any width", (
    tester,
  ) async {
    await pumpTestApp(
      tester,
      Scaffold(
        body: Wrap(
          children: [
            for (final kind in DocumentFaceKind.values)
              DocumentFace(kind, width: 120, zone: ScanZoneLook.read),
          ],
        ),
      ),
      size: const Size(800, 600),
    );
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(
        find.byWidgetPredicate(
          (w) => w is DocumentFace && w.kind == DocumentFaceKind.passportCover,
        ),
      ),
      const Size(120, 168),
    );
    expect(
      tester
          .getSize(
            find.byWidgetPredicate(
              (w) =>
                  w is DocumentFace && w.kind == DocumentFaceKind.idCardFront,
            ),
          )
          .height,
      moreOrLessEquals(120 * 104 / 164),
    );
  });
}

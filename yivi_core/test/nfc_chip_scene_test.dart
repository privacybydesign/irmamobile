import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:vcmrtd/vcmrtd.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/document_face.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/nfc_chip_scene.dart";

import "support/pump_translated.dart";
import "support/test_app.dart";

const _picture = Rect.fromLTWH(0, 0, 320, 256);

/// Whether [inner] lies within [outer], give or take a rounding error.
bool _within(Rect outer, Rect inner) =>
    inner.left >= outer.left - 1e-6 &&
    inner.top >= outer.top - 1e-6 &&
    inner.right <= outer.right + 1e-6 &&
    inner.bottom <= outer.bottom + 1e-6;

void main() {
  const onTap = NfcChipTimeline.onTap;
  const atOnce = NfcChipTimeline.atOnce;

  NfcChipLayout layoutOf(DocumentType type, NfcChipStart start) =>
      NfcChipLayout(type, start);
  final tapCard = layoutOf(DocumentType.identityCard, NfcChipStart.onTap);
  final onceCard = layoutOf(DocumentType.identityCard, NfcChipStart.atOnce);

  /// Where the document's middle is, behind the phone's, when it lies
  /// against the back.
  double onTheBack(NfcChipLayout layout) =>
      -(NfcChipLayout.phoneThick / 2 + layout.thick / 2 + 0.5);

  group("the loop", () {
    test("each way of starting has its own loop", () {
      // Rest 1100, to the back 2500, round to the front and the tap 3300,
      // the rings 1250, the read 4600, held 1700, back 1600, a pause 300.
      expect(onTap.ringsAt, 6900);
      expect(onTap.readFrom, 8150);
      expect(onTap.readUntil, 12750);
      expect(onTap.loop, 16350);
      // Rest 1100, to the back 2500, the rings 1950, the read 5400, held
      // 1700, back 1600, a pause 300.
      expect(atOnce.ringsAt, NfcChipTimeline.there);
      expect(atOnce.readFrom, 5550);
      expect(atOnce.readUntil, 10950);
      expect(atOnce.loop, 14550);
    });

    test("it starts close and straight from the front, the document on the "
        "left of the phone, both whole", () {
      for (final type in DocumentType.values) {
        for (final start in NfcChipStart.values) {
          final layout = layoutOf(type, start);
          final frame = NfcChipFrame.at(layout, 0);
          expect(frame.view.turn, 0);
          expect(frame.view.tilt, 0);
          expect(frame.view.zoom, 1.14);
          expect(frame.documentDepth, 0);
          final document = layout.documentBounds(frame);
          final phone = layout.phoneBounds(frame);
          expect(document.right, lessThan(phone.left));
          expect(_within(_picture, document), isTrue, reason: "$type $start");
          expect(_within(_picture, phone), isTrue, reason: "$type $start");
          // Empty ring with the waves in it; nothing else going on.
          expect(frame.progress, 0);
          expect(frame.waves, 1);
          expect(frame.percent, 0);
          expect(frame.sheet, 0);
          expect(frame.touch, 0);
        }
      }
    });

    test("each document shows the side it is known by, with its own "
        "thickness", () {
      DocumentFaceKind face(DocumentType type) =>
          layoutOf(type, NfcChipStart.onTap).face;
      expect(face(DocumentType.passport), DocumentFaceKind.passportCover);
      expect(face(DocumentType.identityCard), DocumentFaceKind.idCardFront);
      expect(face(DocumentType.residencePermit), DocumentFaceKind.idCardFront);
      expect(
        face(DocumentType.drivingLicence),
        DocumentFaceKind.drivingLicenceFront,
      );
      expect(layoutOf(DocumentType.passport, NfcChipStart.onTap).thick, 5);
      expect(tapCard.thick, 2);
      // The closed passport stands upright.
      final passport = layoutOf(DocumentType.passport, NfcChipStart.onTap);
      expect(passport.document.height, greaterThan(passport.document.width));
    });

    test("the document travels round well clear of the phone while the view "
        "turns to the side, pauses, then presses straight on without a "
        "bounce", () {
      for (final layout in [tapCard, onceCard]) {
        // Round: behind the phone, 64 clear, seen from the side.
        final round = NfcChipFrame.at(layout, 1100 + 0.6 * 2500);
        expect(round.view.turn, 72);
        expect(round.view.tilt, 12);
        expect(round.view.zoom, moreOrLessEquals(0.88));
        expect(round.document, Offset(0, layout.spotY));
        expect(round.documentDepth, -64);
        // The pause.
        expect(NfcChipFrame.at(layout, 1100 + 0.7 * 2500).documentDepth, -64);
        // The press: straight forward, ever closer, never past the back.
        var last = -64.0;
        for (var ms = 1100 + 0.72 * 2500; ms <= 3600; ms += 10) {
          final frame = NfcChipFrame.at(layout, ms);
          expect(frame.document, Offset(0, layout.spotY));
          expect(frame.documentDepth, greaterThanOrEqualTo(last));
          expect(frame.documentDepth, lessThanOrEqualTo(onTheBack(layout)));
          last = frame.documentDepth;
        }
        expect(
          NfcChipFrame.at(layout, 3600).documentDepth,
          moreOrLessEquals(onTheBack(layout)),
        );
      }
    });

    test("the reading spot is near the top of the back where the read needs "
        "a tap, in the middle where it starts by itself", () {
      expect(tapCard.spotY, -NfcChipLayout.phone.height / 2 + 42);
      expect(onceCard.spotY, -6);
      // The ring: 29 from the top of the screen (4 inside the phone), and
      // in the middle of the screen.
      expect(tapCard.ringY, -NfcChipLayout.phone.height / 2 + 4 + 29 + 23);
      expect(onceCard.ringY, -6);
    });

    test("with a tap: the document is on the back before the tap, the tap "
        "before the sheet, and the rings are done before the progress "
        "starts", () {
      NfcChipFrame at(double ms) => NfcChipFrame.at(tapCard, ms);
      const tapAt = NfcChipTimeline.tapAt;

      // On the back, and the view straight-on with both whole, before the
      // touch mark shows.
      expect(NfcChipTimeline.there, lessThan(tapAt));
      final beforeTap = at(tapAt);
      expect(beforeTap.documentDepth, moreOrLessEquals(onTheBack(tapCard)));
      expect(beforeTap.view.turn, 0);
      expect(beforeTap.view.tilt, 0);
      expect(_within(_picture, tapCard.phoneBounds(beforeTap)), isTrue);
      expect(_within(_picture, tapCard.documentBounds(beforeTap)), isTrue);
      expect(beforeTap.touch, 0);
      expect(beforeTap.buttonDown, 0);
      expect(beforeTap.sheet, 0);

      // The touch mark lands and presses Start; no sheet yet.
      final pressed = at(tapAt + 450);
      expect(pressed.touch, greaterThan(0.9));
      expect(pressed.buttonDown, moreOrLessEquals(1));
      expect(pressed.sheet, 0);

      // Then the sheet slides up, and as it comes the rings go out.
      expect(onTap.sheetAt, greaterThan(tapAt + 250));
      expect(at(onTap.sheetAt).sheet, 0);
      expect(at(onTap.ringsAt).sheet, inExclusiveRange(0, 1));
      expect(at(tapAt + 1250).sheet, 1);
      expect(at(onTap.ringsAt - 1).rings.$1.opacity, 0);
      expect(at(onTap.ringsAt + 100).rings.$1.opacity, greaterThan(0));
      expect(at(onTap.ringsAt + 100).rings.$2.opacity, 0);
      // 0.9 s each, 0.35 s apart.
      expect(at(onTap.ringsAt + 350 + 100).rings.$2.opacity, greaterThan(0));
      expect(at(onTap.ringsAt + 901).rings.$1.opacity, 0);
      expect(at(onTap.ringsAt + 1249).rings.$2.opacity, greaterThan(0));

      // Only when the rings are done the ring on the screen starts to fill.
      for (var ms = 0.0; ms < onTap.readFrom; ms += 25) {
        expect(at(ms).progress, 0);
        expect(at(ms).percent, 0);
      }
      final started = at(onTap.readFrom);
      expect(started.rings.$1.opacity, 0);
      expect(started.rings.$2.opacity, 0);
      expect(started.percent, 1);
      expect(started.waves, 0);
      expect(at(onTap.readFrom + 460).progress, moreOrLessEquals(0.1));
    });

    test("with a tap: the view moves in on the ring part-way through the "
        "read, and the check is held before the sheet goes and the document "
        "leaves", () {
      NfcChipFrame at(double ms) => NfcChipFrame.at(tapCard, ms);
      final whole = tapCard.whole.zoom;
      final close = tapCard.screen.zoom;
      expect(close, greaterThan(whole));

      expect(at(onTap.readFrom + 0.3 * 4600).view.zoom, whole);
      expect(
        at(onTap.readFrom + 0.5 * 4600).view.zoom,
        inExclusiveRange(whole, close),
      );
      expect(at(onTap.readFrom + 0.68 * 4600).view.zoom, close);

      final check = at(onTap.readUntil + 300);
      expect(check.done, 1);
      expect(check.progress, 1);
      expect(check.percent, 0);
      expect(check.sheet, 1);
      expect(at(onTap.leaveAt).done, 1);
      expect(
        at(onTap.leaveAt).documentDepth,
        closeTo(onTheBack(tapCard), 1e-9),
      );

      // Back out: straight off the phone first, then round to the left.
      final off = at(onTap.leaveAt + 0.35 * 1600);
      expect(off.document, Offset(0, tapCard.spotY));
      expect(off.documentDepth, moreOrLessEquals(-64));
      final end = at(onTap.loop);
      final begin = at(0);
      expect(end.document, begin.document);
      expect(end.documentDepth, moreOrLessEquals(0));
      expect(end.view.zoom, moreOrLessEquals(begin.view.zoom));
      expect(end.view.focus, begin.view.focus);
      expect(end.sheet, 0);
      expect(end.progress, 0);
    });

    test("without a tap: never a Start press, a touch mark or a sheet; the "
        "rings go out on contact and the progress starts after them", () {
      NfcChipFrame at(double ms) => NfcChipFrame.at(onceCard, ms);
      for (var ms = 0.0; ms <= atOnce.loop; ms += 50) {
        final frame = at(ms);
        expect(frame.sheet, 0);
        expect(frame.touch, 0);
        expect(frame.buttonDown, 0);
      }
      const there = NfcChipTimeline.there;
      expect(at(there - 1).rings.$1.opacity, 0);
      expect(at(there + 100).rings.$1.opacity, greaterThan(0));
      // 1.3 s each, 0.65 s apart.
      expect(at(there + 600).rings.$2.opacity, 0);
      expect(at(there + 700).rings.$2.opacity, greaterThan(0));
      expect(at(there + 1301).rings.$1.opacity, 0);
      expect(at(there + 1949).rings.$2.opacity, greaterThan(0));
      expect(at(atOnce.readFrom).rings.$2.opacity, 0);
      expect(at(atOnce.readFrom).progress, 0);
      expect(at(atOnce.readFrom + 540).progress, moreOrLessEquals(0.1));

      // The view turns back from 1.3 s after contact, for 2.6 s.
      expect(at(there + 1300).view.turn, 72);
      expect(at(there + 2600).view.turn, inExclusiveRange(0, 72));
      expect(at(there + 3900).view.turn, 0);
    });

    test("the close view keeps the whole document in the picture, and "
        "without a tap the whole phone too", () {
      for (final type in DocumentType.values) {
        for (final start in NfcChipStart.values) {
          final layout = layoutOf(type, start);
          final timeline = layout.timeline;
          final reason = "$type $start";
          // All the way in, at the check, and while really reading.
          for (final frame in [
            for (var ms = timeline.readFrom; ms <= timeline.leaveAt; ms += 50)
              NfcChipFrame.at(layout, ms),
            NfcChipFrame.reading(layout, 0.5),
            NfcChipFrame.still(layout),
          ]) {
            if (frame.view.turn != 0) continue;
            expect(
              _within(_picture, layout.documentBounds(frame)),
              isTrue,
              reason: reason,
            );
            if (start == NfcChipStart.atOnce) {
              expect(
                _within(_picture, layout.phoneBounds(frame)),
                isTrue,
                reason: reason,
              );
            }
          }
          if (start == NfcChipStart.atOnce) {
            // The ring in the middle of the screen, the view on the
            // phone's middle.
            expect(layout.screen.focus, Offset.zero);
          }
        }
      }
    });
  });

  group("standing still and reading", () {
    test("the still wait: straight-on, the document against the back, the "
        "ring empty, Start not tapped and no sheet", () {
      for (final layout in [tapCard, onceCard]) {
        final frame = NfcChipFrame.still(layout);
        expect(frame.view.turn, 0);
        expect(frame.view.tilt, 0);
        expect(frame.document, Offset(0, layout.spotY));
        expect(frame.documentDepth, moreOrLessEquals(onTheBack(layout)));
        expect(frame.progress, 0);
        expect(frame.waves, 1);
        expect(frame.percent, 0);
        expect(frame.sheet, 0);
        expect(frame.touch, 0);
        expect(frame.buttonDown, 0);
        expect(frame.rings.$1.opacity, 0);
        expect(frame.rings.$2.opacity, 0);
        expect(_within(_picture, layout.phoneBounds(frame)), isTrue);
      }
    });

    test("reading: the close view, the document against the back, no "
        "rings, the sheet only where the read starts with a tap, the ring "
        "at the real progress", () {
      for (final layout in [tapCard, onceCard]) {
        final frame = NfcChipFrame.reading(layout, 0.62);
        expect(frame.view.zoom, layout.screen.zoom);
        expect(frame.view.focus, layout.screen.focus);
        expect(frame.view.turn, 0);
        expect(frame.documentDepth, moreOrLessEquals(onTheBack(layout)));
        expect(frame.progress, 0.62);
        expect(frame.percent, 1);
        expect(frame.waves, 0);
        expect(frame.done, 0);
        expect(frame.rings.$1.opacity, 0);
        expect(frame.rings.$2.opacity, 0);
        expect(frame.touch, 0);
        expect(frame.sheet, layout.timeline.needsTap ? 1 : 0);
      }
      final done = NfcChipFrame.reading(tapCard, 1);
      expect(done.done, 1);
      expect(done.percent, 0);
    });
  });

  group("the widget", () {
    Future<void> pump(
      WidgetTester tester, {
      double? progress,
      bool still = false,
      NfcChipStart start = NfcChipStart.onTap,
      Size room = const Size(390, 360),
    }) => pumpTranslated(
      tester,
      testApp(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 844),
            disableAnimations: still,
          ),
          child: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox.fromSize(
                size: room,
                child: Center(
                  child: NfcChipScene(
                    documentType: DocumentType.identityCard,
                    start: start,
                    progress: progress,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    NfcChipSceneState state(WidgetTester tester) =>
        tester.state(find.byType(NfcChipScene));

    testWidgets("the wait runs its loop, and starts again after it", (
      tester,
    ) async {
      await pump(tester);
      expect(state(tester).ms, 0);

      await tester.pump(const Duration(milliseconds: 3600));
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      expect(state(tester).ms, moreOrLessEquals(3600, epsilon: 1));
      expect(state(tester).frame.view.turn, 72);

      await tester.pump(
        Duration(milliseconds: NfcChipTimeline.onTap.loop.round()),
      );
      expect(state(tester).ms, moreOrLessEquals(3600, epsilon: 1));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets("it stands still when asked for less motion, waiting and "
        "reading", (tester) async {
      await pump(tester, still: true);
      await tester.pump(const Duration(seconds: 2));
      expect(tester.binding.transientCallbackCount, 0);
      var frame = state(tester).frame;
      expect(frame.view.zoom, tapCard.whole.zoom);
      expect(frame.documentDepth, moreOrLessEquals(-8));
      expect(frame.progress, 0);
      expect(frame.sheet, 0);

      // No move in between: reading shows at once.
      await pump(tester, still: true, progress: 0.4);
      expect(tester.binding.transientCallbackCount, 0);
      frame = state(tester).frame;
      expect(frame.view.zoom, tapCard.screen.zoom);
      expect(frame.progress, 0.4);
      expect(frame.sheet, 1);
    });

    testWidgets("from waiting to reading it moves in half a second instead "
        "of jumping, then shows the real progress and stops", (tester) async {
      await pump(tester);
      await tester.pump(const Duration(milliseconds: 3600));
      final waiting = state(tester).frame;
      expect(waiting.view.turn, 72);

      await pump(tester, progress: 0.3);
      expect(state(tester).frame.view.turn, 72);
      await tester.pump(const Duration(milliseconds: 250));
      final between = state(tester).frame;
      expect(between.view.turn, inExclusiveRange(0, 72));
      expect(between.progress, inExclusiveRange(0, 0.3));
      expect(between.sheet, inExclusiveRange(0, 1));

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      var frame = state(tester).frame;
      expect(frame.view.turn, 0);
      expect(frame.view.zoom, tapCard.screen.zoom);
      expect(frame.progress, 0.3);
      expect(frame.sheet, 1);
      // Nothing left running: only the progress moves it now.
      expect(tester.binding.transientCallbackCount, 0);

      await pump(tester, progress: 0.75);
      frame = state(tester).frame;
      expect(frame.progress, 0.75);
      expect(frame.view.zoom, tapCard.screen.zoom);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets("it scales to the room it gets, whole, and is left out of "
        "the semantics", (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, still: true);
      expect(tester.getSize(find.byType(NfcChipScene)), NfcChipScene.maxSize);

      await pump(tester, still: true, room: const Size(390, 200));
      expect(tester.getSize(find.byType(NfcChipScene)), const Size(250, 200));
      await pump(tester, still: true, room: const Size(240, 360));
      expect(tester.getSize(find.byType(NfcChipScene)), const Size(240, 192));
      // The words on the drawn phone are part of the picture.
      expect(find.bySemanticsLabel("Start"), findsNothing);
      expect(find.bySemanticsLabel("Scanning"), findsNothing);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  });
}

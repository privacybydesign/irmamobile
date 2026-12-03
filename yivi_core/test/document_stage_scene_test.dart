import "dart:math" as math;

import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:vcmrtd/vcmrtd.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/document_stage_painter.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/document_stage_scene.dart";

/// The stage of the document flow (canvas: "The whole flow"): its loops,
/// their beats, and that everything stays whole between the words and the
/// button.
void main() {
  // The canvas's phone sheet (372 by 769, words 196 and the button 104)
  // and its tablet form sheet (760 by 600, the words' column 304), in units.
  StageScene phone(DocumentType type, ChipStart start) => StageScene(
    type: type,
    device: StageDevice.phone,
    start: start,
    size: const Size(320, 662),
    safe: const EdgeInsets.only(top: 169, bottom: 89),
  );
  StageScene tablet(DocumentType type) => StageScene(
    type: type,
    device: StageDevice.tablet,
    start: ChipStart.atOnce,
    size: const Size(640, 505),
    safe: const EdgeInsets.fromLTRB(256, 52, 12, 19),
  );
  final scenes = [
    for (final type in DocumentType.values) ...[
      for (final start in ChipStart.values) phone(type, start),
      tablet(type),
    ],
  ];
  String name(StageScene s) =>
      "${s.document.face.name}, ${s.device.name}, ${s.start.name}";

  group("the loops", () {
    test("the camera introduction: 9 to 13 s, the beats in order", () {
      for (final s in scenes) {
        expect(s.introLoop, inInclusiveRange(4000, 13000), reason: name(s));
        final beats = s.introBeats;
        for (var i = 1; i < beats.length; i++) {
          expect(beats[i], greaterThanOrEqualTo(beats[i - 1]), reason: name(s));
        }
        expect(beats.last, s.introLoop);
      }
      final passport = phone(DocumentType.passport, ChipStart.onTap);
      expect(passport.introLoop, inInclusiveRange(9000, 13000));
      // 1.2 s standing, then 1.5 s lying down (the passport).
      expect(passport.introBeats.take(2), [1200, 2700]);
    });

    test("the camera introduction opens and ends on the document alone, "
        "standing, from the front", () {
      for (final s in scenes) {
        for (final ms in <double>[0, 600, s.introLoop - 1]) {
          final p = s.intro(ms);
          expect(p[Pose.drx], lessThan(1), reason: "${name(s)} at $ms");
          expect(p[Pose.yaw], closeTo(0, 0.5), reason: name(s));
          expect(p[Pose.pa], 0, reason: name(s));
        }
      }
    });

    test("the scan: the device comes in only right before it, frames, "
        "reads, and leaves", () {
      for (final s in scenes) {
        expect(s.intro(s.introAt(0.05))[Pose.pa], 1);
        expect(s.intro(s.introAt(0.05))[Pose.framed], 0);
        expect(s.intro(s.introAt(0.4))[Pose.framed], closeTo(1, 0.01));
        expect(s.intro(s.introAt(0.4))[Pose.okc], 0);
        expect(s.intro(s.introAt(0.74))[Pose.okc], 1);
        expect(s.intro(s.introAt(0.74))[Pose.chk], 1);
        expect(s.intro(s.introBeats[1] - 1)[Pose.pa], 0, reason: name(s));
      }
    });

    test("the chip introduction: the document goes round, presses on, the "
        "ring fills, and it comes back out", () {
      for (final s in scenes) {
        final t = s.chip;
        expect(t.loop, greaterThan(t.leaveAt));
        expect(s.chipAt(0)[Pose.round], 0);
        expect(s.chipAt(ChipTimes.there)[Pose.press], closeTo(1, 0.001));
        expect(s.chipAt(t.beamAt + 10)[Pose.pulse], 10);
        expect(s.chipAt(t.start - 1)[Pose.p], 0);
        expect(s.chipAt(t.readUntil + 400)[Pose.ok], 1);
        expect(s.chipAt(t.loop - 1)[Pose.round], closeTo(0, 0.001));
      }
      // Start is pressed only where reading starts with a tap.
      final tap = phone(DocumentType.passport, ChipStart.onTap);
      expect(tap.chipAt(ChipTimes.tapAt + 450)[Pose.down], greaterThan(0.9));
      expect(tap.chipAt(ChipTimes.tapAt + 1300)[Pose.sheet], closeTo(1, 0.01));
      final auto = phone(DocumentType.passport, ChipStart.atOnce);
      expect(auto.chipAt(ChipTimes.tapAt + 450)[Pose.down], 0);
      expect(auto.chipAt(ChipTimes.tapAt + 1300)[Pose.sheet], 0);
    });
  });

  test("a card shows exactly one of its sides at every moment of its turn", () {
    final s = phone(DocumentType.identityCard, ChipStart.onTap);
    bool faces(double flip, double side) {
      final p = s.layFramed.copyWith({Pose.flip: flip});
      final m = s.seenFrom(p.view)
        ..translateByDouble(p[Pose.dx], p[Pose.dy], p[Pose.dz], 1)
        ..rotateX(p[Pose.drx] * math.pi / 180)
        ..rotateY((flip + side) * math.pi / 180);
      return DocumentStagePainter.facesViewer(m);
    }

    for (var flip = 0.0; flip <= 180; flip += 2.5) {
      expect(faces(flip, 0) != faces(flip, 180), isTrue, reason: "$flip");
    }
    expect(faces(0, 0), isTrue);
    expect(faces(180, 180), isTrue);
  });

  group("nothing leaves the room between the words and the button", () {
    // The views are fitted with a margin; a point of slack for rounding.
    void inside(StageScene s, StagePose p, String when, {bool device = true}) {
      final area = s.fitArea.inflate(2);
      final doc = s.documentBounds(p);
      expect(
        area.contains(doc.topLeft) && area.contains(doc.bottomRight),
        isTrue,
        reason: "${name(s)} $when: document $doc outside $area",
      );
      if (!device || p[Pose.pa] < 0.5) return;
      final dev = s.deviceBounds(p);
      expect(
        area.contains(dev.topLeft) && area.contains(dev.bottomRight),
        isTrue,
        reason: "${name(s)} $when: device $dev outside $area",
      );
    }

    test("the rest poses", () {
      for (final s in scenes) {
        for (final (moment, p) in [
          ("standing", s.stand),
          ("framed", s.layFramed),
          ("read", s.layRead),
          ("chip start", s.chip0),
          ("chip still", s.chipStill),
          ("ready", s.ready),
          ("done", s.done),
        ]) {
          inside(s, p, moment);
        }
      }
    });

    test("the camera introduction, sampled (the device while it is over "
        "the document)", () {
      for (final s in scenes) {
        for (var ms = 0.0; ms < s.introLoop; ms += 100) {
          final p = s.intro(ms);
          final over = ms > s.introAt(0.22) && ms < s.introAt(0.86);
          inside(s, p, "intro at $ms", device: over);
        }
      }
    });

    test("the chip introduction, sampled", () {
      for (final s in scenes) {
        for (var ms = 0.0; ms < s.chip.loop; ms += 100) {
          inside(s, s.chipAt(ms), "chip at $ms");
        }
      }
    });
  });

  test("the document never passes through the device", () {
    for (final s in scenes) {
      final touch = StageScene.thickness / 2 + s.document.thick / 2;
      void check(StagePose p, String when) {
        // Beside it, with slack for the rounded corners: as it starts round
        // the passport grazes the drawn tablet's side by under 5 units (as
        // on the canvas).
        final across = s.deviceWidth / 2 + s.document.standWidth / 2 - 6;
        if (p[Pose.dx].abs() >= across) return;
        expect(
          p[Pose.dz],
          lessThanOrEqualTo(-touch + 0.1),
          reason: "${name(s)} $when: dz ${p[Pose.dz]} at dx ${p[Pose.dx]}",
        );
      }

      for (var ms = 0.0; ms < s.chip.loop; ms += 20) {
        check(s.chipAt(ms), "chip at $ms");
      }
      for (var ms = 0.0; ms <= ChipTimes.back; ms += 20) {
        check(s.comeOut(s.readyAt(1, read: true), ms), "coming out at $ms");
      }
    }
  });

  group("nothing jumps from one frame to the next", () {
    // At 60 frames a second, through both loops (round the end into the
    // start again) and the moves between pages. The device may only appear
    // or go while it is outside the picture.
    const frame = 16.0;
    const limits = {
      Pose.yaw: 6.0,
      Pose.pitch: 6.0,
      Pose.fx: 14.0,
      Pose.fy: 14.0,
      Pose.fz: 14.0,
      Pose.px: 80.0,
      Pose.py: 14.0,
      Pose.pz: 80.0,
      Pose.prx: 20.0,
      Pose.dx: 24.0,
      Pose.dy: 24.0,
      Pose.dz: 10.0,
      Pose.drx: 20.0,
      Pose.turn: 0.35,
      Pose.open: 60.0,
      Pose.flip: 60.0,
      Pose.round: 0.1,
      Pose.press: 0.2,
      Pose.framed: 0.4,
      Pose.okc: 0.4,
      Pose.chk: 0.4,
      Pose.ray: 0.2,
      Pose.cam: 0.2,
      Pose.flt: 0.3,
      Pose.fle: 1.5,
      Pose.fls: 0.08,
      Pose.pry: 4.0,
      Pose.prz: 0.3,
      Pose.hx: 40.0,
      Pose.ha: 0.3,
      Pose.da: 0.2,
      Pose.flx: 3.0,
      Pose.sel: 0.2,
      Pose.fok: 0.2,
      Pose.hok: 0.2,
      Pose.bo: 0.3,
      Pose.beam: 0.1,
      Pose.ro: 0.5,
      Pose.glow: 0.2,
      Pose.chin: 0.1,
      Pose.blink: 0.4,
    };

    void smooth(
      StageScene s,
      String what,
      StagePose Function(double) at,
      double until,
    ) {
      var before = at(0);
      for (var ms = frame; ms <= until; ms += frame) {
        final now = at(ms);
        for (final MapEntry(key: key, value: limit) in limits.entries) {
          expect(
            (now[key] - before[key]).abs(),
            lessThanOrEqualTo(limit),
            reason:
                "${name(s)} $what at $ms: ${key.name} "
                "${before[key]} -> ${now[key]}",
          );
        }
        expect(
          now[Pose.zoom] / before[Pose.zoom],
          inInclusiveRange(1 / 1.06, 1.06),
          reason: "${name(s)} $what at $ms: zoom",
        );
        if ((now[Pose.pa] - before[Pose.pa]).abs() > 0.1) {
          final seen = s.deviceBounds(now[Pose.pa] > 0.5 ? now : before);
          expect(
            seen.overlaps(Offset.zero & s.size),
            isFalse,
            reason: "${name(s)} $what at $ms: the device pops up in view",
          );
        }
        before = now;
      }
    }

    test("the three loops, round and round", () {
      for (final s in scenes) {
        smooth(s, "intro", s.intro, 2 * s.introLoop);
        smooth(s, "chip", s.chipAt, 2 * s.chip.loop);
        smooth(s, "face", s.faceAt, 2 * StageScene.faceLoop);
      }
    });

    test("the moves between pages, from anywhere in the loop", () {
      for (final s in scenes) {
        for (final from in <double>[0, 1900, s.introAt(0.1), s.introAt(0.5)]) {
          final start = s.intro(from);
          smooth(
            s,
            "into the camera from $from",
            (u) => s.intoCamera(start, u / StageTimes.intoCamera),
            StageTimes.intoCamera,
          );
        }
        smooth(s, "rise", s.rise, s.riseDuration);
        final read = s.readyAt(1, read: true);
        smooth(s, "coming out", (u) => s.comeOut(read, u), ChipTimes.back);
        smooth(
          s,
          "into the face check",
          (u) => s.intoFace(s.done, u / StageScene.faceIn),
          StageScene.faceIn,
        );
      }
    });
  });

  test("the swing up starts from rest: the stage stood still while the "
      "camera's tile went back, so nothing on it sets off at speed", () {
    for (final s in scenes) {
      const frame = 1000 / 60;
      Offset at(StagePose p) => s.deviceBounds(p).center;
      Offset doc(StagePose p) => s.documentBounds(p).center;
      final first = (at(s.rise(frame)) - at(s.layDone)).distance;
      final firstDoc = (doc(s.rise(frame)) - doc(s.layDone)).distance;
      // At most a tenth of a unit in the first frame, where the fastest
      // frame of the swing moves several.
      expect(first, lessThan(0.1), reason: name(s));
      expect(firstDoc, lessThan(0.1), reason: name(s));
      expect(s.rise(frame)[Pose.zoom], closeTo(s.layDone[Pose.zoom], 0.002));
    }
  });

  test("the sight lines: on in the camera introduction's loop; gone once "
      "read, before the device and the view swing up", () {
    for (final s in scenes) {
      expect(s.layFramed[Pose.ray], 1, reason: name(s));
      expect(s.intro(s.introAt(0.74))[Pose.ray], 1, reason: name(s));
      expect(s.layDone[Pose.ray], 0, reason: name(s));
      for (var ms = 0.0; ms < 0.85 * s.riseDuration; ms += 50) {
        expect(s.rise(ms)[Pose.ray], 0, reason: "${name(s)} rise at $ms");
      }
      // Back by its end, where the device stands (and draws none).
      expect(s.rise(s.riseDuration)[Pose.ray], 1, reason: name(s));
      expect(s.rise(s.riseDuration)[Pose.prx], lessThan(1), reason: name(s));
    }
  });

  group("the face check", () {
    test("the loop's beats in order: round to the side, the scan, green, "
        "back over the shoulder, the check on the screen", () {
      for (final s in scenes) {
        final at = s.faceAt;
        expect(at(0)[Pose.yaw], closeTo(StageScene.overYaw, 0.01));
        expect(at(1500)[Pose.yaw], closeTo(0, 0.01));
        expect(at(1200)[Pose.bo], 0);
        expect(at(1600)[Pose.bo], greaterThan(0.9));
        expect(at(2400)[Pose.beam], closeTo(1, 0.001));
        expect(at(3000)[Pose.hok], 0);
        expect(at(3500)[Pose.hok], closeTo(1, 0.001));
        expect(at(3900)[Pose.bo], 0);
        expect(at(4700)[Pose.yaw], closeTo(StageScene.overYaw, 0.01));
        expect(at(5200)[Pose.fok], 1);
        expect(at(6500)[Pose.fok], 0);
        // The device always faces the person; it is the view that turns.
        for (var ms = 0.0; ms < StageScene.faceLoop; ms += 100) {
          expect(at(ms)[Pose.pry], 90);
          expect(at(ms)[Pose.px], s.faceDeviceX);
          expect(at(ms)[Pose.hx], s.headX);
        }
      }
    });

    test("from Done: the document leaves, the person comes in once", () {
      for (final s in scenes) {
        final start = s.intoFace(s.done, 0), end = s.intoFace(s.done, 1);
        expect(start[Pose.da], 1);
        expect(start[Pose.ha], 0);
        expect(end[Pose.da], 0);
        expect(end[Pose.ha], 1);
        expect(end[Pose.pry], 90);
        expect(end[Pose.hx], closeTo(s.headX, 0.001));
        expect(end[Pose.yaw], closeTo(StageScene.overYaw, 0.01));
      }
    });

    test("the person and the device stay whole in both views", () {
      for (final s in scenes) {
        for (final ms in <double>[0, 1500, 2000]) {
          final p = s.faceAt(ms);
          final dev = s.deviceBounds(p);
          final area = s.fitArea.inflate(2);
          expect(
            area.contains(dev.topLeft) && area.contains(dev.bottomRight),
            isTrue,
            reason: "${name(s)} at $ms: $dev outside $area",
          );
        }
      }
    });

    test("the person's drawing at three turns, as on the canvas", () {
      // The canvas's headShape: F(x) = 50 + (x - 50) * (1 - t / 2),
      // G(x, a) = x - a * t.
      const cases = [
        (0.0, 31.0, 44.0, 99.0, 106.0, 8.0),
        (0.5, 35.75, 45.5, 82.0, 87.0, 5.6),
        (1.0, 40.5, 47.0, 65.0, 68.0, 3.2),
      ];
      for (final (t, nose, chin, hair, ear, mouth) in cases) {
        final h = HeadShape(t);
        expect(h.noseTip, Offset(nose, 91));
        expect(h.chin.dx, closeTo(chin, 1e-9));
        expect(h.hairEdge, Offset(hair, 72));
        expect(h.earX, closeTo(ear, 1e-9));
        expect(h.mouthLength, closeTo(mouth, 1e-9));
      }
    });

    test("the device turned to its side is a bar as thick as it, reached "
        "without a jump", () {
      for (final s in scenes) {
        final p0 = s.faceAt(1500).copyWith({Pose.prz: 0});
        double width(double pry) =>
            s.deviceBounds(p0.copyWith({Pose.pry: pry})).width;
        var before = width(60);
        for (var pry = 60.5; pry <= 90; pry += 0.5) {
          final now = width(pry);
          expect((now - before).abs(), lessThan(3), reason: "${name(s)} $pry");
          before = now;
        }
        expect(
          width(90),
          closeTo(StageScene.thickness * p0[Pose.zoom], 0.01),
          reason: name(s),
        );
      }
    });
  });
}

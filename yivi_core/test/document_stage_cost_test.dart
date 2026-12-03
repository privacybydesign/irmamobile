import "dart:typed_data";
import "dart:ui" as ui;

import "package:flutter/rendering.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:vcmrtd/vcmrtd.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/document_stage_painter.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/document_stage_scene.dart";

import "support/document_fakes.dart";
import "support/document_sheet_harness.dart";

/// What the stage costs to paint on the face check introduction and the
/// chip introduction: the expensive operations of a frame (blurs, layers),
/// and the time to record and to rasterise frames over a loop. The numbers
/// are printed; the test holds the face check to what it may use.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final scene = StageScene(
    type: DocumentType.passport,
    device: StageDevice.phone,
    start: ChipStart.onTap,
    size: const Size(320, 662),
    safe: const EdgeInsets.only(top: 169, bottom: 89),
  );
  const look = StageLook(
    dark: false,
    font: TextStyle(fontSize: 8),
    labelFont: TextStyle(fontSize: 8),
    startLabel: "Start",
    sheetTitle: "Ready to scan",
    sheetCancel: "Cancel",
  );
  final size = scene.size / StageScene.unitsPerPoint;

  /// The frames of [loop] ms at 60 a second.
  List<StagePose> frames(StagePose Function(double ms) at, double loop) => [
    for (var ms = 0.0; ms < loop; ms += 1000 / 60) at(ms),
  ];

  _Ops opsOf(StagePose pose) {
    final ops = _Ops();
    DocumentStagePainter(
      scene: scene,
      pose: () => pose,
      look: look,
      now: () => 0,
    ).paint(ops, size);
    return ops;
  }

  Future<void> report(String what, List<StagePose> poses) async {
    // The operations, over the loop: the most of each in a frame.
    var blurs = 0, layers = 0;
    // Each kind of blur or layer: its largest size, and the range of its
    // blur.
    final kinds = <String, (double, double, double, double)>{};
    for (final pose in poses) {
      final ops = opsOf(pose);
      if (ops.blurs.length > blurs) blurs = ops.blurs.length;
      if (ops.layers.length > layers) layers = ops.layers.length;
      for (final (kind, w, h, sigma) in [...ops.blurs, ...ops.layers]) {
        final (mw, mh, lo, hi) = kinds[kind] ?? (0.0, 0.0, sigma, sigma);
        kinds[kind] = (
          w > mw ? w : mw,
          h > mh ? h : mh,
          sigma < lo ? sigma : lo,
          sigma > hi ? sigma : hi,
        );
      }
    }
    final listed = [
      for (final MapEntry(key: kind, value: (w, h, lo, hi)) in kinds.entries)
        "$kind, ${w.isInfinite ? "unbounded" : "up to ${w.round()} x ${h.round()} pt"}"
            "${hi > 0 ? ", sigma ${lo.toStringAsFixed(1)} to ${hi.toStringAsFixed(1)} (its own units)" : ""}",
    ]..sort();
    // Recording, and rasterising at 3x (every third frame).
    final record = <int>[], raster = <int>[];
    final watch = Stopwatch();
    for (var i = 0; i < poses.length; i++) {
      final pose = poses[i];
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(3);
      watch
        ..reset()
        ..start();
      DocumentStagePainter(
        scene: scene,
        pose: () => pose,
        look: look,
        now: () => i * 1000 / 60,
      ).paint(canvas, size);
      final picture = recorder.endRecording();
      record.add(watch.elapsedMicroseconds);
      if (i % 3 == 0) {
        watch
          ..reset()
          ..start();
        final image = await picture.toImage(
          (size.width * 3).round(),
          (size.height * 3).round(),
        );
        await image.toByteData();
        raster.add(watch.elapsedMicroseconds);
        image.dispose();
      }
      picture.dispose();
    }
    String stats(List<int> us) {
      final sorted = [...us]..sort();
      final median = sorted[sorted.length ~/ 2] / 1000;
      final worst = sorted.last / 1000;
      return "median ${median.toStringAsFixed(2)} ms, "
          "worst ${worst.toStringAsFixed(2)} ms";
    }

    // ignore: avoid_print
    print(
      "$what: ${poses.length} frames; per frame at most $blurs blurs and "
      "$layers layers\n  record ${stats(record)}\n  "
      "raster (3x, CPU) ${stats(raster)}\n  "
      "${listed.isEmpty ? "no blur or layer" : listed.join("\n  ")}",
    );
  }

  test("the face check introduction's loop", () async {
    final loop = frames(scene.faceAt, StageScene.faceLoop);
    await report("face check loop", loop);
    // At most the person's layer and, while the success screen fades, the
    // screen's; no blur anywhere.
    for (final pose in loop) {
      final ops = opsOf(pose);
      expect(ops.blurs, isEmpty);
      expect(ops.layers.length, lessThanOrEqualTo(2));
    }
  });

  test("the move from Done into the face check", () async {
    final from = scene.done;
    await report(
      "into the face check",
      frames((ms) => scene.intoFace(from, ms / StageScene.faceIn), 1700),
    );
  });

  group("the face check page in the sheet, moving", () {
    DocumentSheetHarness.mockPrivacyScreen();
    final h = DocumentSheetHarness();

    testWidgets("builds and paints a second", (tester) async {
      await h.pump(
        tester,
        issuer: WaitingIssuanceIssuer(),
        face: PassingFaceService(),
        moving: true,
      );
      await h.toChipDirect(tester, testPassportMrz);
      await h.readChip(tester);
      expect(find.byKey(const ValueKey("document_stage_face")), findsOneWidget);

      final built = <String, int>{};
      final painted = <String, int>{};
      debugOnRebuildDirtyWidget = (element, _) {
        final name = element.widget.runtimeType.toString();
        built[name] = (built[name] ?? 0) + 1;
      };
      debugProfilePaintsEnabled = true;
      debugOnProfilePaint = (renderObject) {
        final name = renderObject.runtimeType.toString();
        painted[name] = (painted[name] ?? 0) + 1;
      };
      // Two seconds at 60 frames a second, over the words changing.
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(microseconds: 16667));
      }
      debugOnRebuildDirtyWidget = null;
      debugOnProfilePaint = null;
      debugProfilePaintsEnabled = false;
      int sum(Map<String, int> m) => m.values.fold(0, (a, b) => a + b);
      String top(Map<String, int> m) =>
          (m.entries.toList()..sort((a, b) => b.value - a.value))
              .take(12)
              .map((e) => "${e.key} ${e.value}")
              .join(", ");
      // ignore: avoid_print
      print(
        "face check page, 2 s: ${sum(built)} widgets built "
        "(${sum(built) ~/ 2} a second), ${sum(painted)} render objects "
        "painted (${sum(painted) ~/ 2} a second)\n  built: ${top(built)}\n  "
        "painted: ${top(painted)}",
      );
    });
  });

  test("the chip introduction's loop", () async {
    await report("chip loop", frames(scene.chipAt, scene.chip.loop));
  });
}

/// A canvas that only notes what a frame asks for: each blur and each
/// layer, with its size in the picture's points.
class _Ops implements Canvas {
  /// What, its width and height in points, and its blur (0 for a layer).
  final blurs = <(String, double, double, double)>[];
  final layers = <(String, double, double, double)>[];
  final _stack = <Matrix4>[Matrix4.identity()];

  Matrix4 get _m => _stack.last;

  (double, double) _size(Rect r) {
    final corners = [
      r.topLeft,
      r.topRight,
      r.bottomLeft,
      r.bottomRight,
    ].map((o) => MatrixUtils.transformPoint(_m, o));
    final xs = corners.map((v) => v.dx), ys = corners.map((v) => v.dy);
    double most(Iterable<double> v) => v.reduce((a, b) => a > b ? a : b);
    double least(Iterable<double> v) => v.reduce((a, b) => a < b ? a : b);
    return (most(xs) - least(xs), most(ys) - least(ys));
  }

  void _paint(String what, Rect bounds, Paint paint) {
    final filter = paint.maskFilter;
    if (filter == null) return;
    final sigma =
        double.tryParse(
          RegExp(r"([0-9.]+)\)$").firstMatch("$filter")?.group(1) ?? "",
        ) ??
        0;
    final (w, h) = _size(bounds);
    blurs.add(("blur: $what", w, h, sigma));
  }

  @override
  void save() => _stack.add(_m.clone());

  @override
  void saveLayer(Rect? bounds, Paint paint) {
    final (w, h) = bounds == null ? (double.infinity, 0.0) : _size(bounds);
    layers.add(("layer", w, h, 0));
    save();
  }

  @override
  void restore() {
    if (_stack.length > 1) _stack.removeLast();
  }

  @override
  int getSaveCount() => _stack.length;

  @override
  void restoreToCount(int count) {
    while (_stack.length > count) {
      _stack.removeLast();
    }
  }

  @override
  void translate(double dx, double dy) => _m.translateByDouble(dx, dy, 0, 1);

  @override
  void scale(double sx, [double? sy]) => _m.scaleByDouble(sx, sy ?? sx, 1, 1);

  @override
  void rotate(double radians) => _m.rotateZ(radians);

  @override
  void transform(Float64List matrix4) =>
      _m.multiply(Matrix4.fromFloat64List(matrix4));

  @override
  void drawRect(Rect rect, Paint paint) => _paint("rect", rect, paint);

  @override
  void drawRRect(RRect rrect, Paint paint) =>
      _paint("rounded rect", rrect.outerRect, paint);

  @override
  void drawOval(Rect rect, Paint paint) => _paint("oval", rect, paint);

  @override
  void drawCircle(Offset c, double radius, Paint paint) =>
      _paint("circle", Rect.fromCircle(center: c, radius: radius), paint);

  @override
  void drawPath(Path path, Paint paint) =>
      _paint("path", path.getBounds(), paint);

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) =>
      _paint("line", Rect.fromPoints(p1, p2), paint);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

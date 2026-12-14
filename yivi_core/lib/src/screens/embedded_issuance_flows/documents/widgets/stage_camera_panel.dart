import "dart:ui" as ui;

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../../theme/yivi_palette.dart";
import "../../../../theme/yivi_space.dart";
import "../../../../util/i18n.dart";
import "../../../../widgets/buttons/pill_buttons.dart";
import "../../../../widgets/text/translated_text.dart";
import "../../../scanner/util/camera_access.dart";
import "document_colors.dart";
import "document_face.dart";
import "document_stage_painter.dart";
import "scene_motion.dart";

/// The camera's picture in the sheet at a moment: first the drawn phone's
/// screen, lifted off the phone, then a rounded panel under the words.
/// Everything is in the page's points.
@immutable
class StagePanel {
  const StagePanel({
    required this.middle,
    required this.size,
    required this.radius,
    required this.ex,
    required this.ey,
    required this.opacity,
    required this.scale,
    required this.preview,
    required this.previewAt,
    required this.previewScale,
    required this.face,
    required this.framed,
    required this.read,
    required this.check,
    required this.marks,
    required this.markWidth,
    required this.markRadius,
    required this.dim,
    required this.cover,
  });

  /// Its middle, its size, its corners, and its two axes (the drawn
  /// screen's slant; straight once it is the panel).
  final Offset middle;
  final Size size;
  final double radius;
  final Offset ex;
  final Offset ey;
  final double opacity;

  /// From the drawn screen's units to points.
  final double scale;

  /// The drawn document on the screen: its opacity, where its middle is
  /// from the panel's middle, how large, and which side.
  final double preview;
  final Offset previewAt;
  final double previewScale;
  final DocumentFaceKind face;

  /// The corner marks closed round the document, turned green, the check.
  final double framed;
  final double read;
  final double check;

  /// The box of the corner marks, their width and their corners.
  final Size marks;
  final double markWidth;
  final double markRadius;

  /// The camera's picture dimmed round the marks, and the dark tile with
  /// the check that covers it once it is read.
  final double dim;
  final double cover;

  /// From the panel's own space (its middle at the origin) to the page.
  Matrix4 get transform => Matrix4.identity()
    ..translateByDouble(middle.dx, middle.dy, 0, 1)
    ..multiply(
      Matrix4(ex.dx, ex.dy, 0, 0, ey.dx, ey.dy, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1),
    );

  /// The panel at rest, where the real camera's picture shows.
  Rect get rect =>
      Rect.fromCenter(center: middle, width: size.width, height: size.height);

  bool get atRest => ex == const Offset(1, 0) && ey == const Offset(0, 1);
}

/// Paints a [StagePanel]: [front] the parts that lie over the real
/// camera's picture (the dim, the marks, the check, the tile), else what is
/// under it (the dark screen and the drawn document).
class StagePanelPainter extends CustomPainter {
  StagePanelPainter(this.panel, {required this.front, super.repaint});

  final StagePanel? Function() panel;
  final bool front;

  @override
  void paint(Canvas canvas, Size size) {
    final p = panel();
    if (p == null || p.opacity <= 0.004) return;
    final box = Rect.fromCenter(
      center: Offset.zero,
      width: p.size.width,
      height: p.size.height,
    );
    final shape = RRect.fromRectAndRadius(box, Radius.circular(p.radius));
    canvas.save();
    canvas.transform(p.transform.storage);
    if (p.opacity < 1) {
      canvas.saveLayer(
        box,
        Paint()..color = Color.fromRGBO(0, 0, 0, p.opacity),
      );
    }
    canvas.clipRRect(shape);
    if (front) {
      _paintFront(canvas, p, box);
    } else {
      _paintBack(canvas, p, box);
    }
    if (p.opacity < 1) canvas.restore();
    canvas.restore();
  }

  void _paintBack(Canvas canvas, StagePanel p, Rect box) {
    canvas.drawRect(
      box,
      Paint()
        ..shader = ui.Gradient.linear(box.topCenter, box.bottomCenter, const [
          DocumentColors.phoneScreenTop,
          DocumentColors.phoneScreenBottom,
        ]),
    );
    if (p.preview <= 0.004) return;
    canvas.save();
    canvas.translate(p.previewAt.dx, p.previewAt.dy);
    canvas.scale(p.previewScale);
    canvas.translate(-p.face.size.width / 2, -p.face.size.height / 2);
    if (p.preview < 1) {
      canvas.saveLayer(
        Offset.zero & p.face.size,
        Paint()..color = Color.fromRGBO(0, 0, 0, p.preview),
      );
    }
    DocumentFaces.paint(canvas, p.face);
    if (p.preview < 1) canvas.restore();
    canvas.restore();
  }

  void _paintFront(Canvas canvas, StagePanel p, Rect box) {
    final marks = Rect.fromCenter(
      center: Offset.zero,
      width: p.marks.width,
      height: p.marks.height,
    );
    if (p.dim > 0) {
      canvas.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(box)
          ..addRRect(RRect.fromRectAndRadius(marks, const Radius.circular(4))),
        Paint()..color = Color.fromRGBO(0, 0, 0, 0.36 * clamp01(p.dim)),
      );
    }
    if (p.framed > 0) {
      paintCornerMarks(
        canvas,
        p.marks,
        Color.lerp(
          const Color(0xFFFFFFFF),
          DocumentColors.scanGreen,
          clamp01(p.read),
        )!.withValues(alpha: clamp01(p.framed)),
        arm: 11 * p.scale,
        width: p.markWidth,
        radius: p.markRadius,
      );
    }
    if (p.check > 0) {
      canvas.save();
      canvas.scale(p.scale * checkPop(p.read));
      paintCheckBadge(canvas, 13, clamp01(p.check));
      canvas.restore();
    }
    if (p.cover > 0) {
      // Once read, the picture is covered by a dark tile that keeps only
      // the check: that tile is what goes back onto the drawn phone, not the
      // real picture.
      final cover = clamp01(p.cover);
      canvas.drawRect(
        box,
        Paint()..color = Color.fromRGBO(22, 27, 34, 0.94 * cover),
      );
      // As the drawn screen it lands on shows it: the green marks and the
      // small check at the same scale, so nothing changes as it lands.
      paintCornerMarks(
        canvas,
        p.marks,
        DocumentColors.scanGreen.withValues(alpha: cover),
        arm: 11 * p.scale,
        width: p.markWidth,
        radius: p.markRadius,
      );
      canvas.save();
      canvas.scale(p.scale);
      paintCheckBadge(canvas, 13, cover);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(StagePanelPainter old) =>
      old.front != front || old.panel != panel;
}

/// Without camera permission, in the camera's panel: what to do, in white,
/// and a way to the settings. The camera looks again when the app comes
/// back.
class CameraPermissionFallback extends ConsumerWidget {
  const CameraPermissionFallback({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = YiviPalette.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(YiviSpace.x24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: YiviSpace.x12,
          children: [
            TranslatedText(
              "mrz_camera_permissions.title",
              isHeader: true,
              textAlign: TextAlign.center,
              style: palette.titleCompact.copyWith(color: Colors.white),
            ),
            TranslatedText(
              "mrz_camera_permissions.content",
              textAlign: TextAlign.center,
              style: palette.lead.copyWith(color: const Color(0xD9FFFFFF)),
            ),
            TextLink(
              label: context.tr("mrz_camera_permissions.open_settings"),
              color: Colors.white,
              onPressed: () =>
                  ref.read(cameraPermissionProvider).openSettings(),
            ),
          ],
        ),
      ),
    );
  }
}

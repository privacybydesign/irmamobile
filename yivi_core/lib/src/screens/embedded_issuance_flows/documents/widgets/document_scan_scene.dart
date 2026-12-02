import "dart:math" as math;
import "dart:ui" as ui;

import "package:material_ui/material_ui.dart";
import "package:vcmrtd/vcmrtd.dart";

import "../../../../theme/yivi_palette.dart";
import "document_colors.dart";
import "document_face.dart";
import "scene_motion.dart";

/// The times of the picture's loop for one kind of document, in ms.
///
/// Every loop has the phone's part ([main]): it comes in, frames the
/// document, reads the lines once, succeeds and lifts away. A document that
/// has to be turned over or opened first rests for [rest], takes its time
/// ([lead] in all), and goes back after the phone has left ([tail]).
class DocumentScanTimeline {
  const DocumentScanTimeline._(this.lead, this.tail);

  /// The licence: its line is on the front, so only the phone's part.
  static const drivingLicence = DocumentScanTimeline._(0, 0);

  /// The ID card and residence permit: at rest front up, turned over in
  /// 1600; turned back in 1000.
  static const card = DocumentScanTimeline._(rest + 1600, 1000);

  /// The passport: at rest closed and upright, a quarter turn in 1100,
  /// opened in 1500; closed in 700 and turned back in 600.
  static const passport = DocumentScanTimeline._(
    rest + _quarterTurn + 1500,
    700 + 600,
  );

  factory DocumentScanTimeline.of(DocumentType type) => switch (type) {
    DocumentType.passport => passport,
    DocumentType.identityCard || DocumentType.residencePermit => card,
    DocumentType.drivingLicence => drivingLicence,
  };

  /// The phone's part.
  static const double main = 4400;

  /// How long a document lies still before it is turned or opened.
  static const double rest = 1100;

  static const double _quarterTurn = 1100;

  /// When the phone's part starts, and how long the way back takes after it.
  final double lead;
  final double tail;

  /// When the phone's part ends.
  double get end => lead + main;

  /// The whole loop.
  double get loop => lead + main + tail;

  /// The moment the picture rests on when it stands still: the lines have
  /// been read, the zone and marks are green and the check shows.
  double get readAt => lead + main * 0.74;
}

/// Everything that moves in the picture at one moment of the loop.
class DocumentScanFrame {
  const DocumentScanFrame._({
    required this.quarterTurn,
    required this.angle,
    required this.phoneOffset,
    required this.phoneLift,
    required this.phoneOpacity,
    required this.framed,
    required this.read,
    required this.leave,
    required this.zone,
  });

  /// The picture at [ms] of [timeline]'s loop.
  factory DocumentScanFrame.at(DocumentScanTimeline timeline, double ms) {
    final lead = timeline.lead;
    final end = timeline.end;
    var quarterTurn = 1.0;
    var angle = 180.0;
    if (identical(timeline, DocumentScanTimeline.passport)) {
      const rest = DocumentScanTimeline.rest;
      const turned = rest + DocumentScanTimeline._quarterTurn;
      quarterTurn =
          seg(ms, rest, turned) - seg(ms, end + 700, end + timeline.tail);
      angle = 180 * (seg(ms, turned, lead) - seg(ms, end, end + 700));
    } else if (identical(timeline, DocumentScanTimeline.card)) {
      angle =
          180 *
          (seg(ms, DocumentScanTimeline.rest, lead) -
              seg(ms, end, end + timeline.tail));
    }

    // The phone's part, 0 to 1: until .18 the phone comes in, until .30 it
    // frames the document, .30 to .58 one sweep, .58 to .66 read, held,
    // from .90 away.
    final t = clamp01((ms - lead) / DocumentScanTimeline.main);
    final arrive = seg(t, 0, 0.2, easeOut);
    final leave = seg(t, 0.9, 1, easeInto);
    final hover = math.sin(math.pi * seg(t, 0.18, 0.9)) * 4;
    final dip = math.sin(math.pi * seg(t, 0.58, 0.68)) * 3;
    final read = seg(t, 0.58, 0.66, easeOut);
    final sweep = (t - 0.3) / 0.28;
    final color = Color.lerp(
      DocumentColors.scanBlue,
      DocumentColors.scanGreen,
      read,
    )!;
    final smooth = clamp01(sweep);
    return DocumentScanFrame._(
      quarterTurn: quarterTurn,
      angle: angle,
      phoneOffset: Offset((1 - arrive) * 80, (1 - arrive) * -120),
      phoneLift: (1 - arrive) * 26 + leave * 40 + hover - dip,
      phoneOpacity: seg(t, 0, 0.1, easeOut) * (1 - seg(t, 0.93, 1)),
      framed: seg(t, 0.18, 0.3, easeOut),
      read: read,
      leave: leave,
      zone: ScanZoneLook(
        color: color,
        tint: 0.08 + 0.2 * read,
        bandAt: -0.22 + 1.22 * smooth * smooth * (3 - 2 * smooth),
        bandOpacity: sweep > 0 && sweep < 1
            ? math.min(1, math.min(sweep / 0.15, (1 - sweep) / 0.15)) * 0.75
            : 0,
      ),
    );
  }

  /// The passport's quarter turn: 0 upright, 1 with its spine across.
  final double quarterTurn;

  /// How far the leaf has swung, in degrees. For the ID card: 0 front up,
  /// 180 back up. For the passport's cover: 0 closed, 180 open.
  final double angle;

  /// How far the phone is from its place over the document: across the
  /// table, and above its hovering height.
  final Offset phoneOffset;
  final double phoneLift;
  final double phoneOpacity;

  /// How far the corner marks have closed around the document (0 to 1).
  final double framed;

  /// How far the zone, the marks and the check have turned to "read".
  final double read;

  /// How far the phone is into lifting away.
  final double leave;

  /// The zone on the table and on the phone's screen.
  final ScanZoneLook zone;
}

/// The instruction picture as a small isometric scene: the document lying on
/// a table, seen from above at an angle, and a phone that comes in over it,
/// frames it between corner marks on its dark camera screen, reads the
/// machine readable lines with one blue sweep, turns everything green with a
/// check and lifts away. An ID card is turned over first (its lines are on
/// the back); a passport is turned a quarter and opened on its photo page.
///
/// Drawn for 320 by 256 at the time [ms] of the document's
/// [DocumentScanTimeline]. Every layer lies in a plane of the same view
/// (orthographic, tilted 55° and turned -35°); the layers are painted back
/// to front. A leaf that turns has two sides, and only the one facing the
/// viewer is drawn, so they swap when the leaf is edge-on.
class DocumentScanScene extends StatelessWidget {
  const DocumentScanScene({
    required this.documentType,
    required this.ms,
    super.key,
  });

  final DocumentType documentType;

  /// The place in the loop, in ms.
  final Animation<double> ms;

  static const Size size = Size(320, 256);

  /// The view: where the table's centre is in the picture, tilted 55° away
  /// and turned 35°.
  static final Matrix4 _view = Matrix4.identity()
    ..translateByDouble(160, 166, 0, 1)
    ..rotateX(55 * degree)
    ..rotateZ(-35 * degree);

  /// The phone, flat, and where its centre hovers over the table's centre.
  static const Size _phone = Size(96, 198);
  static const Offset _phoneAt = Offset(20, -35);
  static const double _phoneHeight = 86;

  /// How thick a card is, and how high the passport's photo page lies.
  static const double _card = 2;
  static const double _book = 4.5;

  /// Whether a layer laid out with [transform] shows its front to the
  /// viewer: its normal points out of the picture.
  static bool facesViewer(Matrix4 transform) => transform.entry(2, 2) > 0;

  /// Whether the ID card shows its front when it has turned [angle] degrees
  /// (else its back shows).
  static bool cardFrontFacesViewer(double angle) =>
      facesViewer(_cardLeaf(angle, angle, _card / 2, Size.zero));

  /// Whether the passport's cover shows its outside when it has opened
  /// [angle] degrees (else its inside shows), with the spine across.
  static bool coverOutsideFacesViewer(double angle) =>
      facesViewer(_coverLeaf(_bookBase(1, 0), angle, 0, Size.zero, 0));

  /// The plane at height [z], with its origin at ([x], [y]) on the table.
  static Matrix4 _plane(double x, double y, double z) =>
      _view.clone()..translateByDouble(x, y, z, 1);

  /// A side of the turning card ([size]): the card lifted as it has swung
  /// [angle], the side turned [turned] degrees and [z] off the card's middle.
  static Matrix4 _cardLeaf(double angle, double turned, double z, Size size) =>
      _plane(0, 0, _card / 2 + math.sin(angle * degree) * 34)
        ..rotateY(turned * degree)
        ..translateByDouble(-size.width / 2, -size.height / 2, z, 1);

  /// The passport's own plane: upright at [quarterTurn] 0, with its spine
  /// across the table's centre at 1. [quarter] is a quarter of its open
  /// height.
  static Matrix4 _bookBase(double quarterTurn, double quarter) =>
      _plane(0, quarter * quarterTurn, 0)
        ..rotateZ(-90 * (1 - quarterTurn) * degree);

  /// A leaf hinged at the spine at height [z], turned [turned] degrees over
  /// it, [down] below the hinge.
  static Matrix4 _coverLeaf(
    Matrix4 base,
    double turned,
    double z,
    Size half,
    double down,
  ) => base.clone()
    ..translateByDouble(0, -half.height / 2, z, 1)
    ..rotateX(turned * degree)
    ..translateByDouble(-half.width / 2, down, 0, 1);

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: size,
        painter: _ScenePainter(
          type: documentType,
          ms: ms,
          dark: YiviPalette.of(context).isDark,
        ),
      ),
    );
  }
}

/// The sizes of one kind of document in the scene, at 1.35 pt per mm (the
/// open passport a little under scale, to fit the picture).
class _Layout {
  const _Layout({
    required this.size,
    required this.face,
    required this.preview,
    required this.pad,
    this.edge,
  });

  static const passport = _Layout(
    size: Size(156, 220),
    face: DocumentFaceKind.passportOpen,
    preview: 0.5,
    pad: Offset(44, 40),
  );
  static const card = _Layout(
    size: Size(116, 73),
    face: DocumentFaceKind.idCardBack,
    preview: 0.64,
    pad: Offset(80, 70),
    edge: DocumentColors.idEdge,
  );
  static const licence = _Layout(
    size: Size(116, 73),
    face: DocumentFaceKind.drivingLicenceFront,
    preview: 0.64,
    pad: Offset(80, 70),
    edge: DocumentColors.licenceEdge,
  );

  /// The document lying on the table.
  final Size size;

  /// The side the camera reads.
  final DocumentFaceKind face;

  /// How large the document is on the phone's screen.
  final double preview;

  /// How much wider and longer than the document the table is.
  final Offset pad;

  /// The colour of a card's side.
  final Color? edge;

  /// From the drawing's own size to the document's size in the scene.
  double get scale => size.width / face.size.width;
}

class _ScenePainter extends CustomPainter {
  _ScenePainter({required this.type, required this.ms, required this.dark})
    : timeline = DocumentScanTimeline.of(type),
      layout = switch (type) {
        DocumentType.passport => _Layout.passport,
        DocumentType.identityCard ||
        DocumentType.residencePermit => _Layout.card,
        DocumentType.drivingLicence => _Layout.licence,
      },
      super(repaint: ms);

  final DocumentType type;
  final Animation<double> ms;
  final bool dark;
  final DocumentScanTimeline timeline;
  final _Layout layout;

  static final ui.Shader _screenFill = ui.Gradient.linear(
    Offset.zero,
    const Offset(0, 190),
    const [DocumentColors.phoneScreenTop, DocumentColors.phoneScreenBottom],
  );

  static const _white = Color(0xFFFFFFFF);

  static void _slab(Canvas canvas, Size size, Color color, [double r = 10]) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(r)),
      Paint()..color = color,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final frame = DocumentScanFrame.at(timeline, ms.value);
    final doc = layout.size;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / DocumentScanScene.size.width);

    final table = Size(doc.width + layout.pad.dx, doc.height + layout.pad.dy);
    enterPlane(
      canvas,
      DocumentScanScene._plane(-table.width / 2, -table.height / 2, 0),
    );
    _slab(
      canvas,
      table,
      dark ? const Color(0xFF262C35) : const Color(0xFFEEF2F6),
      28,
    );
    canvas.restore();

    switch (type) {
      case DocumentType.passport:
        _paintPassport(canvas, frame);
      case DocumentType.identityCard || DocumentType.residencePermit:
        _paintTurningCard(canvas, frame);
      case DocumentType.drivingLicence:
        _paintLyingCard(canvas, frame);
    }
    _paintPhone(canvas, frame);
    canvas.restore();
  }

  /// A side of a document, drawn at the document's size in the scene.
  void _face(Canvas canvas, void Function(Canvas) draw) {
    canvas.scale(layout.scale);
    draw(canvas);
  }

  /// The shadow a leaf throws on what lies under it while it is off the
  /// table.
  void _leafShadow(Canvas canvas, Size size, double opacity) {
    if (opacity <= 0.01) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)),
      Paint()
        ..color = const Color(0xFF0F1623).withValues(alpha: 0.6 * opacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
  }

  /// The licence: a slab on the table with its front up.
  void _paintLyingCard(Canvas canvas, DocumentScanFrame frame) {
    final doc = layout.size;
    final x = -doc.width / 2;
    final y = -doc.height / 2;
    enterPlane(canvas, DocumentScanScene._plane(x, y, 0));
    _slab(canvas, doc, layout.edge!);
    canvas.restore();
    enterPlane(canvas, DocumentScanScene._plane(x, y, DocumentScanScene._card));
    _face(
      canvas,
      (canvas) => DocumentFaces.paint(canvas, layout.face, zone: frame.zone),
    );
    canvas.restore();
  }

  /// The ID card: lifted and turned over sideways, like a page, so its back
  /// ends the right way up.
  void _paintTurningCard(Canvas canvas, DocumentScanFrame frame) {
    final doc = layout.size;
    final a = frame.angle;
    final up = math.sin(a * degree);
    // Under the card: it narrows as the card stands on its edge, and is
    // strongest when the card is highest.
    enterPlane(
      canvas,
      DocumentScanScene._plane(4 * up, 6 * up, 0.3)
        ..scaleByDouble(math.max(0.08, math.cos(a * degree).abs()), 1, 1, 1)
        ..translateByDouble(-doc.width / 2, -doc.height / 2, 0, 1),
    );
    _leafShadow(canvas, doc, 0.55 * up);
    canvas.restore();
    // The card's thickness, seen while it stands on its edge.
    for (final z in const [-0.45, 0.45]) {
      enterPlane(canvas, DocumentScanScene._cardLeaf(a, a, z, doc));
      _slab(canvas, doc, layout.edge!);
      canvas.restore();
    }
    final front = DocumentScanScene._cardLeaf(
      a,
      a,
      DocumentScanScene._card / 2,
      doc,
    );
    if (DocumentScanScene.facesViewer(front)) {
      enterPlane(canvas, front);
      _face(
        canvas,
        (canvas) => DocumentFaces.paint(canvas, DocumentFaceKind.idCardFront),
      );
    } else {
      enterPlane(
        canvas,
        DocumentScanScene._cardLeaf(
          a,
          a - 180,
          DocumentScanScene._card / 2,
          doc,
        ),
      );
      _face(
        canvas,
        (canvas) => DocumentFaces.paint(canvas, layout.face, zone: frame.zone),
      );
    }
    canvas.restore();
  }

  /// The passport as a booklet: its back cover on the table, the block of
  /// pages, the photo page on top, and the front cover that swings open
  /// over the spine.
  void _paintPassport(Canvas canvas, DocumentScanFrame frame) {
    final half = Size(layout.size.width, layout.size.height / 2);
    final q = half.height / 2;
    final a = frame.angle;
    final base = DocumentScanScene._bookBase(frame.quarterTurn, q);
    Matrix4 lower(double inset, double z) =>
        base.clone()
          ..translateByDouble(-half.width / 2 + inset, -q + inset, z, 1);

    enterPlane(canvas, lower(0, 0));
    _slab(canvas, half, DocumentColors.passportBack);
    canvas.restore();
    final pages = Size(half.width - 5, half.height - 5);
    enterPlane(canvas, lower(2.5, 1.5));
    _slab(canvas, pages, DocumentColors.passportPagesLower, 7);
    canvas.restore();
    enterPlane(canvas, lower(2.5, 3));
    _slab(canvas, pages, DocumentColors.passportPagesUpper, 7);
    canvas.restore();
    enterPlane(canvas, lower(0, DocumentScanScene._book));
    _face(
      canvas,
      (canvas) => DocumentFaces.paintPassportDataHalf(canvas, zone: frame.zone),
    );
    canvas.restore();

    // Straight under the cover: it shortens as the cover stands up, and
    // falls behind the spine once the cover is past upright.
    final up = math.sin(a * degree);
    final cos = math.cos(a * degree);
    enterPlane(
      canvas,
      lower(0, a < 90 ? DocumentScanScene._book + 0.3 : 0.4)
        ..translateByDouble(3 * up, 0, 0, 1)
        ..scaleByDouble(1, cos == 0 ? 0.001 : cos, 1, 1),
    );
    _leafShadow(canvas, half, 0.6 * up);
    canvas.restore();

    // The cover: hinged at the spine, as high as the pages when closed,
    // down on the table when open.
    final hinge =
        DocumentScanScene._book + 1 - (DocumentScanScene._book - 0.4) * a / 180;
    enterPlane(
      canvas,
      DocumentScanScene._coverLeaf(base, a, hinge - 0.9, half, 0),
    );
    _slab(canvas, half, DocumentColors.passportBack);
    canvas.restore();
    final outside = DocumentScanScene._coverLeaf(base, a, hinge, half, 0);
    if (DocumentScanScene.facesViewer(outside)) {
      enterPlane(canvas, outside);
      _face(canvas, DocumentFaces.paintPassportCoverHalf);
    } else {
      enterPlane(
        canvas,
        DocumentScanScene._coverLeaf(base, a - 180, hinge, half, -half.height),
      );
      _face(canvas, DocumentFaces.paintPassportInsideHalf);
    }
    canvas.restore();
  }

  /// The phone: its shadow on the table, its side, its body and its camera
  /// screen with the document between the corner marks.
  void _paintPhone(Canvas canvas, DocumentScanFrame frame) {
    final opacity = frame.phoneOpacity;
    if (opacity <= 0) return;
    const phone = DocumentScanScene._phone;
    final x =
        DocumentScanScene._phoneAt.dx + frame.phoneOffset.dx - phone.width / 2;
    final y =
        DocumentScanScene._phoneAt.dy + frame.phoneOffset.dy - phone.height / 2;
    final z = DocumentScanScene._phoneHeight + frame.phoneLift;
    final shape = RRect.fromRectAndRadius(
      Offset.zero & phone,
      const Radius.circular(20),
    );

    // The shadow: small, and lighter the higher the phone is.
    final shade = opacity * (0.55 - frame.phoneLift / 300);
    if (shade > 0) {
      enterPlane(canvas, DocumentScanScene._plane(x + 5, y + 7, 0.5));
      canvas.drawRRect(
        shape,
        Paint()
          ..color = (dark ? const Color(0xFF000000) : const Color(0xFF141E2D))
              .withValues(alpha: (dark ? 0.6 : 0.3) * shade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
      canvas.restore();
    }

    // The side and the body fade in and out each on their own, as on the
    // canvas.
    enterPlane(canvas, DocumentScanScene._plane(x, y, z - 6));
    canvas.drawRRect(
      shape,
      Paint()..color = DocumentColors.phoneEdge.withValues(alpha: opacity),
    );
    canvas.restore();

    final fading = opacity < 1;
    if (fading) {
      canvas.saveLayer(
        null,
        Paint()..color = _white.withValues(alpha: opacity),
      );
    }
    enterPlane(canvas, DocumentScanScene._plane(x, y, z));
    canvas.drawRRect(shape, Paint()..color = DocumentColors.phoneBody);
    if (dark) {
      // A thin light rim, so the phone does not sink into the background.
      canvas.drawRRect(
        shape.deflate(0.5),
        Paint()
          ..color = const Color(0x2EFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
    // The screen: dark, like the camera screen, in both themes.
    const screen = Rect.fromLTWH(4, 4, 88, 190);
    canvas.clipRRect(
      RRect.fromRectAndRadius(screen, const Radius.circular(16)),
    );
    canvas.translate(screen.left, screen.top);
    canvas.drawRect(Offset.zero & screen.size, Paint()..shader = _screenFill);
    canvas.translate(screen.width / 2, screen.height / 2);

    // What the camera sees: the document slides into view as the phone
    // arrives.
    final s = layout.preview;
    canvas.save();
    canvas.translate(
      -frame.phoneOffset.dx * s * 0.8,
      -frame.phoneOffset.dy * s * 0.8,
    );
    canvas.scale(s * layout.scale);
    canvas.translate(-layout.face.size.width / 2, -layout.face.size.height / 2);
    DocumentFaces.paint(canvas, layout.face, zone: frame.zone);
    canvas.restore();

    if (frame.framed > 0) {
      canvas.save();
      canvas.scale(1.25 - 0.25 * frame.framed);
      _paintMarks(
        canvas,
        Size(layout.size.width * s + 10, layout.size.height * s + 10),
        Color.lerp(
          _white,
          DocumentColors.scanGreen,
          frame.read,
        )!.withValues(alpha: frame.framed),
      );
      canvas.restore();
    }

    final check = frame.read * (1 - frame.leave);
    if (check > 0) {
      canvas.scale(
        0.5 + 0.5 * frame.read + 0.15 * math.sin(math.pi * frame.read),
      );
      _paintCheck(canvas, check);
    }
    canvas.restore();
    if (fading) canvas.restore();
  }

  /// Four corner marks at the corners of a box of [size] around the origin.
  static void _paintMarks(Canvas canvas, Size size, Color color) {
    const arm = 13.0;
    const r = 2.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final w = size.width / 2 - 1;
    final h = size.height / 2 - 1;
    final path = Path();
    // Each corner: along one edge, round the corner, along the other.
    for (final (dx, dy) in const [
      (1.0, 1.0),
      (-1.0, 1.0),
      (1.0, -1.0),
      (-1.0, -1.0),
    ]) {
      final x = -dx * w;
      final y = -dy * h;
      path
        ..moveTo(x, y + dy * (arm - 1))
        ..lineTo(x, y + dy * r)
        ..quadraticBezierTo(x, y, x + dx * r, y)
        ..lineTo(x + dx * (arm - 1), y);
    }
    canvas.drawPath(path, paint);
  }

  static final Path _tick = Path()
    ..moveTo(-4, 0.4)
    ..relativeLineTo(2.7, 2.7)
    ..lineTo(4, -2.4);

  /// The green badge with a check, around the origin.
  static void _paintCheck(Canvas canvas, double opacity) {
    canvas.drawCircle(
      const Offset(0, 2),
      13,
      Paint()
        ..color = const Color(0xFF000000).withValues(alpha: 0.3 * opacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawCircle(
      Offset.zero,
      13,
      Paint()..color = DocumentColors.scanGreen.withValues(alpha: opacity),
    );
    canvas.drawPath(
      _tick,
      Paint()
        ..color = _white.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.type != type || old.ms != ms || old.dark != dark;
}

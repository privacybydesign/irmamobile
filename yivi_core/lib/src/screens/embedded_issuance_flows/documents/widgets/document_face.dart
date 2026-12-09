import "dart:ui" as ui;

import "package:material_ui/material_ui.dart";

import "../../../../../package_name.dart";
import "document_colors.dart";

/// The flat drawings of the documents: one side of a card, or the passport
/// open or closed.
enum DocumentFaceKind {
  /// The front of an ID card or residence permit: a title line, the photo
  /// and text lines. 164 by 104.
  idCardFront(Size(164, 104)),

  /// Its back: text lines, the chip and the three machine readable lines at
  /// the bottom. 164 by 104.
  idCardBack(Size(164, 104)),

  /// The front of a driving licence: the photo, text lines and the single
  /// machine readable line at the bottom. 164 by 104.
  drivingLicenceFront(Size(164, 104)),

  /// The passport lying open with its spine across: a nearly empty page
  /// above, the photo page with the two machine readable lines below.
  /// 140 by 200.
  passportOpen(Size(140, 200)),

  /// The closed passport upright, its spine on the left: a generic cover
  /// without words or a country's arms. 100 by 140.
  passportCover(Size(100, 140));

  const DocumentFaceKind(this.size);

  /// The size the drawing is made for.
  final Size size;
}

/// How the machine readable zone looks at a moment of the scan: its colour
/// (outline, tint and band), how strong the tint is, and where the band that
/// sweeps over it is.
class ScanZoneLook {
  const ScanZoneLook({
    required this.color,
    this.tint = 0.08,
    this.bandAt = 0,
    this.bandOpacity = 0,
  });

  /// Outlined in blue, before the camera has read it.
  static const waiting = ScanZoneLook(color: DocumentColors.scanBlue);

  /// Green: read.
  static const read = ScanZoneLook(color: DocumentColors.scanGreen, tint: 0.28);

  final Color color;

  /// The opacity of the fill inside the outline.
  final double tint;

  /// The band's left edge as a share of the zone's width (-0.22 is just
  /// left of it, 1 just right of it), and its opacity.
  final double bandAt;
  final double bandOpacity;

  @override
  bool operator ==(Object other) =>
      other is ScanZoneLook &&
      other.color == color &&
      other.tint == tint &&
      other.bandAt == bandAt &&
      other.bandOpacity == bandOpacity;

  @override
  int get hashCode => Object.hash(color, tint, bandAt, bandOpacity);
}

/// A document drawn flat and front-on, [width] wide (its height follows from
/// the drawing's shape), without a table or a shadow. Its colours are the
/// same in both themes, like the real things.
class DocumentFace extends StatelessWidget {
  const DocumentFace(
    this.kind, {
    this.width,
    this.zone = ScanZoneLook.waiting,
    super.key,
  });

  final DocumentFaceKind kind;

  /// How wide to draw it; the size it was made for when left out.
  final double? width;

  /// The look of the machine readable zone, on the faces that have one.
  final ScanZoneLook zone;

  @override
  Widget build(BuildContext context) {
    final width = this.width ?? kind.size.width;
    return CustomPaint(
      size: Size(width, width * kind.size.height / kind.size.width),
      painter: DocumentFacePainter(kind, zone: zone),
    );
  }
}

/// Paints a [DocumentFaceKind] scaled to the width it is given.
class DocumentFacePainter extends CustomPainter {
  const DocumentFacePainter(this.kind, {this.zone = ScanZoneLook.waiting});

  final DocumentFaceKind kind;
  final ScanZoneLook zone;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / kind.size.width);
    DocumentFaces.paint(canvas, kind, zone: zone);
    canvas.restore();
  }

  @override
  bool shouldRepaint(DocumentFacePainter old) =>
      old.kind != kind || old.zone != zone;
}

/// The drawings themselves, for painters that place them in a scene. Each
/// paints from the origin at the size its [DocumentFaceKind] names; scale
/// the canvas to draw it at another size.
class DocumentFaces {
  DocumentFaces._();

  /// The size of half the open passport, as [paintPassportDataHalf],
  /// [paintPassportInsideHalf] and [paintPassportCoverHalf] draw it.
  static const Size passportHalf = Size(140, 100);

  /// Paints [kind] at its own size.
  ///
  /// [coverWord] is the word on the passport's cover, in the app's language
  /// (the passport's name in capitals); none without it.
  static void paint(
    Canvas canvas,
    DocumentFaceKind kind, {
    ScanZoneLook zone = ScanZoneLook.waiting,
    String coverWord = "",
  }) {
    switch (kind) {
      case DocumentFaceKind.idCardFront:
        _card(canvas, DocumentColors.idFace, DocumentColors.idEdge);
        _rounded(
          canvas,
          const Rect.fromLTWH(13.5, 12.5, 64, 6),
          3,
          DocumentColors.faceTitle,
        );
        _photo(
          canvas,
          const Rect.fromLTWH(13.5, 27.5, 40, 52),
          radius: 5,
          fill: DocumentColors.idPhoto,
          figure: DocumentColors.idFigure,
        );
        _bars(canvas, const Offset(1.5, 1.5), DocumentColors.faceLines, const [
          (64, 30, 70),
          (64, 41, 46),
          (64, 58, 58),
          (64, 69, 34),
        ]);
      case DocumentFaceKind.idCardBack:
        _card(canvas, DocumentColors.idFace, DocumentColors.idEdge);
        _bars(canvas, const Offset(1.5, 1.5), DocumentColors.faceLines, const [
          (14, 16, 62),
          (14, 27, 40),
          (14, 38, 52),
        ]);
        _rounded(
          canvas,
          const Rect.fromLTWH(126.5, 15.5, 22, 16),
          4,
          DocumentColors.faceChip,
        );
        _zone(canvas, const Offset(11.5, 63.5), 142, 3, zone);
      case DocumentFaceKind.drivingLicenceFront:
        _card(canvas, DocumentColors.licenceFace, DocumentColors.licenceEdge);
        _photo(
          canvas,
          const Rect.fromLTWH(13.5, 15.5, 36, 44),
          radius: 5,
          fill: const Color(0xFFFFFFFF),
          figure: DocumentColors.licenceFigure,
          border: 3,
        );
        _bars(canvas, const Offset(1.5, 1.5), DocumentColors.faceLines, const [
          (58, 16, 70),
          (58, 27, 48),
          (58, 38, 60),
          (58, 49, 36),
        ]);
        _zone(canvas, const Offset(11.5, 79.5), 142, 1, zone);
      case DocumentFaceKind.passportOpen:
        _rounded(
          canvas,
          Offset.zero & kind.size,
          10,
          DocumentColors.passportInside,
        );
        _insidePage(canvas, const Rect.fromLTWH(4, 4, 132, 94.5));
        _dataPage(canvas, const Rect.fromLTWH(4, 101.5, 132, 94.5), zone);
      case DocumentFaceKind.passportCover:
        _cover(canvas, coverWord);
    }
  }

  /// The half of the open passport with the photo page (the inside of the
  /// front cover), its spine along the top edge, at [passportHalf].
  static void paintPassportDataHalf(
    Canvas canvas, {
    ScanZoneLook zone = ScanZoneLook.waiting,
  }) {
    _rounded(
      canvas,
      Offset.zero & passportHalf,
      10,
      DocumentColors.passportInside,
    );
    _dataPage(canvas, const Rect.fromLTWH(4, 4, 132, 92), zone);
  }

  /// The half across from the photo page (the first of the pages), nearly
  /// empty, at [passportHalf].
  static void paintPassportInsideHalf(Canvas canvas) {
    _rounded(
      canvas,
      Offset.zero & passportHalf,
      10,
      DocumentColors.passportInside,
    );
    _insidePage(canvas, const Rect.fromLTWH(4, 4, 132, 92));
  }

  /// The outside of the front cover lying on its side, its spine along the
  /// top edge, at [passportHalf]: [DocumentFaceKind.passportCover] turned a
  /// quarter.
  static void paintPassportCoverHalf(Canvas canvas, {String word = ""}) {
    canvas.save();
    canvas.translate(140, 0);
    canvas.rotate(1.5707963267948966);
    _cover(canvas, word);
    canvas.restore();
  }

  static void _rounded(Canvas canvas, Rect rect, double radius, Color color) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      Paint()..color = color,
    );
  }

  /// A card of 164 by 104: its face with a border of 1.5 inside its edge.
  static void _card(Canvas canvas, Color fill, Color edge) {
    const rect = Rect.fromLTWH(0, 0, 164, 104);
    _rounded(canvas, rect, 10, fill);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(0.75), const Radius.circular(9.25)),
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  /// Rounded bars standing for lines of text: (left, top, width) from
  /// [origin], each 5 high.
  static void _bars(
    Canvas canvas,
    Offset origin,
    Color color,
    List<(double, double, double)> bars,
  ) {
    final paint = Paint()..color = color;
    for (final (left, top, width) in bars) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(origin.dx + left, origin.dy + top, width, 5),
          const Radius.circular(2.5),
        ),
        paint,
      );
    }
  }

  /// A photo with a head-and-shoulders figure in it. With [border] the
  /// photo has a frame of that width in the figure's colour.
  static void _photo(
    Canvas canvas,
    Rect rect, {
    required double radius,
    required Color fill,
    required Color figure,
    double border = 0,
  }) {
    final paint = Paint()..color = border > 0 ? figure : fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      paint,
    );
    final inner = rect.deflate(border);
    if (border > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(inner, Radius.circular(radius - border)),
        paint..color = fill,
      );
    }
    paint.color = figure;
    final w = inner.width;
    final h = inner.height;
    // The head: 38% of the photo wide, its top at a fifth of the height.
    canvas.drawCircle(
      Offset(inner.center.dx, inner.top + 0.2 * h + 0.19 * w),
      0.19 * w,
      paint,
    );
    // The shoulders: a rounded hump that runs off the bottom of the photo.
    canvas.drawRRect(
      RRect.fromLTRBAndCorners(
        inner.left + 0.12 * w,
        inner.top + 0.62 * h,
        inner.right - 0.12 * w,
        inner.bottom,
        topLeft: Radius.elliptical(0.38 * w, 0.315 * h),
        topRight: Radius.elliptical(0.38 * w, 0.315 * h),
      ),
      paint,
    );
  }

  /// The passport's photo page in [page]: photo, lines and the zone.
  static void _dataPage(Canvas canvas, Rect page, ScanZoneLook zone) {
    _rounded(canvas, page, 7, DocumentColors.passportPage);
    _photo(
      canvas,
      Rect.fromLTWH(page.left + 10, page.top + 12, 26, 32),
      radius: 4,
      fill: DocumentColors.passportPhoto,
      figure: DocumentColors.passportFigure,
    );
    _bars(canvas, page.topLeft, DocumentColors.passportLines, const [
      (46, 14, 60),
      (46, 24, 42),
      (46, 34, 50),
    ]);
    _zone(canvas, page.topLeft + const Offset(8, 62), 116, 2, zone);
  }

  /// The page across from the photo page in [page]: only a faint ring.
  static void _insidePage(Canvas canvas, Rect page) {
    _rounded(canvas, page, 7, DocumentColors.passportPage);
    canvas.drawCircle(
      page.center + const Offset(1.5, 1.5),
      15.75,
      Paint()
        ..color = DocumentColors.passportRing
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  // The machine readable zone.

  static final Map<double, Path> _zoneLines = {};
  static final Map<Size, Path> _zoneDashes = {};

  /// A line of characters [width] wide: blocks of 3 every 4.2, 4.5 high.
  static Path _line(double width) => _zoneLines.putIfAbsent(width, () {
    final path = Path();
    for (var x = 0.0; x < width; x += 4.2) {
      path.addRect(Rect.fromLTRB(x, 0, (x + 3).clamp(0, width), 4.5));
    }
    return path;
  });

  /// The dashed outline of a zone of [size]: dashes of 3 every 4.5, drawn
  /// 1.5 wide inside its edge.
  static Path _dashes(Size size) => _zoneDashes.putIfAbsent(size, () {
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.75),
          const Radius.circular(4.25),
        ),
      );
    final path = Path();
    for (final metric in outline.computeMetrics()) {
      // A whole number of dashes, so the last one doesn't run into the first.
      final period = metric.length / (metric.length / 4.5).round();
      for (var d = 0.0; d < metric.length - 1; d += period) {
        path.addPath(metric.extractPath(d, d + period * 2 / 3), Offset.zero);
      }
    }
    return path;
  });

  /// The zone with its top left at [at], [width] wide, with [lines] lines:
  /// tinted, outlined in dashes, with the band over it.
  static void _zone(
    Canvas canvas,
    Offset at,
    double width,
    int lines,
    ScanZoneLook look,
  ) {
    final size = Size(width, lines * 7.5 + 7);
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(5)),
      Paint()..color = look.color.withValues(alpha: look.tint),
    );
    // The lines, centred between the outline's inner edges.
    final ink = Paint()..color = DocumentColors.zoneInk;
    final line = _line(width - 13);
    canvas.save();
    canvas.translate(6.5, (size.height - (lines * 4.5 + (lines - 1) * 3)) / 2);
    for (var i = 0; i < lines; i++) {
      canvas.drawPath(line, ink);
      canvas.translate(0, 7.5);
    }
    canvas.restore();
    if (look.bandOpacity > 0) {
      // The band, soft at both edges, kept inside the outline.
      final inner = (Offset.zero & size).deflate(1.5);
      final band = inner.width * 0.22;
      canvas.save();
      canvas.clipRRect(
        RRect.fromRectAndRadius(inner, const Radius.circular(3.5)),
      );
      canvas.translate(inner.left + inner.width * look.bandAt, inner.top);
      final clear = look.color.withValues(alpha: 0);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, band, inner.height),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            Offset(band, 0),
            [clear, look.color.withValues(alpha: look.bandOpacity), clear],
            const [0, 0.5, 1],
          ),
      );
      canvas.restore();
    }
    canvas.drawPath(
      _dashes(size),
      Paint()
        ..color = look.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.restore();
  }

  // The passport's cover, upright (100 by 140), its spine on the left.

  static final RRect _coverShape = RRect.fromLTRBAndCorners(
    0,
    0,
    100,
    140,
    topLeft: const Radius.circular(3),
    bottomLeft: const Radius.circular(3),
    topRight: const Radius.circular(10),
    bottomRight: const Radius.circular(10),
  );

  /// Burgundy, a little darker at the spine.
  static final ui.Shader _coverFill = ui.Gradient.linear(
    Offset.zero,
    const Offset(100, 0),
    const [Color(0xFF6B1827), Color(0xFF7F2032), Color(0xFF74192B)],
    const [0, 0.18, 1],
  );

  /// The globe in the middle: its outline, a meridian and three lines of
  /// latitude.
  static final Path _coverGlobe = Path()
    ..addOval(Rect.fromCircle(center: const Offset(53, 70), radius: 24))
    ..addOval(
      Rect.fromCenter(center: const Offset(53, 70), width: 20, height: 48),
    )
    ..moveTo(29, 70)
    ..lineTo(77, 70)
    ..moveTo(32.5, 57.5)
    ..lineTo(73.5, 57.5)
    ..moveTo(32.5, 82.5)
    ..lineTo(73.5, 82.5);

  /// The symbol of a document with a chip.
  static final Path _coverChip = Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(44, 113, 18, 12),
        const Radius.circular(1.6),
      ),
    )
    ..addOval(Rect.fromCircle(center: const Offset(53, 119), radius: 3.2))
    ..moveTo(44, 119)
    ..relativeLineTo(5.8, 0)
    ..moveTo(56.2, 119)
    ..relativeLineTo(5.8, 0);

  /// The word at the top of the cover, laid out once per word: bold display
  /// capitals 10.5 high with 1.6 between the letters, centred on the cover
  /// beside the spine. A longer word first gets less room between its
  /// letters (down to 0.4), then a smaller size, so it never reaches the
  /// edges.
  static final _words = <String, TextPainter>{};
  static const double _wordRoom = 76;

  static TextPainter _word(String word) => _words.putIfAbsent(word, () {
    TextPainter lay(double size, double spacing) => TextPainter(
      text: TextSpan(
        text: word,
        style: TextStyle(
          package: packageName,
          fontFamily: "Alexandria",
          fontWeight: FontWeight.w700,
          fontSize: size,
          height: 1,
          letterSpacing: spacing,
          color: DocumentColors.passportGold,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    var size = 10.5, spacing = 1.6;
    var painter = lay(size, spacing);
    while (painter.width - spacing > _wordRoom && spacing > 0.4) {
      spacing = (spacing - 0.2).clamp(0.4, 1.6);
      painter = lay(size, spacing);
    }
    while (painter.width - spacing > _wordRoom && size > 7) {
      size -= 0.25;
      painter = lay(size, spacing);
    }
    return painter;
  });

  /// Where the word was fitted: its letter spacing and size, for tests.
  @visibleForTesting
  static ({double width, double size}) coverWordFit(String word) {
    final painter = _word(word);
    final style = (painter.text! as TextSpan).style!;
    return (width: painter.width - style.letterSpacing!, size: style.fontSize!);
  }

  static void _cover(Canvas canvas, String word) {
    canvas.drawRRect(_coverShape, Paint()..shader = _coverFill);
    canvas.drawRRect(
      _coverShape.deflate(0.5),
      Paint()
        ..color = const Color(0x2E000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    // The darker strip along the spine, and the fold beside it.
    canvas.drawRRect(
      RRect.fromLTRBAndCorners(
        0,
        0,
        6.5,
        140,
        topLeft: const Radius.circular(3),
        bottomLeft: const Radius.circular(3),
      ),
      Paint()..color = const Color(0x29000000),
    );
    canvas.drawLine(
      const Offset(6.5, 0),
      const Offset(6.5, 140),
      Paint()
        ..color = const Color(0x40000000)
        ..strokeWidth = 0.8,
    );
    final stroke = Paint()
      ..color = DocumentColors.passportGold
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(_coverGlobe, stroke..strokeWidth = 2.4);
    canvas.drawPath(_coverChip, stroke..strokeWidth = 1.7);
    if (word.isEmpty) return;
    // Centred on 53 (the cover beside the spine), its baseline at 26. The
    // spacing after the last letter does not count.
    final painter = _word(word);
    final spacing = (painter.text! as TextSpan).style!.letterSpacing!;
    painter.paint(
      canvas,
      Offset(
        53 - (painter.width - spacing) / 2,
        26 - painter.computeDistanceToActualBaseline(TextBaseline.alphabetic),
      ),
    );
  }
}

import "package:material_ui/material_ui.dart";

import "../../../../theme/yivi_palette.dart";

// The picture of the NFC-off stage, drawn as on the canvas board (a 220
// grid). The wait and the read are on the stage (`DocumentScanHost`).

/// The NFC waves with a red line through them: NFC is off.
class NfcOffIllustration extends StatelessWidget {
  const NfcOffIllustration({super.key});

  static const double size = 220;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _NfcOffPainter(YiviPalette.of(context))),
      ),
    );
  }
}

class _NfcOffPainter extends CustomPainter {
  _NfcOffPainter(this.palette);

  final YiviPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / NfcOffIllustration.size);

    canvas.drawCircle(
      const Offset(110, 110),
      104,
      Paint()..color = palette.surface,
    );

    // Three arcs, moved 20 to the left as on the board.
    final waves = Paint()
      ..color = palette.link
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.translate(-20, 0);
    canvas.drawPath(
      Path()
        ..moveTo(82, 72)
        ..arcToPoint(const Offset(82, 148), radius: const Radius.circular(54))
        ..moveTo(104, 54)
        ..arcToPoint(const Offset(104, 166), radius: const Radius.circular(80))
        ..moveTo(126, 36)
        ..arcToPoint(
          const Offset(126, 184),
          radius: const Radius.circular(106),
        ),
      waves,
    );
    canvas.restore();
    canvas.drawCircle(const Offset(60, 110), 10, Paint()..color = palette.link);

    // The red strike, set off from the waves by a stroke in the disc colour.
    final strike = Paint()..strokeCap = StrokeCap.round;
    canvas.drawLine(
      const Offset(44, 52),
      const Offset(176, 172),
      strike
        ..color = palette.surface
        ..strokeWidth = 20,
    );
    canvas.drawLine(
      const Offset(44, 52),
      const Offset(176, 172),
      strike
        ..color = const Color(0xFFBD1919)
        ..strokeWidth = 10,
    );
  }

  @override
  bool shouldRepaint(_NfcOffPainter oldDelegate) =>
      oldDelegate.palette != palette;
}

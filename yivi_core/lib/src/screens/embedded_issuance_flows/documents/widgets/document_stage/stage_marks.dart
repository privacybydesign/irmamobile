part of "../document_stage_painter.dart";

/// The arms of the drawn camera screen's corner marks, and the radius of
/// its check badge, before the scale of the screen.
const double cornerMarkArm = 11;
const double checkBadgeRadius = 13;

/// Four corner marks at the corners of a box of [size] around the origin:
/// arms of [cornerMarkArm], 2 wide, rounded 3 (the drawn camera screen's).
void paintCornerMarks(
  Canvas canvas,
  Size size,
  Color color, {
  double arm = cornerMarkArm,
  double width = 2,
  double radius = 3,
}) {
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;
  final w = size.width / 2 - width / 2;
  final h = size.height / 2 - width / 2;
  final path = Path();
  for (final (dx, dy) in const [
    (1.0, 1.0),
    (-1.0, 1.0),
    (1.0, -1.0),
    (-1.0, -1.0),
  ]) {
    final x = -dx * w;
    final y = -dy * h;
    path
      ..moveTo(x, y + dy * (arm - width / 2))
      ..lineTo(x, y + dy * radius)
      ..quadraticBezierTo(x, y, x + dx * radius, y)
      ..lineTo(x + dx * (arm - width / 2), y);
  }
  canvas.drawPath(path, paint);
}

final Path _badgeTick = Path()
  ..moveTo(-4, 0.4)
  ..relativeLineTo(2.7, 2.7)
  ..lineTo(4, -2.4);

/// The green badge with a white check, [radius] around the origin (the tick
/// drawn for [checkBadgeRadius] and scaled).
void paintCheckBadge(Canvas canvas, double radius, double opacity) {
  _paintSoftCircle(
    canvas,
    Offset(0, 2 * radius / checkBadgeRadius),
    radius,
    const Color(0xFF000000).withValues(alpha: 0.3 * opacity),
    3 * radius / checkBadgeRadius,
  );
  canvas.drawCircle(
    Offset.zero,
    radius,
    Paint()..color = DocumentColors.scanGreen.withValues(alpha: opacity),
  );
  canvas.save();
  canvas.scale(radius / checkBadgeRadius);
  canvas.drawPath(
    _badgeTick,
    Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );
  canvas.restore();
}

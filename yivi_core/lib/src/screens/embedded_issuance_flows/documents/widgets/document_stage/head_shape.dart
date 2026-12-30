part of "../document_stage_scene.dart";

/// The face check's person: one drawing in profile, nose to the left, on a
/// 156 by 200 grid, redrawn for how far the view has come round behind
/// them ([t]: 0 from the side, 1 from over their shoulder). Seen more from
/// behind, the face's front stands out less, the hair comes forward over
/// the cheek, the ear moves towards the face, and the eye and the mouth go
/// out of sight. So the head turns; it never changes into another picture.
@immutable
class HeadShape {
  const HeadShape(this.t);

  final double t;

  /// A point of the face's front, drawn in from the side as the view comes
  /// round.
  double f(double x) => 50 + (x - 50) * (1 - 0.5 * t);

  /// A point of the hair's edge or the ear, coming forward.
  double g(double x, double a) => x - a * t;

  /// The nose's tip and the chin.
  Offset get noseTip => Offset(f(31), 91);
  Offset get chin => Offset(f(44), 128);

  /// The hair's edge over the cheek.
  Offset get hairEdge => Offset(g(99, 34), 72);

  /// The ear's middle, and the mouth's length.
  double get earX => g(106, 38);
  double get mouthLength => 8 * (1 - 0.6 * t);

  /// The face's outline, from the hairline over the nose to the chin.
  Path get profile => _profile(Path());

  Path _profile(Path path) => path
    ..moveTo(f(58), 30)
    ..cubicTo(f(50), 40, f(45), 52, f(44), 63)
    ..lineTo(f(43), 71)
    ..lineTo(f(31), 91)
    ..quadraticBezierTo(f(29), 96, f(36), 97)
    ..lineTo(f(39), 98)
    ..quadraticBezierTo(f(36), 102, f(38), 105)
    ..quadraticBezierTo(f(35), 109, f(38), 112)
    ..quadraticBezierTo(f(37), 122, f(44), 128);

  /// The skin: the profile, the neck and the shoulders, and the back of the
  /// head.
  Path get skin => _profile(Path())
    ..quadraticBezierTo(52, 135, 62, 134)
    ..lineTo(64, 152)
    ..quadraticBezierTo(44, 160, 34, 176)
    ..quadraticBezierTo(28, 188, 27, 200)
    ..lineTo(156, 200)
    ..quadraticBezierTo(155, 180, 142, 170)
    ..quadraticBezierTo(128, 162, 112, 156)
    ..lineTo(111, 140)
    ..quadraticBezierTo(134, 124, 138, 92)
    ..cubicTo(142, 50, 118, 20, 88, 19)
    ..cubicTo(76, 18, 65, 22, f(58), 30)
    ..close();

  /// The hair.
  Path get hair => Path()
    ..moveTo(f(58), 30)
    ..cubicTo(65, 22, 76, 18, 88, 19)
    ..cubicTo(118, 20, 142, 50, 138, 92)
    ..quadraticBezierTo(136, 112, 124, 128)
    ..quadraticBezierTo(g(117, 20), 114, g(118, 26), 98)
    ..quadraticBezierTo(g(103, 32), 92, g(99, 34), 72)
    ..quadraticBezierTo(g(83, 28), 63, g(75, 22), 45)
    ..quadraticBezierTo(g(65, 12), 40, g(55, 3), 45)
    ..quadraticBezierTo(f(52), 38, f(58), 30)
    ..close();

  /// The top the person wears: the same in every view.
  static final Path top = Path()
    ..moveTo(64, 152)
    ..quadraticBezierTo(44, 160, 34, 176)
    ..quadraticBezierTo(28, 188, 27, 200)
    ..lineTo(156, 200)
    ..quadraticBezierTo(155, 180, 142, 170)
    ..quadraticBezierTo(128, 162, 112, 156)
    ..quadraticBezierTo(88, 170, 64, 152)
    ..close();
}

import "dart:math" as math;
import "dart:typed_data";

import "package:material_ui/material_ui.dart";

// What the drawn scenes of the document flow share (the scan scene and the
// chip scene): how things move, and how a plane of a scene gets on the
// canvas.

// How things move. Nothing starts or stops abruptly, and things do not all
// move alike: a slow start and a slow stop by default (turning, travelling),
// quick off the mark and settling gently for something arriving, gathering
// speed for something leaving.
//
// These are the cubic polynomials themselves, not Flutter's
// Curves.easeInOutCubic, easeOutCubic and easeInCubic: those are Bézier
// approximations, up to about 0.03 off (at 0.9, easeInto is 0.729,
// Curves.easeInCubic 0.758).
double clamp01(double t) => t < 0 ? 0 : (t > 1 ? 1 : t);
double easeInOut(double t) =>
    t < 0.5 ? 4 * t * t * t : 1 - math.pow(-2 * t + 2, 3) / 2;
double easeOut(double t) => 1 - math.pow(1 - t, 3).toDouble();
double easeInto(double t) => t * t * t;

/// How far [t] is between [a] and [b] (0 before, 1 after), eased by [curve].
double seg(
  double t,
  double a,
  double b, [
  double Function(double) curve = easeInOut,
]) => curve(clamp01((t - a) / (b - a)));

/// From [a] to [b], as far as [k] says.
double mix(double a, double b, double k) => a + (b - a) * k;

/// One degree, in radians.
const double degree = math.pi / 180;

/// The plane of a slanted panel: [middle] is where its own origin goes,
/// [ex] and [ey] are its two axes.
Matrix4 slantedPlane(Offset middle, Offset ex, Offset ey) => Matrix4.identity()
  ..translateByDouble(middle.dx, middle.dy, 0, 1)
  ..multiply(
    Matrix4(ex.dx, ex.dy, 0, 0, ey.dx, ey.dy, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1),
  );

/// Starts drawing in the plane of [transform]; `canvas.restore()` ends it.
/// The scenes have no perspective, so a plane is a plain 2D transform of the
/// picture.
void enterPlane(Canvas canvas, Matrix4 transform) {
  final m = transform.storage;
  canvas.save();
  canvas.transform(
    Float64List(16)
      ..[0] = m[0]
      ..[1] = m[1]
      ..[4] = m[4]
      ..[5] = m[5]
      ..[10] = 1
      ..[12] = m[12]
      ..[13] = m[13]
      ..[15] = 1,
  );
}

/// From a point in the space of [transform] to the picture: the plane's
/// 2D place of a 3D point (no perspective, as [enterPlane]).
Offset Function(double x, double y, double z) projector(Matrix4 transform) {
  final s = transform.storage;
  return (x, y, z) => Offset(
    s[0] * x + s[4] * y + s[8] * z + s[12],
    s[1] * x + s[5] * y + s[9] * z + s[13],
  );
}

/// How far a thing that floats is up at [ms] of the clock, for a float of
/// [strength] ([Pose.flt]); [phase] sets it apart from the others.
double floatAt(double ms, double strength, [double phase = 0]) =>
    math.sin(ms / 1000 + phase) * 2.4 * strength;

/// The size of a check that pops in as [k] goes from 0 to 1: a little over
/// its size on the way.
double checkPop(double k) => 0.5 + 0.5 * k + 0.15 * math.sin(math.pi * k);

/// Paints with [paint] at [alpha]: on a layer over [bounds] only while it
/// fades. Without [bounds] the layer is as large as the canvas.
void paintFaded(
  Canvas canvas,
  Rect? bounds,
  double alpha,
  void Function() paint,
) {
  if (alpha < 1) {
    canvas.saveLayer(
      bounds,
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: alpha),
    );
  }
  paint();
  if (alpha < 1) canvas.restore();
}

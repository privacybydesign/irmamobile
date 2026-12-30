part of "../document_stage_scene.dart";

/// How far the selfie camera's picture is slid aside in [pose] (a share of
/// its width): in place once the device faces the person.
double selfieShift(StagePose pose) =>
    0.92 * clamp01((90 - pose[Pose.pry]) / 76);

/// The numbers a [StagePose] is made of.
enum Pose {
  // The view: turned round the vertical axis and tilted down (degrees), how
  // close, and the point it looks at.
  yaw,
  pitch,
  zoom,
  fx,
  fy,
  fz,
  // The device: where its middle is, how far it is laid back (90: flat,
  // screen up), its opacity, how far its screen shows the camera, and where
  // the document is on that camera screen.
  px,
  py,
  pz,
  prx,
  pa,
  cam,
  pvx,
  pvy,
  // On the camera screen: the corner marks closed around the document, the
  // marks and the lines read (green), the check.
  framed,
  okc,
  chk,
  // The four sight lines from the lens to the document's corners: shown
  // (1), or gone once the document is read and the stage moves on (0).
  ray,
  // The document: where its middle is and how far it is laid back (90:
  // flat on the floor); the passport's quarter turn (1: spine across) and
  // its cover (180: open); a card turned over (180: its back up).
  dx,
  dy,
  dz,
  drx,
  turn,
  open,
  flip,
  // The chip introduction: the document round to behind the device, and
  // pressed against its back.
  round,
  press,
  // The ring on the screen: filled, turned into the check; the drawn
  // system sheet up, Start pressed, the touch mark on it.
  p,
  ok,
  sheet,
  down,
  tch,
  // How much the device and the document float; the light narrowing while
  // it reads; the percentage showing; the drawn Start button showing.
  flt,
  light,
  rd,
  sb,
  // The floor: where its solid middle ends (percent) and its size.
  fle,
  fls,
  // The blue band over the lines (0 to 1 while it sweeps), and the time
  // into the rings going out (ms, -1 when none).
  sweep,
  pulse,
  // The face check: the device's turn about its upright axis (its front
  // faces the person, +x, at 90) and its lean; its screen showing the selfie
  // camera, and the success screen; the person's place and presence; the
  // document's fade; the floor's shift.
  pry,
  prz,
  sel,
  fok,
  hx,
  ha,
  da,
  flx,
  // The scan: the fan of light, the band down the face, the line to it, the
  // face's outline glowing, all turned green; the chin lifting; a blink.
  bo,
  beam,
  ro,
  glow,
  hok,
  chin,
  blink,
}

/// Everything the stage shows at one moment: a flat set of numbers, one for
/// each [Pose]. Immutable; [copyWith] makes a changed copy.
@immutable
class StagePose {
  const StagePose._(this._v);

  /// A pose with all numbers [values] (by [Pose]), zero where left out.
  factory StagePose(Map<Pose, double> values) {
    final v = Float64List(Pose.values.length);
    for (final MapEntry(:key, :value) in values.entries) {
      v[key.index] = value;
    }
    return StagePose._(v);
  }

  final Float64List _v;

  double operator [](Pose key) => _v[key.index];

  /// This pose with [changes].
  StagePose copyWith(Map<Pose, double> changes) {
    final v = Float64List.fromList(_v);
    for (final MapEntry(:key, :value) in changes.entries) {
      v[key.index] = value;
    }
    return StagePose._(v);
  }

  /// This pose with the view of [view].
  StagePose withView(StageView view) => copyWith(view.entries);

  /// The view of this pose.
  StageView get view => StageView(
    this[Pose.yaw],
    this[Pose.pitch],
    this[Pose.zoom],
    this[Pose.fx],
    this[Pose.fy],
    this[Pose.fz],
  );

  /// From [a] to [b] by [k]: the zoom by ratio, so it feels even; the band
  /// and the rings off on the way (the canvas's `lerpP`).
  static StagePose lerp(StagePose a, StagePose b, double k) {
    final v = Float64List(Pose.values.length);
    for (var i = 0; i < v.length; i++) {
      v[i] = i == Pose.zoom.index
          ? a._v[i] * math.pow(b._v[i] / a._v[i], k)
          : a._v[i] + (b._v[i] - a._v[i]) * k;
    }
    v[Pose.sweep.index] = -1;
    v[Pose.pulse.index] = -1;
    return StagePose._(v);
  }

  @override
  bool operator ==(Object other) {
    if (other is! StagePose) return false;
    for (var i = 0; i < _v.length; i++) {
      if (_v[i] != other._v[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_v);
}

/// A view on the stage: turned [yaw] and tilted [pitch] degrees, [zoom], and
/// the point ([fx], [fy], [fz]) it looks at.
@immutable
class StageView {
  const StageView(
    this.yaw,
    this.pitch,
    this.zoom,
    this.fx,
    this.fy, [
    this.fz = 0,
  ]);

  final double yaw;
  final double pitch;
  final double zoom;
  final double fx;
  final double fy;
  final double fz;

  Map<Pose, double> get entries => {
    Pose.yaw: yaw,
    Pose.pitch: pitch,
    Pose.zoom: zoom,
    Pose.fx: fx,
    Pose.fy: fy,
    Pose.fz: fz,
  };

  /// From [a] to [b] by [k], the zoom by ratio (the canvas's `lerpC`).
  static StageView lerp(StageView a, StageView b, double k) => StageView(
    a.yaw + (b.yaw - a.yaw) * k,
    a.pitch + (b.pitch - a.pitch) * k,
    a.zoom * math.pow(b.zoom / a.zoom, k),
    a.fx + (b.fx - a.fx) * k,
    a.fy + (b.fy - a.fy) * k,
    a.fz + (b.fz - a.fz) * k,
  );
}

/// Where a point of the stage lands in the picture, before the zoom and
/// the move to the view's middle: turned [yaw], tilted [pitch] (the canvas's
/// `proj0`).
Offset _stageProject(double yaw, double pitch, double x, double y, double z) {
  final c = math.cos(yaw * degree);
  final s = math.sin(yaw * degree);
  return Offset(
    x * c + z * s,
    y * math.cos(pitch * degree) + (-x * s + z * c) * math.sin(pitch * degree),
  );
}

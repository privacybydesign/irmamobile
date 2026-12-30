part of "home_navigation.dart";

/// One value on a spring, run on the bar's clock and set off again from where
/// it is, at its speed, whenever its target changes (as liquid_glass_widgets'
/// springs, adapted from it (MIT)).
class _Spring {
  _Spring(this.value) : target = value;

  double value;
  double target;
  double velocity = 0;
  SpringSimulation? _simulation;
  double _start = 0;

  bool get moving => _simulation != null;

  void to(double next, SpringDescription spring, double now) {
    target = next;
    _simulation = SpringSimulation(spring, value, next, velocity);
    _start = now;
  }

  void advance(double now, double tolerance) {
    final simulation = _simulation;
    if (simulation == null) return;
    final t = max(0.0, now - _start);
    value = simulation.x(t);
    velocity = simulation.dx(t);
    if ((value - target).abs() <= tolerance &&
        velocity.abs() <= tolerance * 10) {
      jump(target);
    }
  }

  void jump(double next) {
    value = target = next;
    velocity = 0;
    _simulation = null;
  }
}

/// The lens' shape while dragged: a damped oscillator driven by how its speed
/// changes, so it stretches as it speeds up, relaxes at a steady speed and
/// squishes as it slows down or turns. Adapted from liquid_glass_widgets
/// (MIT), its `_DragJellyOscillator` (fitted to UIKit's `_UILiquidLensView`).
class _DragJelly {
  static const _tauIn = 0.035;
  static const _tauHp = 0.14;
  static const _omega = 26.0;
  static const _zeta = 0.36;
  static const _gain = 0.014;

  double value = 0;
  double _rate = 0;
  double _velocity = 0;
  double _average = 0;

  bool get active =>
      value.abs() >= 2e-4 ||
      _rate.abs() >= 2e-3 ||
      _velocity.abs() >= 1e-3 ||
      _average >= 1e-3;

  /// [dt] seconds on, the lens going at [speed] (tabs a second).
  void advance(double dt, double speed) {
    if (dt <= 1e-6) return;
    final steps = (dt * 120).ceil().clamp(1, 8);
    final h = dt / steps;
    final alphaIn = 1 - exp(-h / _tauIn);
    final alphaHp = 1 - exp(-h / _tauHp);
    for (var i = 0; i < steps; i++) {
      _velocity += alphaIn * (speed - _velocity);
      final now = _velocity.abs();
      _average += alphaHp * (now - _average);
      final target = _gain * (now - _average);
      _rate +=
          (_omega * _omega * (target - value) - 2 * _zeta * _omega * _rate) * h;
      value += _rate * h;
    }
    if (!active) reset();
  }

  void reset() => value = _rate = _velocity = _average = 0;
}

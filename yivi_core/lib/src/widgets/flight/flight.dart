import "package:flutter/foundation.dart";
import "package:flutter/scheduler.dart";
import "package:flutter/widgets.dart";

import "../../theme/yivi_motion.dart";
import "../../util/laid_out_box.dart";
import "card_movement.dart";

/// Where a flying copy is at one moment: a box worked out from where it
/// started ([from]) and where it lands ([to]), lifted or not, turned, faded.
///
/// The beats between two keys each ease on their own (as CSS keyframes do),
/// with the flight's curve.
class FlightKey {
  /// How far through the flight, 0..1.
  final double at;

  /// The box at [at], from the start and the end box.
  final Rect Function(Rect from, Rect to) place;

  /// Picked up: a little bigger, 4 higher, with a shadow.
  final bool lifted;

  /// Turned, in radians.
  final double turn;

  /// The copy's opacity.
  final double opacity;

  /// The opacity of the part of a copy that folds away while it is carried
  /// (a card tile's bottom strip); the copy's builder decides what that is.
  final double strip;

  const FlightKey(
    this.at,
    this.place, {
    this.lifted = false,
    this.turn = 0,
    this.opacity = 1,
    this.strip = 1,
  });

  static Rect start(Rect from, Rect to) => from;
  static Rect end(Rect from, Rect to) => to;

  /// The keys of a card carried from one place to another in three beats:
  /// picked up where it is, carried while lifted, put down; [lift] and [hold]
  /// are where the beats meet.
  /// [startTurn] and [endTurn]: how the card lies where it is picked up and
  /// where it is put down (a card in a fanned pile).
  static List<FlightKey> carry({
    double lift = 0.22,
    double hold = 0.82,
    double startOpacity = 1,
    double startTurn = 0,
    double endTurn = 0,
  }) => [
    FlightKey(0, start, opacity: startOpacity, turn: startTurn),
    FlightKey(lift, start, lifted: true, turn: startTurn),
    FlightKey(hold, end, lifted: true, turn: endTurn),
    FlightKey(1, end, turn: endTurn),
  ];
}

/// What a copy's builder is told on every frame.
class FlightFrame {
  /// The copy's size now.
  final Size size;

  /// See [FlightKey.strip].
  final double strip;

  /// How far through the flight, 0..1, not eased.
  final double t;

  const FlightFrame(this.size, this.strip, this.t);
}

/// The box a copy flies to, in the overlay's coordinates; asked on every
/// frame, so the copy follows a place that still moves (a sheet that slides
/// up, a list that settles). Null while it is not on screen: the last known
/// box stands in.
typedef FlightTarget = Rect? Function(RenderBox overlay);

/// Steers a flight by hand ([Flight.follow]): its [t] follows a gesture
/// (a sheet dragged down), and once the gesture ends it [land]s, or goes
/// [back] to where it started.
class FlightHandle {
  _FlyingState? _state;

  /// How far through the flight, 0..1.
  double get t => _state?._clock.value ?? 0;
  set t(double value) => _state?._steer(value);

  /// Flies on from where it is to the end, in the rest of its duration.
  void land() => _state?._finish(back: false);

  /// Flies back to where it started, and shows that place again.
  void back() => _state?._finish(back: true);
}

/// A copy of something that flies, in the root overlay, from where it is to
/// where it lands: a card from its row into a sheet and back, a logo into a
/// sheet, the cards into the done screen.
///
/// The places it flies between are hidden while it flies ([FlightSpot]s with
/// the [hide] keys). When it lands, those show first and the copy goes two
/// frames later, so there is never a frame with neither. With reduce motion
/// on nothing flies: [onLanded] runs at once.
class Flight {
  Flight._();

  /// The lift of a card in a sheet.
  static const liftCard = 1.03;

  /// The lift of a card carried between a page and a sheet.
  static const liftCarried = 1.05;

  /// The shadow of a card carried between a page and a sheet.
  static const shadowCarried = BoxShadow(
    color: Color(0x3D102846),
    blurRadius: 28,
    offset: Offset(0, 12),
  );

  static final _hidden = _HiddenKeys();
  static final _entries = <OverlayEntry>[];

  /// Whether a copy is flying.
  static bool get isFlying => _entries.isNotEmpty;

  /// The keys hidden right now, for [FlightSpot].
  static ValueListenable<Set<Key>> get hidden => _hidden;

  /// Hides [keys] until [show]. For a place that waits for a flight that
  /// starts a little later (a card that lands once its sheet is gone).
  static void hide(Iterable<Key> keys) =>
      _hidden.value = {..._hidden.value, ...keys};

  /// Shows [keys] again.
  static void show(Iterable<Key> keys) =>
      _hidden.value = {..._hidden.value}..removeAll(keys);

  /// Starts a flight of [copy] from [from] (a key on screen, or a box in the
  /// overlay's coordinates) to [to]. Returns false, calling [onLanded] at
  /// once, when it cannot fly (no start on screen, reduce motion).
  ///
  /// [copy] builds the flying copy at the size of the frame. [z] orders
  /// copies that fly at the same time: higher is on top.
  ///
  /// [card]: what flies is a card, and stands still when card movement is
  /// off ([CardMovement]); a logo or a message still flies.
  static bool start(
    BuildContext context, {
    FlightHandle? handle,
    GlobalKey? from,
    Rect? fromRect,
    required FlightTarget to,
    required Widget Function(BuildContext context, FlightFrame frame) copy,
    required List<FlightKey> keys,
    required Duration duration,
    Duration delay = Duration.zero,
    Curve curve = YiviMotion.carry,
    double lift = liftCard,
    BorderRadius radius = BorderRadius.zero,
    BorderRadius Function(Size size)? shadowRadius,
    BoxShadow shadow = const BoxShadow(
      color: Color(0x38102846),
      blurRadius: 34,
      offset: Offset(0, 14),
    ),
    Iterable<Key> hide = const [],
    int z = 0,
    VoidCallback? onLanded,
    Key? copyKey,
    Widget Function(Widget copy, Animation<double> clock)? wrap,
    void Function(Duration elapsed)? onTick,
    Widget Function(Duration elapsed)? backdrop,
    bool card = true,
    FlightTarget? clip,
  }) {
    final overlay = Overlay.of(context, rootOverlay: true);
    final overlayBox = overlay.context.findRenderObject() as RenderBox?;
    final start =
        fromRect ??
        (overlayBox == null ? null : from?.currentContext.rectIn(overlayBox));
    // A card stands still when the setting says so ([CardMovement]).
    final still = card
        ? CardMovement.stillIn(context)
        : MediaQuery.disableAnimationsOf(context);
    if (start == null || still) {
      onLanded?.call();
      return false;
    }

    final hiding = hide.toSet();
    Flight.hide(hiding);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Flying(
        z: z,
        from: start,
        to: to,
        copy: copy,
        keys: keys,
        duration: duration,
        delay: delay,
        curve: curve,
        lift: lift,
        radius: radius,
        shadowRadius: shadowRadius,
        shadow: shadow,
        copyKey: copyKey,
        wrap: wrap,
        onTick: onTick,
        backdrop: backdrop,
        handle: handle,
        clip: clip,
        onDone: () {
          // Show the places first, then take the copy away two frames later.
          show(hiding);
          onLanded?.call();
          SchedulerBinding.instance.addPostFrameCallback((_) {
            SchedulerBinding.instance.addPostFrameCallback((_) {
              entry.remove();
              _entries.remove(entry);
            });
            SchedulerBinding.instance.scheduleFrame();
          });
          SchedulerBinding.instance.scheduleFrame();
        },
      ),
    );
    // Above every copy with a lower z.
    final above = _entries.where((e) => (_zOf[e] ?? 0) > z).firstOrNull;
    _zOf[entry] = z;
    overlay.insert(entry, below: above);
    _entries.add(entry);
    return true;
  }

  static final _zOf = Expando<int>();

  /// A flight steered by hand: as [start], but it stays at the start until
  /// [handle] moves it, and lands (or goes back) when told. Null when it
  /// cannot fly (no start on screen, reduce motion).
  static FlightHandle? follow(
    BuildContext context, {
    required GlobalKey from,
    required FlightTarget to,
    required Widget Function(BuildContext context, FlightFrame frame) copy,
    required List<FlightKey> keys,
    required Duration duration,
    BorderRadius radius = BorderRadius.zero,
    Iterable<Key> hide = const [],
    Key? copyKey,
  }) {
    final handle = FlightHandle();
    final flies = start(
      context,
      handle: handle,
      from: from,
      to: to,
      copy: copy,
      keys: keys,
      duration: duration,
      // One to one with the hand; the landing eases ([FlightHandle.land]).
      curve: Curves.linear,
      lift: liftCard,
      radius: radius,
      hide: hide,
      copyKey: copyKey,
    );
    return flies ? handle : null;
  }

  /// The box of [key] in the overlay's coordinates, for a [FlightTarget].
  static FlightTarget boxOf(GlobalKey key) =>
      (overlay) => key.currentContext.rectIn(overlay);

  /// The content of the page [key] is on: between its bars (its padding at
  /// the top and the bottom, where the bars are), the width of the screen.
  /// A card flying to or from there is seen only inside it, so it passes
  /// under the bars as the page's content does, not over their buttons.
  static FlightTarget contentOf(GlobalKey key) => (overlay) {
    final context = key.currentContext;
    if (context == null || !overlay.hasSize) return null;
    final padding = MediaQuery.paddingOf(context);
    return Rect.fromLTRB(
      0,
      padding.top,
      overlay.size.width,
      overlay.size.height - padding.bottom,
    );
  };

  /// Ends every flight at once, e.g. between tests.
  static void reset() {
    for (final e in _entries) {
      e.remove();
    }
    _entries.clear();
    _hidden.value = const {};
  }
}

/// A place a [Flight] flies from or to: hides its [child] while its
/// [flightKey] is hidden, and marks it with that key so the flight can find
/// its box.
class FlightSpot extends StatelessWidget {
  final GlobalKey flightKey;
  final Widget child;

  const FlightSpot({super.key, required this.flightKey, required this.child});

  /// [child] as a [FlightSpot] at [flightKey]; just [child] without a key.
  static Widget maybe(GlobalKey? flightKey, Widget child) => flightKey == null
      ? child
      : FlightSpot(flightKey: flightKey, child: child);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Set<Key>>(
    valueListenable: Flight.hidden,
    child: KeyedSubtree(key: flightKey, child: child),
    builder: (context, hidden, child) =>
        Opacity(opacity: hidden.contains(flightKey) ? 0 : 1, child: child),
  );
}

class _Flying extends StatefulWidget {
  final int z;
  final Rect from;
  final FlightTarget to;
  final Widget Function(BuildContext context, FlightFrame frame) copy;
  final List<FlightKey> keys;
  final Duration duration;
  final Duration delay;
  final Curve curve;
  final double lift;
  final BorderRadius radius;

  /// The corners of the shadow at the copy's size, for a copy with corners
  /// of its own that grow with it (a card): the shadow then follows them,
  /// not a square box round them. [radius] when null.
  final BorderRadius Function(Size size)? shadowRadius;
  final BoxShadow shadow;
  final Key? copyKey;
  final VoidCallback onDone;
  final Widget Function(Widget copy, Animation<double> clock)? wrap;
  final void Function(Duration elapsed)? onTick;
  final Widget Function(Duration elapsed)? backdrop;
  final FlightHandle? handle;

  /// Only inside this box is the copy seen (a page's content, between its
  /// bars); everywhere when null.
  final FlightTarget? clip;

  const _Flying({
    required this.z,
    required this.from,
    required this.to,
    required this.copy,
    required this.keys,
    required this.duration,
    required this.delay,
    required this.curve,
    required this.lift,
    required this.radius,
    this.shadowRadius,
    required this.shadow,
    required this.copyKey,
    required this.onDone,
    this.wrap,
    this.onTick,
    this.backdrop,
    this.handle,
    this.clip,
  });

  @override
  State<_Flying> createState() => _FlyingState();
}

class _FlyingState extends State<_Flying> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: widget.delay + widget.duration,
  );
  Rect? _to;
  bool _done = false;

  Duration get _elapsed => (widget.delay + widget.duration) * _clock.value;

  @override
  void initState() {
    super.initState();
    final onTick = widget.onTick;
    if (onTick != null) _clock.addListener(() => onTick(_elapsed));
    final handle = widget.handle;
    if (handle != null) {
      // Steered: it waits at the start for the hand.
      handle._state = this;
      return;
    }
    _clock.forward().whenComplete(_end);
  }

  void _end() {
    if (_done) return;
    _done = true;
    widget.handle?._state = null;
    widget.onDone();
  }

  void _steer(double t) {
    if (_done || _clock.isAnimating) return;
    _clock.value = t.clamp(0.0, 1.0);
  }

  /// On to the end, or back to the start, in the rest of the flight's time.
  void _finish({required bool back}) {
    if (_done) return;
    final target = back ? 0.0 : 1.0;
    final left = (target - _clock.value).abs();
    // Never in a snap: at least 360 ms, however little is left.
    final duration = widget.duration * left;
    const least = Duration(milliseconds: 360);
    _clock
        .animateTo(
          target,
          duration: left == 0
              ? Duration.zero
              : (duration < least ? least : duration),
          // From the hand's slow pace: no jump as it is let go.
          curve: Curves.easeInOut,
        )
        .whenComplete(_end);
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  /// How far through the flight itself (after the delay), 0..1.
  double get _t {
    final total = widget.delay + widget.duration;
    final elapsed = total * _clock.value;
    if (elapsed <= widget.delay) return 0;
    return ((elapsed - widget.delay).inMicroseconds /
            widget.duration.inMicroseconds)
        .clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _clock,
      builder: (context, _) {
        final overlay = context.findRenderObject() as RenderBox?;
        if (overlay != null && overlay.hasSize) {
          _to = widget.to(overlay) ?? _to;
        } else {
          // The overlay is not laid out yet on the first frame: ask again.
          SchedulerBinding.instance.addPostFrameCallback(
            (_) => mounted ? setState(() {}) : null,
          );
        }
        final to = _to ?? widget.from;
        final frame = _at(_t, widget.from, to);
        final up = frame.lifted;
        final scale = 1 + (widget.lift - 1) * up;
        Widget copy = widget.copy(
          context,
          FlightFrame(frame.rect.size, frame.strip, _t),
        );
        final wrap = widget.wrap;
        if (wrap != null) copy = wrap(copy, _clock);
        final backdrop = widget.backdrop;
        final clip = overlay != null && overlay.hasSize
            ? widget.clip?.call(overlay)
            : null;
        final stack = Stack(
          children: [
            if (backdrop != null) Positioned.fill(child: backdrop(_elapsed)),
            Positioned(
              key: widget.copyKey,
              left: frame.rect.left,
              top: frame.rect.top - 4 * up,
              width: frame.rect.width,
              height: frame.rect.height,
              child: Opacity(
                opacity: frame.opacity.clamp(0.0, 1.0),
                child: Transform.rotate(
                  angle: frame.turn,
                  child: Transform.scale(
                    scale: scale,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius:
                            widget.shadowRadius?.call(frame.rect.size) ??
                            widget.radius,
                        boxShadow: up == 0 ? null : [widget.shadow.scale(up)],
                      ),
                      // Its corners rounded all round, also where a copy
                      // cut to the frame's height has lost its own.
                      child: widget.radius == BorderRadius.zero
                          ? copy
                          : ClipRRect(borderRadius: widget.radius, child: copy),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
        return clip == null
            ? stack
            : ClipRect(clipper: _BoxClipper(clip), child: stack);
      },
    ),
  );

  _Frame _at(double t, Rect from, Rect to) {
    final keys = widget.keys;
    var i = 0;
    while (i < keys.length - 2 && t > keys[i + 1].at) {
      i++;
    }
    final a = keys[i], b = keys[i + 1];
    final span = b.at - a.at;
    final local = span <= 0 ? 1.0 : ((t - a.at) / span).clamp(0.0, 1.0);
    final e = widget.curve.transform(local);
    double lerp(double x, double y) => x + (y - x) * e;
    return _Frame(
      rect: Rect.lerp(a.place(from, to), b.place(from, to), e)!,
      lifted: lerp(a.lifted ? 1 : 0, b.lifted ? 1 : 0),
      turn: lerp(a.turn, b.turn),
      opacity: lerp(a.opacity, b.opacity),
      strip: lerp(a.strip, b.strip),
    );
  }
}

class _Frame {
  final Rect rect;
  final double lifted;
  final double turn;
  final double opacity;
  final double strip;

  const _Frame({
    required this.rect,
    required this.lifted,
    required this.turn,
    required this.opacity,
    required this.strip,
  });
}

/// The hidden keys. Changed during a build (a sheet's initState hiding the
/// row a card lands on), its listeners hear of it after that frame: places
/// built in that frame read the new value themselves.
class _HiddenKeys extends ChangeNotifier implements ValueListenable<Set<Key>> {
  Set<Key> _value = const {};
  bool _waiting = false;

  @override
  Set<Key> get value => _value;

  set value(Set<Key> keys) {
    if (setEquals(keys, _value)) return;
    _value = keys;
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      notifyListeners();
      return;
    }
    if (_waiting) return;
    _waiting = true;
    binding.addPostFrameCallback((_) {
      _waiting = false;
      notifyListeners();
    });
    binding.scheduleFrame();
  }
}

/// Clips to a fixed box ([Flight.start]'s clip).
class _BoxClipper extends CustomClipper<Rect> {
  final Rect box;

  const _BoxClipper(this.box);

  @override
  Rect getClip(Size size) => box;

  @override
  bool shouldReclip(_BoxClipper old) => old.box != box;
}

import "dart:math";

import "package:flutter_svg/flutter_svg.dart";
import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../util/angle.dart";
import "../../../util/test_detection.dart";

/// The pictures of the empty tabs (Data, Activity, Notifications) and of
/// the Data tab's guide, in the card templates' language: one small scene
/// on a pastel circle. Each is a still SVG with
/// its moving parts as layers of their own on top, moved here; they stand
/// still when the user asked for less motion ([motionStill]).
class EmptyPicture extends StatefulWidget {
  final EmptyPictureKind kind;

  const EmptyPicture(this.kind, {super.key});

  /// How much room [kind] takes.
  static Size sizeOf(EmptyPictureKind kind) => _pictures[kind]!.shown;

  @override
  State<EmptyPicture> createState() => _EmptyPictureState();
}

/// Which picture: an empty tab's (the Data tab's card over its slot, the
/// Activity tab's card with what was shared and received, the
/// Notifications tab's card with a bell), or one of the guide's three
/// answers.
enum EmptyPictureKind { slot, activity, notifications, screen, phone, self }

class _EmptyPictureState extends State<EmptyPicture>
    with SingleTickerProviderStateMixin {
  // One clock for every layer; each loops on its own period within it
  // (93.6 s is a whole number of each: 1.8, 2.4, 2.6 and 3.6 s).
  static const _loopMs = 93600;
  static const _loop = _loopMs / 1000;
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _loopMs),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (motionStill(context)) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  /// Where [period] seconds of a loop is, 0 to 1, [shift] seconds later.
  double _phase(double period, [double shift = 0]) {
    final t = _clock.value * _loop + shift;
    return (t % period) / period;
  }

  /// An ease-in-out wave between 0 and 1 and back, as CSS's
  /// ease-in-out alternate.
  static double _wave(double p) => (1 - cos(2 * pi * p)) / 2;

  /// A bell's swing in degrees: still for the first half of its loop,
  /// then left, right, a little left, and to rest.
  static double _swing(double p) {
    const stops = [(0.55, 0.0), (0.65, -14.0), (0.75, 11.0), (0.85, -6.0)];
    if (p <= stops.first.$1) return 0;
    for (var i = 0; i < stops.length; i++) {
      final (at, from) = stops[i];
      final (next, to) = i + 1 < stops.length ? stops[i + 1] : (1.0, 0.0);
      if (p <= next) {
        final t = Curves.easeInOut.transform((p - at) / (next - at));
        return from + (to - from) * t;
      }
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final p = _pictures[widget.kind]!;
    final palette = YiviPalette.of(context);
    final dark = palette.isDark;
    // A badge's ring is the page showing through around it.
    final page =
        "#${(palette.background.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, "0")}";
    String onPage(String svg) => svg.replaceAll(_ring, page);
    return ExcludeSemantics(
      child: SizedBox(
        width: p.shown.width,
        height: p.shown.height,
        // Drawn at its own size, shown at [_Picture.shown].
        child: FittedBox(
          child: SizedBox(
            width: p.size.width,
            height: p.size.height,
            child: AnimatedBuilder(
              animation: _clock,
              builder: (context, _) => Stack(
                clipBehavior: Clip.none,
                children: [
                  _layer(onPage(dark ? _darkDisc(p.base) : p.base), p.size),
                  for (final m in p.moving) _moving(m, p.size, onPage),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// In dark mode the pastel circle behind a scene would glare: the same
  /// hue, dimmed, instead.
  static String _darkDisc(String svg) => svg.replaceAllMapped(
    RegExp(
      r'fill="#[0-9A-F]{6}" data-dark-fill="(#[0-9A-F]{6})" '
      r'data-dark-opacity="([0-9.]+)"',
    ),
    (m) => 'fill="${m[1]}" fill-opacity="${m[2]}"',
  );

  Widget _layer(String svg, Size size) => SvgPicture.string(
    svg,
    width: size.width,
    height: size.height,
    // The layers draw at 1:1 over each other.
    fit: BoxFit.fill,
  );

  Widget _moving(_Moving m, Size size, String Function(String) onPage) {
    final layer = _layer(onPage(m.svg), size);
    final p = _phase(m.period, m.shift);
    switch (m.motion) {
      case _Motion.still:
        return layer;
      case _Motion.bob:
        return Transform.translate(
          offset: Offset(0, -4 * _wave(p)),
          child: layer,
        );
      case _Motion.rise:
        return Transform.translate(
          offset: Offset(0, -5 * _wave(p)),
          child: layer,
        );
      case _Motion.sink:
        return Transform.translate(
          offset: Offset(0, 5 * _wave(p)),
          child: layer,
        );
      case _Motion.ring:
        return Transform.rotate(
          angle: radians(_swing(p)),
          origin: m.centre - size.center(Offset.zero),
          child: layer,
        );
      case _Motion.sweep:
        return Transform.translate(
          offset: Offset(0, -15 + 30 * _wave(p)),
          child: layer,
        );
      case _Motion.twinkle:
        final w = _wave(p);
        return Opacity(
          opacity: 1 - 0.45 * w,
          child: Transform.scale(
            scale: 1 - 0.4 * w,
            origin: m.centre - size.center(Offset.zero),
            child: layer,
          ),
        );
      case _Motion.ripple:
        // Grows from half to twice its size and fades, then waits.
        final grow = (p / 0.7).clamp(0.0, 1.0);
        final eased = Curves.easeOut.transform(grow);
        return Opacity(
          opacity: 0.9 * (1 - eased),
          child: Transform.scale(
            scale: 0.5 + 1.5 * eased,
            origin: m.centre - size.center(Offset.zero),
            child: layer,
          ),
        );
    }
  }
}

enum _Motion { still, bob, rise, sink, ring, sweep, twinkle, ripple }

class _Moving {
  final String svg;
  final _Motion motion;

  /// Seconds per loop, and how far into it this one starts.
  final double period;
  final double shift;

  /// The point it scales or turns around, in the picture's own points.
  final Offset centre;

  const _Moving(
    this.svg,
    this.motion,
    this.period, {
    this.shift = 0,
    this.centre = Offset.zero,
  });
}

class _Picture {
  /// The size it is drawn at, and the one it is shown at when that is
  /// another.
  final Size size;
  final Size shown;
  final String base;
  final List<_Moving> moving;

  const _Picture(this.size, this.base, this.moving, {Size? shown})
    : shown = shown ?? size;
}

/// An empty tab's picture is shown larger than it is drawn.
const _tabSize = Size(240, 180);

/// Where the page's colour goes in a picture: the ring around a badge.
const _ring = "#EAF3F9";

String _svg(String viewBox, String body) =>
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$viewBox">$body</svg>';

const _slotBox = "0 0 176 132";

/// A small card, a little askew, in a gradient from [top] to [bottom].
String _miniCard(String top, String bottom) =>
    '<defs><linearGradient id="c" x1="0" y1="0" x2="0" y2="1">'
    '<stop offset="0" stop-color="$top"/>'
    '<stop offset="1" stop-color="$bottom"/></linearGradient></defs>'
    '<g transform="rotate(-5 88 64)">'
    '<rect x="30" y="26" width="116" height="74" rx="10" fill="url(#c)"/>'
    '<rect x="40" y="36" width="19" height="19" rx="6.5" fill="#FFFFFF" '
    'fill-opacity="0.16" stroke="#FFFFFF" stroke-opacity="0.34"/>'
    '<rect x="66" y="39" width="27" height="4" rx="2" fill="#FFFFFF" '
    'fill-opacity="0.6"/>'
    '<rect x="66" y="46.5" width="46" height="5" rx="2.5" fill="#FFFFFF"/>'
    '<rect x="40" y="76" width="30" height="4" rx="2" fill="#FFFFFF" '
    'fill-opacity="0.6"/>'
    '<rect x="40" y="84" width="52" height="5" rx="2.5" fill="#FFFFFF"/></g>';

final _pictures = <EmptyPictureKind, _Picture>{
  // A card bobbing over the dashed slot it would go in, with sparkles.
  EmptyPictureKind.slot: _Picture(
    const Size(176, 132),
    shown: _tabSize,
    _svg(
      _slotBox,
      '<circle cx="88" cy="66" r="60" fill="#FBEFD8" data-dark-fill="#E7A22B" data-dark-opacity="0.16"/>'
      '<g transform="rotate(-7 88 70)"><rect x="24" y="26" width="128" '
      'height="82" rx="11" fill="none" stroke="#D2AE6E" stroke-width="2" '
      'stroke-dasharray="5 6"/></g>'
      '<ellipse cx="90" cy="121" rx="52" ry="5" fill="#000000" '
      'fill-opacity="0.10"/>',
    ),
    [
      _Moving(
        _svg(
          _slotBox,
          '<path d="M156 10l2.4 6.1 6.1 2.4-6.1 2.4-2.4 6.1-2.4-6.1-6.1-2.4 '
          '6.1-2.4z" fill="#E7A22B"/>',
        ),
        _Motion.twinkle,
        2.4,
        centre: const Offset(156, 18.5),
      ),
      _Moving(
        _svg(_slotBox, '<circle cx="14" cy="44" r="4.5" fill="#1E9565"/>'),
        _Motion.twinkle,
        2.4,
        shift: 0.8,
        centre: const Offset(14, 44),
      ),
      _Moving(
        _svg(
          _slotBox,
          '<path d="M18 98v10M13 103h10" stroke="#E12747" stroke-width="2.4" '
          'stroke-linecap="round"/>',
        ),
        _Motion.twinkle,
        2.4,
        shift: 1.6,
        centre: const Offset(18, 103),
      ),
      _Moving(
        _svg(_slotBox, '<circle cx="166" cy="92" r="3.5" fill="#2E9BD6"/>'),
        _Motion.twinkle,
        2.4,
        shift: 1.6,
        centre: const Offset(166, 92),
      ),
      _Moving(
        _svg(
          _slotBox,
          '<path d="M34 8l1.5 3.8 3.8 1.5-3.8 1.5-1.5 3.8-1.5-3.8-3.8-1.5 '
          '3.8-1.5z" fill="#8B5CF6"/>',
        ),
        _Motion.twinkle,
        2.4,
        shift: 0.8,
        centre: const Offset(34, 13.3),
      ),
      _Moving(
        _svg(
          _slotBox,
          '<defs><linearGradient id="c" x1="0" y1="0" x2="0" y2="1">'
          '<stop offset="0" stop-color="#5A63D8"/>'
          '<stop offset="1" stop-color="#3B3FA6"/></linearGradient></defs>'
          '<g transform="rotate(5 88 64)">'
          '<rect x="24" y="22" width="128" height="82" rx="11" '
          'fill="url(#c)"/>'
          '<rect x="34.5" y="32.5" width="21" height="21" rx="7" '
          'fill="#FFFFFF" fill-opacity="0.16" stroke="#FFFFFF" '
          'stroke-opacity="0.34"/>'
          '<path d="M45 38.5v9M40.5 43h9" stroke="#FFFFFF" '
          'stroke-width="1.8" stroke-linecap="round"/>'
          '<rect x="63" y="36" width="30" height="4" rx="2" fill="#FFFFFF" '
          'fill-opacity="0.6"/>'
          '<rect x="63" y="44" width="52" height="5.5" rx="2.75" '
          'fill="#FFFFFF"/>'
          '<rect x="35" y="78" width="34" height="4" rx="2" fill="#FFFFFF" '
          'fill-opacity="0.6"/>'
          '<rect x="35" y="87" width="58" height="5.5" rx="2.75" '
          'fill="#FFFFFF"/></g>',
        ),
        _Motion.bob,
        3.6,
      ),
    ],
  ),

  // A card with what happened to it on its corners: shared (up) and
  // received (down), as the badges on the Activity tab's rows.
  EmptyPictureKind.activity: _Picture(
    const Size(176, 132),
    shown: _tabSize,
    _svg(
      _slotBox,
      '<circle cx="88" cy="66" r="60" fill="#DCEAF6" data-dark-fill="#2E9BD6" data-dark-opacity="0.18"/>'
      '<ellipse cx="90" cy="121" rx="48" ry="5" fill="#000000" '
      'fill-opacity="0.10"/>',
    ),
    [
      _Moving(
        _svg(_slotBox, _miniCard("#C8405F", "#8C2040")),
        _Motion.bob,
        3.6,
      ),
      _Moving(
        _svg(
          _slotBox,
          '<circle cx="146" cy="34" r="17" fill="#1D4E89" stroke="$_ring" '
          'stroke-width="3"/>'
          '<path d="M146 42V27M139.5 32.8L146 26.5l6.5 6.3" fill="none" '
          'stroke="#FFFFFF" stroke-width="2.6" stroke-linecap="round" '
          'stroke-linejoin="round"/>',
        ),
        _Motion.rise,
        2.6,
      ),
      _Moving(
        _svg(
          _slotBox,
          '<circle cx="30" cy="94" r="17" fill="#00973A" stroke="$_ring" '
          'stroke-width="3"/>'
          '<path d="M30 86v15M23.5 95.2L30 101.5l6.5-6.3" fill="none" '
          'stroke="#FFFFFF" stroke-width="2.6" stroke-linecap="round" '
          'stroke-linejoin="round"/>',
        ),
        _Motion.sink,
        2.6,
        shift: 1.3,
      ),
      _Moving(
        _svg(
          _slotBox,
          '<path d="M24 20l2 5 5 2-5 2-2 5-2-5-5-2 5-2z" fill="#E7A22B"/>',
        ),
        _Motion.twinkle,
        2.4,
        centre: const Offset(24, 27),
      ),
      _Moving(
        _svg(_slotBox, '<circle cx="162" cy="88" r="4" fill="#8B5CF6"/>'),
        _Motion.twinkle,
        2.4,
        shift: 0.8,
        centre: const Offset(162, 88),
      ),
    ],
  ),

  // A card with a bell that rings now and then, and the clock of one that
  // expires soon.
  EmptyPictureKind.notifications: _Picture(
    const Size(176, 132),
    shown: _tabSize,
    _svg(
      _slotBox,
      '<circle cx="88" cy="66" r="60" fill="#F6DCE3" data-dark-fill="#BA3354" data-dark-opacity="0.22"/>'
      '<ellipse cx="90" cy="121" rx="48" ry="5" fill="#000000" '
      'fill-opacity="0.10"/>',
    ),
    [
      _Moving(
        _svg(_slotBox, _miniCard("#22507E", "#15375C")),
        _Motion.bob,
        3.6,
      ),
      _Moving(
        _svg(
          _slotBox,
          '<circle cx="146" cy="34" r="17" fill="#BA3354" stroke="$_ring" '
          'stroke-width="3"/>'
          '<path transform="translate(134 22)" d="M6.5 17V11a5.5 5.5 0 0 1 '
          '11 0v6M4.5 17h15M10.5 20h3" fill="none" stroke="#FFFFFF" '
          'stroke-width="1.9" stroke-linecap="round" '
          'stroke-linejoin="round"/>',
        ),
        _Motion.ring,
        3.6,
        centre: const Offset(146, 21),
      ),
      _Moving(
        _svg(
          _slotBox,
          '<circle cx="30" cy="94" r="15" fill="#EBA73B" stroke="$_ring" '
          'stroke-width="3"/>'
          '<path d="M30 86.5a7.5 7.5 0 1 0 0 15a7.5 7.5 0 1 0 0-15M30 '
          '90v4.3l2.8 1.8" fill="none" stroke="#3D2700" stroke-width="1.9" '
          'stroke-linecap="round" stroke-linejoin="round"/>',
        ),
        _Motion.still,
        1,
      ),
      _Moving(
        _svg(
          _slotBox,
          '<path d="M24 20l2 5 5 2-5 2-2 5-2-5-5-2 5-2z" fill="#E7A22B"/>',
        ),
        _Motion.twinkle,
        2.4,
        centre: const Offset(24, 27),
      ),
      _Moving(
        _svg(_slotBox, '<circle cx="162" cy="88" r="4" fill="#2E9BD6"/>'),
        _Motion.twinkle,
        2.4,
        shift: 0.8,
        centre: const Offset(162, 88),
      ),
    ],
  ),

  // A laptop with a QR code and a scan line going over it.
  EmptyPictureKind.screen: _Picture(
    const Size(160, 150),
    _svg(
      "197 21 160 150",
      '<circle cx="277" cy="96" r="64" fill="#E9E5FB" data-dark-fill="#8B7CF6" data-dark-opacity="0.22"/>'
          '<ellipse cx="277" cy="136" rx="62" ry="5" fill="#000000" '
          'fill-opacity="0.12"/>'
          '<rect x="224" y="56" width="106" height="70" rx="8" fill="#FFFFFF"/>'
          '<path d="M224 64a8 8 0 018-8h90a8 8 0 018 8v4H224z" '
          'fill="#DDE3FA"/>'
          '<circle cx="233" cy="62" r="1.7" fill="#E5484D"/>'
          '<circle cx="239" cy="62" r="1.7" fill="#E7A22B"/>'
          '<circle cx="245" cy="62" r="1.7" fill="#1E9565"/>'
          '<rect x="232" y="78" width="30" height="5" rx="2.5" fill="#F6C76B"/>'
          '<rect x="232" y="88" width="38" height="5" rx="2.5" fill="#DCE1F5"/>'
          '<rect x="232" y="98" width="22" height="5" rx="2.5" fill="#DCE1F5"/>'
          '<g transform="translate(282 78) scale(1.62)"><path d="$_qr" '
          'fill="#2B2F77" fill-rule="evenodd"/></g>'
          '<path d="M278 82v-5a3 3 0 013-3h5M312 74h5a3 3 0 013 3v5M320 108v5a3 '
          '3 0 01-3 3h-5M286 116h-5a3 3 0 01-3-3v-5" fill="none" '
          'stroke="#1E9565" stroke-width="2" stroke-linecap="round"/>'
          '<path d="M210 126h134l-7 8a4 4 0 01-3 1.4H220a4 4 0 01-3-1.4z" '
          'fill="#FFFFFF"/>'
          '<rect x="262" y="126" width="30" height="3" rx="1.5" '
          'fill="#DCE1F5"/>',
    ),
    [
      _Moving(
        _svg(
          "197 21 160 150",
          '<rect x="278" y="94" width="42" height="2" rx="1" fill="#1E9565" '
              'fill-opacity="0.85"/>',
        ),
        _Motion.sweep,
        2.6,
      ),
    ],
  ),

  // A phone with a website on it, its "Open Yivi app" button rippling.
  EmptyPictureKind.phone: _Picture(
    const Size(160, 150),
    _svg(
      "207 18 160 150",
      '<circle cx="287" cy="93" r="64" fill="#D9F1E3" data-dark-fill="#1E9565" data-dark-opacity="0.22"/>'
          '<rect x="246" y="30" width="86" height="134" rx="17" fill="#0F6B47" '
          'fill-opacity="0.16"/>'
          '<rect x="244" y="26" width="86" height="134" rx="17" '
          'fill="#FFFFFF"/>'
          '<rect x="249" y="31" width="76" height="124" rx="13" '
          'fill="#F0F8F3"/>'
          '<rect x="275" y="35" width="24" height="6" rx="3" fill="#1E3566"/>'
          '<rect x="255" y="47" width="64" height="12" rx="6" fill="#FFFFFF"/>'
          '<circle cx="262" cy="53" r="2" fill="#1E9565"/>'
          '<rect x="268" y="51" width="30" height="4" rx="2" fill="#CDE8D8"/>'
          '<rect x="255" y="68" width="34" height="6" rx="3" fill="#F6C76B"/>'
          '<rect x="255" y="79" width="56" height="5" rx="2.5" fill="#D6EDE0"/>'
          '<rect x="255" y="89" width="44" height="5" rx="2.5" '
          'fill="#D6EDE0"/>',
    ),
    [
      _Moving(
        _svg(
          "207 18 160 150",
          '<circle cx="287" cy="118" r="13" fill="none" stroke="#E7A22B" '
              'stroke-width="2"/>',
        ),
        _Motion.ripple,
        1.8,
        centre: const Offset(287 - 207, 118 - 18),
      ),
      _Moving(
        _svg(
          "207 18 160 150",
          '<rect x="255" y="106" width="64" height="24" rx="8" '
              'fill="#4F60C4"/>'
              '<rect x="267" y="116" width="40" height="4.5" rx="2.25" '
              'fill="#FFFFFF"/>',
        ),
        // The button sits over its ripple.
        _Motion.still,
        1,
      ),
    ],
  ),

  // A fan of three cards, with a + to add another.
  EmptyPictureKind.self: _Picture(
    const Size(160, 150),
    _svg(
      "195 23 160 150",
      "<defs>"
          '<linearGradient id="g1" x1="0" y1="0" x2="0" y2="1">'
          '<stop offset="0" stop-color="#1E9565"/>'
          '<stop offset="1" stop-color="#0F6B47"/></linearGradient>'
          '<linearGradient id="g2" x1="0" y1="0" x2="0" y2="1">'
          '<stop offset="0" stop-color="#4F60C4"/>'
          '<stop offset="1" stop-color="#34408F"/></linearGradient>'
          '<linearGradient id="g3" x1="0" y1="0" x2="0" y2="1">'
          '<stop offset="0" stop-color="#E7A22B"/>'
          '<stop offset="1" stop-color="#C77F14"/></linearGradient></defs>'
          '<circle cx="275" cy="98" r="64" fill="#FBEFD8" data-dark-fill="#E7A22B" data-dark-opacity="0.16"/>'
          '<ellipse cx="274" cy="138" rx="56" ry="5" fill="#000000" '
          'fill-opacity="0.12"/>'
          '<g transform="rotate(-13 246 96)"><rect x="210" y="70" width="78" '
          'height="50" rx="7" fill="url(#g1)"/><rect x="217" y="77" '
          'width="11" height="11" rx="3.5" fill="#FFFFFF" '
          'fill-opacity="0.25"/><rect x="233" y="79" width="24" height="3.5" '
          'rx="1.75" fill="#FFFFFF" fill-opacity="0.75"/></g>'
          '<g transform="rotate(11 306 92)"><rect x="262" y="62" width="78" '
          'height="50" rx="7" fill="url(#g2)"/><rect x="269" y="69" '
          'width="11" height="11" rx="3.5" fill="#FFFFFF" '
          'fill-opacity="0.25"/><rect x="285" y="71" width="26" height="3.5" '
          'rx="1.75" fill="#FFFFFF" fill-opacity="0.75"/></g>'
          '<rect x="232" y="76" width="88" height="56" rx="8" fill="url(#g3)"/>'
          '<rect x="240" y="84" width="13" height="13" rx="4" fill="#FFFFFF" '
          'fill-opacity="0.25"/>'
          '<rect x="259" y="86" width="20" height="3.5" rx="1.75" '
          'fill="#FFFFFF" fill-opacity="0.6"/>'
          '<rect x="259" y="92.5" width="34" height="4.5" rx="2.25" '
          'fill="#FFFFFF"/>'
          '<rect x="240" y="110" width="30" height="4" rx="2" fill="#FFFFFF" '
          'fill-opacity="0.7"/>'
          '<rect x="240" y="118" width="44" height="5" rx="2.5" '
          'fill="#FFFFFF"/>'
          '<circle cx="320" cy="128" r="14" fill="#FFFFFF"/>'
          '<path d="M320 121.5v13M313.5 128h13" stroke="#8F3A16" '
          'stroke-width="2.6" stroke-linecap="round"/>',
    ),
    const [],
  ),
};

const _qr =
    "M0 0h7v7H0zM1 1v5h5V1zM2 2h3v3H2zM14 0h7v7h-7zM15 1v5h5V1zM16 2h3v3h-3z"
    "M0 14h7v7H0zM1 15v5h5v-5zM2 16h3v3H2zM9 0h1v1H9zM11 1h2v1h-2zM9 3h1v2H9z"
    "M12 4h1v2h-1zM8 8h2v1H8zM11 8h1v2h-1zM14 9h2v1h-2zM18 8h1v2h-1zM0 9h2v1H0z"
    "M4 8h1v2H4zM9 11h3v1H9zM14 12h1v2h-1zM17 11h2v1h-2zM9 14h1v2H9z"
    "M12 15h2v1h-2zM16 15h1v3h-1zM19 14h2v1h-2zM10 18h2v1h-2zM14 18h1v3h-1z"
    "M18 19h3v1h-3zM8 20h1v1H8z";

import "dart:math" as math;
import "dart:ui" as ui;

import "package:material_ui/material_ui.dart";
import "package:vcmrtd/vcmrtd.dart";

import "../../../../theme/yivi_palette.dart";
import "../../../../util/i18n.dart";
import "../../../../util/test_detection.dart";
import "document_colors.dart";
import "document_face.dart";
import "scene_motion.dart";

/// How a chip read starts, which decides what the picture shows.
enum NfcChipStart {
  /// With a tap on the app's Start button, after which the system shows its
  /// own scan sheet (an iPhone). The chip is read near the top of the back.
  onTap,

  /// By itself, as soon as the document touches the phone (Android). The
  /// chip is read at the middle of the back.
  atOnce,
}

/// The times of the chip picture's loop, in ms: at rest beside the phone,
/// the document goes to the back of the phone, the rings go out, the pretend
/// read, the check held, and back out.
class NfcChipTimeline {
  const NfcChipTimeline._({
    required this.needsTap,
    required this.read,
    required this.ringDuration,
    required this.ringGap,
  });

  /// Once the document is on the back, the view comes round to the front, a
  /// finger taps Start, and the rings go out (quicker than without a tap) as
  /// the sheet comes up.
  static const onTap = NfcChipTimeline._(
    needsTap: true,
    read: 4600,
    ringDuration: 900,
    ringGap: 350,
  );

  /// The rings go out on contact.
  static const atOnce = NfcChipTimeline._(
    needsTap: false,
    read: 5400,
    ringDuration: 1300,
    ringGap: 650,
  );

  factory NfcChipTimeline.of(NfcChipStart start) => switch (start) {
    NfcChipStart.onTap => onTap,
    NfcChipStart.atOnce => atOnce,
  };

  /// How long the document rests beside the phone.
  static const double rest = 1100;

  /// How long the document takes to the back of the phone: round to behind
  /// it in the first 60%, a short pause, and from 72% the press.
  static const double rise = 2500;

  /// When the document is on the back.
  static const double there = rest + rise;

  /// When the touch mark lands on Start (only [needsTap]).
  static const double tapAt = there + 2500;

  /// How long the check is held, and how long the way back takes.
  static const double held = 1700;
  static const double back = 1600;

  final bool needsTap;

  /// How long the pretend read takes.
  final double read;

  /// How long one ring takes, and how long the second starts after the
  /// first.
  final double ringDuration;
  final double ringGap;

  /// When the sheet starts to slide up (only [needsTap]).
  double get sheetAt => tapAt + 700;

  /// When the first ring goes out.
  double get ringsAt => needsTap ? tapAt + 800 : there;

  /// When the pretend read starts (the rings are done) and ends.
  double get readFrom => ringsAt + ringDuration + ringGap;
  double get readUntil => readFrom + read;

  /// When the document starts to leave.
  double get leaveAt => readUntil + held;

  /// The whole loop.
  double get loop => leaveAt + back + 300;
}

/// A view on the scene: turned round the phone and tilted from above (in
/// degrees), how close, and the point it looks at.
class NfcChipView {
  const NfcChipView({
    required this.turn,
    required this.tilt,
    required this.zoom,
    required this.focus,
  });

  final double turn;
  final double tilt;
  final double zoom;
  final Offset focus;

  /// From [a] to [b]. The zoom changes by ratio, so it feels even.
  static NfcChipView lerp(NfcChipView a, NfcChipView b, double t) {
    if (t <= 0) return a;
    if (t >= 1) return b;
    return NfcChipView(
      turn: a.turn + (b.turn - a.turn) * t,
      tilt: a.tilt + (b.tilt - a.tilt) * t,
      zoom: a.zoom * math.pow(b.zoom / a.zoom, t),
      focus: Offset.lerp(a.focus, b.focus, t)!,
    );
  }
}

/// The sizes and places in the chip scene for one kind of document and one
/// way of starting. Everything is measured from the phone's middle, x to the
/// right, y down, z towards the viewer of the phone's screen.
class NfcChipLayout {
  NfcChipLayout(DocumentType type, this.start)
    : timeline = NfcChipTimeline.of(start),
      face = switch (type) {
        DocumentType.passport => DocumentFaceKind.passportCover,
        DocumentType.identityCard ||
        DocumentType.residencePermit => DocumentFaceKind.idCardFront,
        DocumentType.drivingLicence => DocumentFaceKind.drivingLicenceFront,
      },
      // The closed passport stands upright.
      document = type == DocumentType.passport
          ? const Size(110, 156)
          : const Size(116, 73),
      thick = type == DocumentType.passport ? 5 : 2,
      edge = switch (type) {
        DocumentType.passport => _passportSide,
        DocumentType.identityCard ||
        DocumentType.residencePermit => DocumentColors.idEdge,
        DocumentType.drivingLicence => DocumentColors.licenceEdge,
      };

  /// The picture the scene is drawn for.
  static const Size size = Size(320, 256);

  /// The phone, standing upright, and how thick it is.
  static const Size phone = Size(96, 198);
  static const double phoneThick = 13;

  /// How high the phone's middle stands over the table.
  static const double _phoneUp = 124;

  /// How far behind the phone the document travels round it.
  static const double _clear = 64;

  static const _passportSide = Color(0xFF5E1322);

  final NfcChipStart start;
  final NfcChipTimeline timeline;

  /// The side the document is known by, which faces the viewer.
  final DocumentFaceKind face;

  /// The document as it stands, how thick it is, and the colour of its side.
  final Size document;
  final double thick;
  final Color edge;

  bool get _needsTap => start == NfcChipStart.onTap;

  /// The spot on the back that reads the chip.
  double get spotY => _needsTap ? -phone.height / 2 + 42 : -6;

  /// Where the progress ring's middle is on the phone.
  double get ringY => _needsTap ? -phone.height / 2 + 4 + 29 + 23 : -6;

  /// How far behind the phone's middle the document's middle is when it
  /// lies against the back.
  double get _touch => phoneThick / 2 + thick / 2 + 0.5;

  /// Close and straight from the front: phone and document side by side,
  /// filling the picture.
  NfcChipView get near => NfcChipView(
    turn: 0,
    tilt: 0,
    zoom: 1.14,
    focus: Offset(-(document.width + 16) / 2, 0),
  );

  /// Further off and from the phone's side, as the document reaches its
  /// back.
  NfcChipView get side =>
      const NfcChipView(turn: 72, tilt: 12, zoom: 0.88, focus: Offset(0, -16));

  /// Straight from the front, the phone and the document behind it both
  /// whole: the view for the tap on Start.
  NfcChipView get whole {
    final top = math.min(-phone.height / 2, spotY - document.height / 2);
    final bottom = math.max(phone.height / 2, spotY + document.height / 2);
    return NfcChipView(
      turn: 0,
      tilt: 0,
      zoom: [
        1.18,
        size.height / (bottom - top + 18),
        size.width / (math.max(phone.width, document.width) + 18),
      ].reduce(math.min),
      focus: Offset(0, (top + bottom) / 2),
    );
  }

  /// Straight from the front on the ring on the screen, to watch the
  /// progress: as close as it can be with the whole document still in the
  /// picture (behind the phone), and aimed at the ring unless that would
  /// push part of the document out. Where the read starts by itself the
  /// ring is in the middle of the screen, and the whole phone stays in the
  /// picture as well.
  NfcChipView get screen {
    final zoom = [
      1.9,
      size.height / (document.height + 16),
      size.width / (document.width + 16),
      if (!_needsTap) size.height / (phone.height + 18),
    ].reduce(math.min);
    final reach = size.height / 2 / zoom - 8 - document.height / 2;
    return NfcChipView(
      turn: 0,
      tilt: 0,
      zoom: zoom,
      focus: Offset(
        0,
        _needsTap ? math.max(spotY - reach, math.min(spotY + reach, -38)) : 0,
      ),
    );
  }

  /// Where the document's middle is. Two moves: [round] takes it from
  /// beside the phone (on its left, 0) to behind it, well clear of it (1);
  /// [press] then takes it straight forward until it lies against the back.
  ({Offset at, double depth}) documentAt(double round, double press) => (
    at: Offset(
      -(phone.width / 2 + document.width / 2 + 16) * (1 - round),
      spotY +
          (document.height / 2 - phone.height / 2 + 30 - spotY) * (1 - round),
    ),
    depth: -(_touch * math.min(1, press) + _clear * round * (1 - press).abs()),
  );

  /// The scene as [view] sees it: from the scene's own space (the phone's
  /// middle at the origin) to the picture.
  Matrix4 seenFrom(NfcChipView view) => Matrix4.identity()
    ..translateByDouble(size.width / 2, size.height / 2, 0, 1)
    ..scaleByDouble(view.zoom, view.zoom, view.zoom, 1)
    ..rotateX(-view.tilt * degree)
    ..rotateY(view.turn * degree)
    ..translateByDouble(-view.focus.dx, -view.focus.dy, 0, 1);

  /// Where the document is in the picture at [frame].
  Rect documentBounds(NfcChipFrame frame) => MatrixUtils.transformRect(
    seenFrom(frame.view)..translateByDouble(
      frame.document.dx,
      frame.document.dy,
      frame.documentDepth,
      1,
    ),
    Rect.fromCenter(
      center: Offset.zero,
      width: document.width,
      height: document.height,
    ),
  );

  /// Where the phone's front is in the picture at [frame].
  Rect phoneBounds(NfcChipFrame frame) => MatrixUtils.transformRect(
    seenFrom(frame.view)..translateByDouble(0, 0, phoneThick / 2, 1),
    Rect.fromCenter(
      center: Offset.zero,
      width: phone.width,
      height: phone.height,
    ),
  );
}

/// Everything that moves in the chip picture at one moment.
class NfcChipFrame {
  const NfcChipFrame._({
    required this.view,
    required this.document,
    required this.documentDepth,
    required this.progress,
    required this.done,
    required this.percent,
    required this.waves,
    required this.sheet,
    required this.buttonDown,
    required this.touch,
    required this.rings,
  });

  /// The picture at [ms] of the loop.
  factory NfcChipFrame.at(NfcChipLayout layout, double ms) {
    final timeline = layout.timeline;
    const rest = NfcChipTimeline.rest;
    const rise = NfcChipTimeline.rise;
    const there = NfcChipTimeline.there;
    const tapAt = NfcChipTimeline.tapAt;
    const back = NfcChipTimeline.back;
    final from = timeline.readFrom;
    final until = timeline.readUntil;
    final leave = timeline.leaveAt;

    final done =
        seg(ms, until, until + 300) * (1 - seg(ms, leave, leave + 300));
    final progress = ms >= leave
        ? 1 - seg(ms, leave, leave + 300)
        : clamp01((ms - from) / timeline.read);
    final reading = ms >= from && ms < leave && done < 0.5;

    // Pulls back and turns to the side while the document travels; comes
    // round to the front again; moves in on the ring (after a tap: only
    // part-way through the read); returns to the start.
    var view = NfcChipView.lerp(
      layout.near,
      layout.side,
      seg(ms, rest, rest + 0.6 * rise),
    );
    if (timeline.needsTap) {
      view = NfcChipView.lerp(
        view,
        layout.whole,
        seg(ms, there + 600, there + 2400),
      );
      view = NfcChipView.lerp(
        view,
        layout.screen,
        seg(ms, from + 0.3 * timeline.read, from + 0.68 * timeline.read),
      );
    } else {
      view = NfcChipView.lerp(
        view,
        layout.screen,
        seg(ms, there + 1300, there + 3900),
      );
    }
    view = NfcChipView.lerp(view, layout.near, seg(ms, leave, leave + back));

    // Coming out, the same two moves in reverse.
    final place = layout.documentAt(
      seg(ms, rest, rest + 0.6 * rise) -
          seg(ms, leave + 0.35 * back, leave + back),
      seg(ms, rest + 0.72 * rise, there, easeOut) -
          seg(ms, leave, leave + 0.35 * back, easeInto),
    );

    // Two rings, one after the other, each once.
    final pulse = ms >= timeline.ringsAt && ms < from
        ? ms - timeline.ringsAt
        : -1.0;
    NfcChipRing ring(int i) {
      final phase = pulse < 0
          ? -1.0
          : (pulse - i * timeline.ringGap) / timeline.ringDuration;
      return NfcChipRing(
        scale: 0.3 + 0.9 * math.max(0, phase),
        opacity: phase >= 0 && phase <= 1 ? 0.8 * (1 - phase) : 0,
      );
    }

    // A finger lands on Start, presses, lifts; the sheet slides up over the
    // button. After the check it slides away again.
    final tap = timeline.needsTap;
    return NfcChipFrame._(
      view: view,
      document: place.at,
      documentDepth: place.depth,
      progress: progress,
      done: done,
      percent: reading ? 1 - done * 2 : 0,
      waves: reading || done > 0 ? 0 : 1,
      sheet: tap
          ? seg(ms, timeline.sheetAt, tapAt + 1250, easeOut) -
                seg(ms, leave + 150, leave + 650, easeInto)
          : 0,
      buttonDown: tap
          ? math.sin(math.pi * seg(ms, tapAt + 250, tapAt + 650))
          : 0,
      touch: tap
          ? seg(ms, tapAt, tapAt + 200, easeOut) *
                (1 - seg(ms, tapAt + 600, tapAt + 800))
          : 0,
      rings: (ring(0), ring(1)),
    );
  }

  /// The picture while the chip is really being read, [progress] (0 to 1)
  /// done: the document against the back, the view close and straight-on,
  /// the system's sheet up where the read starts with a tap.
  factory NfcChipFrame.reading(NfcChipLayout layout, double progress) {
    final place = layout.documentAt(1, 1);
    final done = progress >= 1;
    return NfcChipFrame._(
      view: layout.screen,
      document: place.at,
      documentDepth: place.depth,
      progress: clamp01(progress),
      done: done ? 1 : 0,
      percent: done ? 0 : 1,
      waves: 0,
      sheet: layout.timeline.needsTap ? 1 : 0,
      buttonDown: 0,
      touch: 0,
      rings: (NfcChipRing.none, NfcChipRing.none),
    );
  }

  /// The picture of the wait when it has to stand still: straight-on, the
  /// document against the back, the ring empty, the Start button (where
  /// there is one) not yet tapped.
  factory NfcChipFrame.still(NfcChipLayout layout) {
    final place = layout.documentAt(1, 1);
    return NfcChipFrame._(
      view: layout.timeline.needsTap ? layout.whole : layout.screen,
      document: place.at,
      documentDepth: place.depth,
      progress: 0,
      done: 0,
      percent: 0,
      waves: 1,
      sheet: 0,
      buttonDown: 0,
      touch: 0,
      rings: (NfcChipRing.none, NfcChipRing.none),
    );
  }

  /// On the way from [a] to [b].
  static NfcChipFrame lerp(NfcChipFrame a, NfcChipFrame b, double t) {
    if (t <= 0) return a;
    if (t >= 1) return b;
    double mix(double from, double to) => from + (to - from) * t;
    NfcChipRing ring(NfcChipRing from, NfcChipRing to) => NfcChipRing(
      scale: mix(from.scale, to.scale),
      opacity: mix(from.opacity, to.opacity),
    );
    return NfcChipFrame._(
      view: NfcChipView.lerp(a.view, b.view, t),
      document: Offset.lerp(a.document, b.document, t)!,
      documentDepth: mix(a.documentDepth, b.documentDepth),
      progress: mix(a.progress, b.progress),
      done: mix(a.done, b.done),
      percent: mix(a.percent, b.percent),
      waves: mix(a.waves, b.waves),
      sheet: mix(a.sheet, b.sheet),
      buttonDown: mix(a.buttonDown, b.buttonDown),
      touch: mix(a.touch, b.touch),
      rings: (ring(a.rings.$1, b.rings.$1), ring(a.rings.$2, b.rings.$2)),
    );
  }

  final NfcChipView view;

  /// The document's middle, from the phone's middle, and how far behind the
  /// phone's middle it is (negative: behind).
  final Offset document;
  final double documentDepth;

  /// How far the ring on the screen is filled (0 to 1).
  final double progress;

  /// How far the ring has turned into the check.
  final double done;

  /// The opacity of the percentage and of the waves symbol in the ring.
  final double percent;
  final double waves;

  /// How far the system's sheet is up, and the app behind it dimmed.
  final double sheet;

  /// How far the Start button is pressed in, and the opacity of the touch
  /// mark on it.
  final double buttonDown;
  final double touch;

  /// The two rings that go out from the spot that reads.
  final (NfcChipRing, NfcChipRing) rings;
}

/// A ring going out from the spot that reads: its size as a share of its
/// full size, and its opacity.
class NfcChipRing {
  const NfcChipRing({required this.scale, required this.opacity});

  static const none = NfcChipRing(scale: 0.3, opacity: 0);

  final double scale;
  final double opacity;
}

/// The picture of the chip step, as on the canvas (Document scan animation,
/// "The chip step"): a phone standing upright, a document that goes against
/// its back, and a camera move around them.
///
/// Without [progress] it is the wait, on a loop ([NfcChipTimeline]): phone
/// and document side by side seen from the front; the view turns to the
/// phone's side while the document travels round to behind it and presses
/// against the back; where the read needs a tap the view comes round, a
/// touch mark presses Start and the system's sheet slides up; rings go out
/// from the spot that reads; the ring on the phone's screen fills to a
/// check; and the document comes back out.
///
/// With [progress] (0 to 1) the chip is really being read: the document
/// stays against the back, the view stays close and straight-on, and the
/// ring on the screen shows [progress]. The picture moves from the one to
/// the other in half a second.
///
/// It stands still when the platform asks for less motion and under
/// integration tests (so `pumpAndSettle` can finish). It fits itself in the
/// room it gets, at most [maxSize]. Purely decorative: it has no semantics.
class NfcChipScene extends StatefulWidget {
  const NfcChipScene({
    required this.documentType,
    required this.start,
    this.progress,
    super.key,
  });

  final DocumentType documentType;
  final NfcChipStart start;

  /// How far the real read is; null while waiting for the chip.
  final double? progress;

  /// The largest the picture gets.
  static const Size maxSize = Size(360, 288);

  @override
  State<NfcChipScene> createState() => NfcChipSceneState();
}

class NfcChipSceneState extends State<NfcChipScene>
    with TickerProviderStateMixin {
  static const _change = Duration(milliseconds: 500);

  late NfcChipLayout _layout = NfcChipLayout(widget.documentType, widget.start);

  /// The place in the wait's loop, 0 to 1.
  late final _loop = AnimationController(vsync: this);

  /// The way from [_from] to what the picture shows now, 0 to 1.
  late final _blend = AnimationController(
    vsync: this,
    duration: _change,
    value: 1,
  );
  NfcChipFrame? _from;

  late final Listenable _moving = Listenable.merge([_loop, _blend]);

  bool _still = false;
  bool _started = false;

  /// What the picture shows now.
  NfcChipFrame get frame {
    final to = _shown(widget);
    final from = _from;
    if (from == null || _blend.value >= 1) return to;
    return NfcChipFrame.lerp(from, to, easeInOut(_blend.value));
  }

  /// The place in the loop, in ms.
  double get ms => _loop.value * _layout.timeline.loop;

  NfcChipFrame _shown(NfcChipScene widget) {
    final progress = widget.progress;
    if (progress != null) return NfcChipFrame.reading(_layout, progress);
    if (_still) return NfcChipFrame.still(_layout);
    return NfcChipFrame.at(_layout, ms);
  }

  /// Runs the wait's loop from its start, or stops it.
  void _run() {
    _loop.stop();
    _loop.duration = Duration(milliseconds: _layout.timeline.loop.round());
    _loop.value = 0;
    if (!_still && widget.progress == null) _loop.repeat();
  }

  /// Moves on from [from] instead of jumping.
  void _moveOnFrom(NfcChipFrame from) {
    if (_still) return;
    _from = from;
    _blend.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = motionStill(context);
    if (_started && still == _still) return;
    _started = true;
    _still = still;
    if (still) {
      _from = null;
      _blend.value = 1;
    }
    _run();
  }

  @override
  void didUpdateWidget(NfcChipScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.documentType != widget.documentType ||
        oldWidget.start != widget.start) {
      _layout = NfcChipLayout(widget.documentType, widget.start);
      _from = null;
      _blend.value = 1;
      _run();
    } else if ((oldWidget.progress == null) != (widget.progress == null)) {
      final from = _shown(oldWidget);
      _run();
      _moveOnFrom(from);
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    _blend.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return ExcludeSemantics(
      child: ConstrainedBox(
        constraints: BoxConstraints.loose(NfcChipScene.maxSize),
        child: AspectRatio(
          aspectRatio: NfcChipLayout.size.aspectRatio,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _ChipScenePainter(
                layout: _layout,
                frame: () => frame,
                moving: _moving,
                look: _Look(
                  dark: palette.isDark,
                  track: palette.infoSurface,
                  font: palette.body(8),
                  startLabel: context.tr("document_flow.start"),
                  sheetTitle: context.tr("document_flow.nfc.sheet_title"),
                  sheetCancel: context.tr("document_flow.cancel"),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What the scene's look depends on outside its own motion: the theme and
/// the words on the drawn phone.
class _Look {
  const _Look({
    required this.dark,
    required this.track,
    required this.font,
    required this.startLabel,
    required this.sheetTitle,
    required this.sheetCancel,
  });

  final bool dark;

  /// The track of the progress ring.
  final Color track;

  /// The font of the words on the drawn phone.
  final TextStyle font;

  final String startLabel;
  final String sheetTitle;
  final String sheetCancel;

  @override
  bool operator ==(Object other) =>
      other is _Look &&
      other.dark == dark &&
      other.track == track &&
      other.font == font &&
      other.startLabel == startLabel &&
      other.sheetTitle == sheetTitle &&
      other.sheetCancel == sheetCancel;

  @override
  int get hashCode =>
      Object.hash(dark, track, font, startLabel, sheetTitle, sheetCancel);
}

class _ChipScenePainter extends CustomPainter {
  _ChipScenePainter({
    required this.layout,
    required this.frame,
    required Listenable moving,
    required this.look,
  }) : super(repaint: moving);

  final NfcChipLayout layout;
  final NfcChipFrame Function() frame;
  final _Look look;

  static const _white = Color(0xFFFFFFFF);
  static const _black = Color(0xFF000000);
  static const _phoneSide = Color(0xFF2C3139);
  static const _startButton = Color(0xFFBA3354);
  static const _success = YiviPalette.successMark;

  bool get _dark => look.dark;
  Color get _table => _dark ? const Color(0xFF262C35) : const Color(0xFFEEF2F6);
  Color get _shadow =>
      _dark ? const Color(0x99000000) : const Color(0x4D141E2D);
  Color get _ink => _dark ? _white : const Color(0xFF1B2027);
  Color get _sheet => _dark ? const Color(0xFF2A2D33) : _white;
  Color get _sheetText =>
      _dark ? const Color(0xFFA3ACB8) : const Color(0xFF6B7280);
  Color get _sheetButton =>
      _dark ? const Color(0xFF3C4048) : const Color(0xFFE9EBEF);
  Color get _sheetIcon =>
      _dark ? const Color(0xFF7FB0FF) : DocumentColors.scanBlue;

  /// The phone's screen, inside its body.
  static const _screen = Rect.fromLTWH(4, 4, 88, 190);

  /// The app on the phone's screen: light in light mode, dark in dark mode.
  late final ui.Shader _app = ui.Gradient.linear(
    Offset.zero,
    Offset(0, _screen.height),
    _dark
        ? const [
            DocumentColors.phoneScreenTop,
            DocumentColors.phoneScreenBottom,
          ]
        : const [Color(0xFFFBFCFD), Color(0xFFEEF1F5)],
  );

  /// The phone's shadow on the table, soft at its edge; drawn in the
  /// table's own plane, so it lies flat however the view is turned.
  late final ui.Shader _shadowFill = ui.Gradient.radial(
    Offset.zero,
    62,
    [
      _shadow,
      _shadow.withValues(alpha: _shadow.a * 0.82),
      _shadow.withValues(alpha: _shadow.a * 0.3),
      _shadow.withValues(alpha: 0),
    ],
    const [0, 0.55, 0.8, 1],
  );

  /// The NFC waves in the ring, on the ring's 46 grid.
  static final Path _waves = Path()
    ..moveTo(20, 20)
    ..relativeArcToPoint(const Offset(0, 6), radius: const Radius.circular(4.2))
    ..moveTo(23.5, 17.3)
    ..relativeArcToPoint(
      const Offset(0, 11.4),
      radius: const Radius.circular(8),
    )
    ..moveTo(27, 14.8)
    ..relativeArcToPoint(
      const Offset(0, 16.4),
      radius: const Radius.circular(11.6),
    );

  /// The check in the ring, on the ring's 46 grid.
  static final Path _tick = Path()
    ..moveTo(15.5, 23.6)
    ..relativeLineTo(5, 5)
    ..lineTo(31, 18);

  /// The sheet's symbol (a phone between waves) and its check, on a 38 grid.
  static final Path _sheetGlyph = Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(14.5, 10, 9, 18),
        const Radius.circular(2),
      ),
    )
    ..moveTo(27, 14.5)
    ..relativeArcToPoint(const Offset(0, 9), radius: const Radius.circular(6.5))
    ..moveTo(11, 14.5)
    ..relativeArcToPoint(
      const Offset(0, 9),
      radius: const Radius.circular(6.5),
      clockwise: false,
    );
  static final Path _sheetTick = Path()
    ..moveTo(12.5, 19.5)
    ..relativeLineTo(4.5, 4.5)
    ..relativeLineTo(8.5, -9);

  /// The words, laid out once.
  final Map<(String, double, FontWeight, Color), TextPainter> _texts = {};

  TextPainter _text(String text, double size, FontWeight weight, Color color) =>
      _texts.putIfAbsent(
        (text, size, weight, color),
        () => TextPainter(
          text: TextSpan(
            text: text,
            style: look.font.copyWith(
              fontSize: size,
              fontWeight: weight,
              height: 1,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout(),
      );

  /// Draws [text] with its middle at [at]. Only words at full strength are
  /// kept: the others are on their way in or out.
  void _write(
    Canvas canvas,
    String text,
    Offset at, {
    required double size,
    required FontWeight weight,
    required Color color,
    double opacity = 1,
  }) {
    if (opacity <= 0) return;
    final painter = opacity >= 1
        ? _text(text, size, weight, color)
        : (TextPainter(
            text: TextSpan(
              text: text,
              style: look.font.copyWith(
                fontSize: size,
                fontWeight: weight,
                height: 1,
                color: color.withValues(alpha: color.a * opacity),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout());
    painter.paint(canvas, at - painter.size.center(Offset.zero));
    if (opacity < 1) painter.dispose();
  }

  /// A plane of the scene parallel to the phone's screen, [depth] in front
  /// of the phone's middle, with its origin at ([x], [y]) from that middle.
  static Matrix4 _plane(Matrix4 scene, double x, double y, double depth) =>
      scene.clone()..translateByDouble(x, y, depth, 1);

  /// A rounded slab around the origin.
  static void _slab(Canvas canvas, Size size, double radius, Color color) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset.zero,
          width: size.width,
          height: size.height,
        ),
        Radius.circular(radius),
      ),
      Paint()..color = color,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final frame = this.frame();
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / NfcChipLayout.size.width);

    final scene = layout.seenFrom(frame.view);
    // Whether the view is turned or tilted: straight from the front nothing
    // of the table or of the sides shows.
    final m = scene.storage;
    final fromAside = m[8].abs() + m[9].abs() > 0.004;

    if (frame.view.tilt > 0.05) _paintTable(canvas, scene);
    _paintRings(canvas, scene, frame);
    _paintDocument(canvas, scene, frame, fromAside);
    _paintPhone(canvas, scene, frame, fromAside);
    canvas.restore();
  }

  /// The small table slab under the phone, and the phone's shadow on it.
  void _paintTable(Canvas canvas, Matrix4 scene) {
    enterPlane(
      canvas,
      scene.clone()
        ..translateByDouble(0, NfcChipLayout._phoneUp, 0, 1)
        ..rotateX(90 * degree),
    );
    _slab(canvas, const Size(240, 190), 28, _table);
    canvas.scale(1, 44 / 104);
    canvas.drawCircle(Offset.zero, 62, Paint()..shader = _shadowFill);
    canvas.restore();
  }

  /// The rings that go out from the spot that reads: facing the viewer,
  /// behind the document.
  void _paintRings(Canvas canvas, Matrix4 scene, NfcChipFrame frame) {
    final (first, second) = frame.rings;
    if (first.opacity <= 0 && second.opacity <= 0) return;
    final m = scene.storage;
    final y = layout.spotY;
    final z = -(NfcChipLayout.phoneThick / 2 + layout.thick / 2);
    final spot = Offset(
      m[4] * y + m[8] * z + m[12],
      m[5] * y + m[9] * z + m[13],
    );
    for (final ring in [first, second]) {
      if (ring.opacity <= 0) continue;
      final scale = ring.scale * frame.view.zoom;
      canvas.drawCircle(
        spot,
        (52 - 1.25) * scale,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * scale
          ..color = DocumentColors.scanBlue.withValues(alpha: ring.opacity),
      );
    }
  }

  /// The document: a leaf with some thickness, showing the side it is known
  /// by.
  void _paintDocument(
    Canvas canvas,
    Matrix4 scene,
    NfcChipFrame frame,
    bool fromAside,
  ) {
    final at = frame.document;
    final depth = frame.documentDepth;
    final thick = layout.thick;
    final passport = layout.face == DocumentFaceKind.passportCover;
    if (fromAside) {
      final slabs = passport ? 4 : 2;
      for (var i = 0; i < slabs; i++) {
        final z = -thick / 2 + 0.6 + i * (thick - 1.2) / (slabs - 1);
        enterPlane(canvas, _plane(scene, at.dx, at.dy, depth + z));
        _slab(canvas, layout.document, passport ? 8 : 9, layout.edge);
        canvas.restore();
      }
    }
    // The drawing at the document's size in the scene; the passport's cover
    // comes out a hair wider than its leaf, as on the canvas.
    final face = layout.face.size;
    final scale = layout.document.height > layout.document.width
        ? layout.document.height / face.height
        : layout.document.width / face.width;
    enterPlane(
      canvas,
      _plane(
        scene,
        at.dx - face.width * scale / 2,
        at.dy - layout.document.height / 2,
        depth + thick / 2,
      ),
    );
    canvas.scale(scale);
    DocumentFaces.paint(canvas, layout.face, zone: _plainZone);
    canvas.restore();
  }

  /// The machine readable line of the licence without the camera's outline.
  static const _plainZone = ScanZoneLook(color: Color(0x00000000), tint: 0);

  /// The phone: its solid body, and its screen with the app on it.
  void _paintPhone(
    Canvas canvas,
    Matrix4 scene,
    NfcChipFrame frame,
    bool fromAside,
  ) {
    const phone = NfcChipLayout.phone;
    const thick = NfcChipLayout.phoneThick;
    // The body between back and screen: a stack of slabs, so the phone has
    // real thickness with round corners.
    if (fromAside) {
      for (var i = 0; i < 9; i++) {
        final z = -thick / 2 + 0.8 + i * (thick - 1.6) / 8;
        enterPlane(canvas, _plane(scene, 0, 0, z));
        _slab(canvas, phone, 20, _phoneSide);
        canvas.restore();
      }
    }

    enterPlane(
      canvas,
      _plane(scene, -phone.width / 2, -phone.height / 2, thick / 2),
    );
    final shape = RRect.fromRectAndRadius(
      Offset.zero & phone,
      const Radius.circular(20),
    );
    canvas.drawRRect(shape, Paint()..color = DocumentColors.phoneBody);
    if (_dark) {
      // A thin light rim, so the phone does not sink into the background.
      canvas.drawRRect(
        shape.deflate(0.5),
        Paint()
          ..color = const Color(0x2EFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
    canvas.clipRRect(
      RRect.fromRectAndRadius(_screen, const Radius.circular(16)),
    );
    canvas.translate(_screen.left, _screen.top);
    _paintApp(canvas, frame);
    canvas.restore();
  }

  /// The phone's screen, from its top left corner: the app's progress ring,
  /// and where the read starts with a tap the Start button, the touch mark
  /// and the system's sheet.
  void _paintApp(Canvas canvas, NfcChipFrame frame) {
    final screen = _screen.size;
    final middle = screen.width / 2;
    final tap = layout.timeline.needsTap;
    canvas.drawRect(Offset.zero & screen, Paint()..shader = _app);

    canvas.save();
    canvas.translate(
      middle - 23,
      NfcChipLayout.phone.height / 2 + layout.ringY - _screen.top - 23,
    );
    _paintProgress(canvas, frame);
    canvas.restore();

    if (!tap) {
      // The camera hole.
      canvas.drawCircle(Offset(middle, 9), 4, Paint()..color = _black);
      return;
    }

    // Start: it dips and darkens under the finger.
    final down = frame.buttonDown;
    const button = Rect.fromLTWH(8, 159, 72, 21);
    canvas.save();
    canvas.translate(button.center.dx, button.center.dy);
    canvas.scale(1 - 0.05 * down);
    _slab(
      canvas,
      button.size,
      3,
      Color.lerp(_startButton, _black, 0.14 * down)!,
    );
    _write(
      canvas,
      look.startLabel,
      Offset.zero,
      size: 8,
      weight: FontWeight.w700,
      color: _white,
    );
    canvas.restore();

    if (frame.touch > 0) {
      final at = Offset(middle, 169);
      final r = 14 * (1.25 - 0.4 * down);
      canvas.drawCircle(
        at.translate(0, 2),
        r,
        Paint()
          ..color = _black.withValues(alpha: 0.25 * frame.touch)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawCircle(
        at,
        r,
        Paint()..color = _white.withValues(alpha: 0.6 * frame.touch),
      );
      canvas.drawCircle(
        at,
        r + 0.75,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = _black.withValues(alpha: 0.28 * frame.touch),
      );
    }

    if (frame.sheet > 0) _paintSheet(canvas, frame);

    // The Dynamic Island.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(middle - 13.5, 5, 27, 8.5),
        const Radius.circular(4.25),
      ),
      Paint()..color = _black,
    );
  }

  /// The app's progress ring on its 46 grid: green on a soft blue track.
  /// In it the waves symbol while waiting, the percentage while reading,
  /// the check when done.
  void _paintProgress(Canvas canvas, NfcChipFrame frame) {
    const middle = Offset(23, 23);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawCircle(
      middle,
      19,
      stroke
        ..strokeWidth = 3.5
        ..color = look.track,
    );
    if (frame.progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: middle, radius: 19),
        -math.pi / 2,
        2 * math.pi * frame.progress,
        false,
        stroke..color = _success,
      );
    }
    if (frame.waves > 0) {
      canvas.drawPath(
        _waves,
        stroke
          ..strokeWidth = 2
          ..color = _ink.withValues(alpha: frame.waves),
      );
    }
    _write(
      canvas,
      "${(frame.progress * 100).round()}%",
      const Offset(23, 23.4),
      size: 11,
      weight: FontWeight.w700,
      color: _ink,
      opacity: clamp01(frame.percent),
    );
    if (frame.done > 0) {
      canvas.drawPath(
        _tick,
        stroke
          ..strokeWidth = 3
          ..color = _success.withValues(alpha: frame.done),
      );
    }
  }

  /// The system's scan sheet over the lower part of the screen, the app
  /// dimmed behind it.
  void _paintSheet(Canvas canvas, NfcChipFrame frame) {
    final screen = _screen.size;
    final middle = screen.width / 2;
    canvas.drawRect(
      Offset.zero & screen,
      Paint()..color = _black.withValues(alpha: 0.28 * clamp01(frame.sheet)),
    );

    const height = 96.0;
    final top = screen.height - 3 - height + (1 - frame.sheet) * height * 1.08;
    canvas.save();
    canvas.translate(0, top);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(3, 0, screen.width - 6, height),
        const Radius.circular(14),
      ),
      Paint()..color = _sheet,
    );
    _write(
      canvas,
      look.sheetTitle,
      Offset(middle, 12.75),
      size: 7.5,
      weight: FontWeight.w600,
      color: _sheetText,
    );

    // A circle with a phone between waves; a check once the read is done.
    canvas.save();
    canvas.translate(middle - 19, 21.5);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawCircle(const Offset(19, 19), 16.5, stroke..color = _sheetIcon);
    if (frame.done < 1) {
      canvas.drawPath(
        _sheetGlyph,
        stroke..color = _sheetIcon.withValues(alpha: 1 - frame.done),
      );
    }
    if (frame.done > 0) {
      canvas.drawPath(
        _sheetTick,
        stroke
          ..strokeWidth = 2.6
          ..color = _success.withValues(alpha: frame.done),
      );
    }
    canvas.restore();

    canvas.translate(middle, 73.25);
    _slab(canvas, const Size(66, 17.5), 6, _sheetButton);
    _write(
      canvas,
      look.sheetCancel,
      Offset.zero,
      size: 7.5,
      weight: FontWeight.w600,
      color: _ink,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ChipScenePainter old) =>
      old.layout != layout || old.look != look || old.frame != frame;
}

part of "disclosure_feedback_screen.dart";

/// The place of card [i] as drawn.
({double dx, double dy, double turn}) _drawnPlace(
  List<(double, double, double)> places,
  int i,
) {
  final (dx, dy, turn) = places[i];
  return (dx: dx, dy: dy, turn: turn);
}

/// Where card [i] of [count] goes in a pile drawn for three ([three]: the
/// front card, the second, the third, each as right, down and turn in
/// degrees). Up to three, as drawn. More fit in the same room: from the
/// front card to where the third is, evenly, turned from the second's turn
/// to the third's; the front card keeps its own.
({double dx, double dy, double turn}) _pilePlace(
  List<(double, double, double)> three,
  int i,
  int count,
) {
  if (count <= 3) return _drawnPlace(three, i);
  final (lastX, lastY, lastTurn) = three[2];
  final f = i / (count - 1);
  final turn = i == 0
      ? three[0].$3
      : three[1].$3 + (lastTurn - three[1].$3) * (i - 1) / (count - 2);
  return (dx: lastX * f, dy: lastY * f, turn: turn);
}

/// Where small card [i] of [count] goes on the logo's corner ([three]: as
/// drawn for three, the front card first). Up to three, as drawn. More go on
/// the same way behind them, each a little further up and to the right, so
/// every card shows: the step of the drawn three (5.5) while the stack stays
/// within 30 of the front card, closer for more; the turns spread from the
/// second's to past the third's.
({double dx, double dy, double turn}) miniPlace(
  List<(double, double, double)> three,
  int i,
  int count,
) {
  if (count <= 3 || i == 0) return _drawnPlace(three, i);
  final step = math.min(5.5, 30 / (count - 1));
  final (_, _, second) = three[1];
  final (_, _, third) = three[2];
  final last = third + 4;
  return (
    dx: step * i,
    dy: -step * i,
    turn: second + (last - second) * (i - 1) / (count - 2),
  );
}

/// The shared cards handed to who asked: the cards as a pile (300 × 200:
/// pictures 260 wide, the first on top turned −3°, the next 12 right and 10
/// up turned 2°, the third 22 right and 18 up turned 6°; more share that
/// room, see [_pilePlace]) under the requestor's logo (112). Once the cards
/// are in place ([start], after they have flown in), each in turn, the front
/// one first, is lifted, rises into the logo while it tilts away and shrinks,
/// and is gone; the logo takes each in with a small swell. Then the logo
/// settles in the middle where the pile was, a ring goes out from it, the
/// green check pops on, and all the cards come back small on the logo's
/// bottom left corner, the back one first ([miniPlace]). With reduce motion:
/// the logo with the check and the small cards.
class _Handover extends StatefulWidget {
  final TrustedParty requestor;
  final List<Credential> cards;
  final List<GlobalKey> cardKeys;

  /// Where the logo is while it is up, for its flight in ([DoneFlight]).
  final GlobalKey logoKey;

  /// How long to wait before the first card goes: until the cards have
  /// landed in the pile.
  final Duration start;

  const _Handover({
    required this.requestor,
    required this.cards,
    required this.cardKeys,
    required this.logoKey,
    required this.start,
  });

  static const double width = 300;
  static const double height = 340;
  static const double logo = 112;

  /// The pile's top, under the logo.
  static const double _pileTop = 140;

  static const _places = [
    (0.0, 0.0, -3.0),
    (12.0, -10.0, 2.0),
    (22.0, -18.0, 6.0),
  ];

  /// One card going: lifted, carried up into the logo, gone.
  static const _cardGoes = 1050;

  /// After the last card is in: the logo settles, the ring, the check, the
  /// small cards.
  static const _settles = 520;
  static const _ring = 650;
  static const _check = 360;
  static const _miniAt = 420;
  static const _miniGap = 80;
  static const _mini = 420;

  /// The logo swelling as a card goes in; the ring and the check after the
  /// last card is in.
  static const _swell = 300;
  static const _ringAt = 300;
  static const _checkAt = 320;

  /// When a card is in the logo, as a fraction of its going: before it
  /// has quite faded.
  static const _inAt = 0.92;

  /// A card's going, as fractions of [_cardGoes]: lifted until [_lifted],
  /// carried for [_carried], fading from [_fadeFrom] to the end.
  static const _lifted = 0.2;
  static const _carried = 0.72;
  static const _fadeFrom = 0.88;

  /// The small cards on the logo's corner as drawn for three, the front one
  /// first: right, down, and turn in degrees ([miniPlace]).
  static const _minis = [
    (0.0, 0.0, -8.0),
    (6.0, -6.0, -1.0),
    (11.0, -11.0, 6.0),
  ];

  @override
  State<_Handover> createState() => _HandoverState();
}

class _HandoverState extends State<_Handover>
    with SingleTickerProviderStateMixin {
  late final int _count = widget.cards.length;

  /// Between two cards going, so that many still go within about a second.
  late final int _gap = _count < 2 ? 0 : math.min(260, 900 ~/ (_count - 1));

  late final int _start = widget.start.inMilliseconds;

  /// When the last card is in the logo.
  late final int _lastIn =
      _start + (_count == 0 ? 0 : (_count - 1) * _gap + _Handover._cardGoes);

  /// Between two small cards coming back: as drawn for up to three; more
  /// share the time two gaps take.
  late final int _miniGap = _count <= 3
      ? _Handover._miniGap
      : 2 * _Handover._miniGap ~/ (_count - 1);

  late final int _total =
      _lastIn +
      [
        _Handover._settles,
        _Handover._ringAt + _Handover._ring,
        _Handover._miniAt +
            math.max(0, _count - 1) * _miniGap +
            _Handover._mini,
      ].reduce(math.max);

  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _total),
  );

  @override
  void initState() {
    super.initState();
    _clock.forward();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  /// How far [ms] is through the beat from [from] lasting [length], 0..1.
  static double _through(double ms, num from, num length) =>
      length <= 0 ? 1 : ((ms - from) / length).clamp(0.0, 1.0);

  static const _carry = Cubic(0.65, 0, 0.35, 1);

  @override
  Widget build(BuildContext context) {
    final still = CardMovement.stillIn(context);
    return SizedBox(
      key: const Key("share_done_handover"),
      width: _Handover.width,
      height: _Handover.height,
      child: AnimatedBuilder(
        animation: _clock,
        builder: (context, _) {
          final ms = still ? _total.toDouble() : _clock.value * _total;
          const logo = _Handover.logo;
          const logoLeft = (_Handover.width - logo) / 2;
          // The logo's centre while it is up; where it settles.
          const up = Offset(_Handover.width / 2, logo / 2);
          const settled = (_Handover.height - logo) / 2;
          // Nothing shared: it is there from the start.
          final down = _count == 0
              ? 1.0
              : _carry.transform(_through(ms, _lastIn, _Handover._settles));
          // A small swell as each card goes in.
          var swell = 0.0;
          for (var i = 0; i < _count; i++) {
            final t = _through(ms, _arrives(i), _Handover._swell);
            swell = math.max(swell, math.sin(t * math.pi));
          }
          final ring = _through(
            ms,
            _lastIn + _Handover._ringAt,
            _Handover._ring,
          );
          final check = _through(
            ms,
            _lastIn + _Handover._checkAt,
            _Handover._check,
          );
          return Stack(
            clipBehavior: Clip.none,
            children: [
              // Back to front, so the front card is on top.
              for (var i = _count - 1; i >= 0; i--) ?_card(i, ms, up),
              Positioned(
                left: logoLeft,
                top: settled * down,
                width: logo,
                height: logo,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (ring > 0 && ring < 1)
                      Positioned.fill(
                        child: Transform.scale(
                          scale: 1 + 0.5 * Curves.easeOut.transform(ring),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: YiviPalette.successMark.withValues(
                                  alpha: 0.5 * (1 - ring),
                                ),
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    FlightSpot(
                      flightKey: widget.logoKey,
                      child: Transform.scale(
                        scale: 1 + 0.07 * swell,
                        child: DecoratedBox(
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: _logoShadow,
                                blurRadius: 30,
                                offset: Offset(0, 10),
                              ),
                            ],
                          ),
                          child: ExcludeSemantics(
                            child: requestorAvatar(
                              widget.requestor,
                              size: logo,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_count > 0)
                      Positioned(
                        key: const Key("share_done_minis"),
                        left: -30,
                        bottom: -12,
                        width: 70,
                        height: 46,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // Back to front.
                            for (var i = _count - 1; i >= 0; i--) ?_mini(i, ms),
                          ],
                        ),
                      ),
                    if (check > 0)
                      Positioned(
                        right: -6,
                        bottom: -6,
                        child: Transform.scale(
                          scale: _pop(check),
                          child: const ReceivedCheck(
                            key: Key("share_done_check"),
                            size: 44,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// When card [i] is in the logo.
  double _arrives(int i) =>
      (_start + i * _gap + _Handover._cardGoes * _Handover._inAt).toDouble();

  /// Card [i] at [ms], or null once it is gone: in its place in the pile,
  /// then lifted, then carried up into the logo centred at [logo].
  Widget? _card(int i, double ms, Offset logo) {
    final t = _through(ms, _start + i * _gap, _Handover._cardGoes);
    if (t >= 1) return null;
    final place = _pilePlace(_Handover._places, i, _count);
    final left = 20 + place.dx;
    final top = _Handover._pileTop + 22 + place.dy;
    // Lifted in the first fifth, carried up the rest of the way, gone at
    // the end.
    const lifted = _Handover._lifted, fadeFrom = _Handover._fadeFrom;
    final lift = Curves.easeOut.transform((t / lifted).clamp(0.0, 1.0));
    final go = _carry.transform(
      ((t - lifted) / _Handover._carried).clamp(0.0, 1.0),
    );
    final fade = 1 - ((t - fadeFrom) / (1 - fadeFrom)).clamp(0.0, 1.0);
    const size = Size(260, 164);
    final centre = Offset(left + size.width / 2, top + size.height / 2);
    final to = logo - centre;
    final scale = (1 + 0.04 * lift) * (1 - 0.74 * go);
    final turn = radians(place.turn * (1 - go));
    final up = lift * (1 - go);
    return Positioned(
      left: left,
      top: top,
      width: size.width,
      height: size.height,
      child: Opacity(
        opacity: fade,
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..translateByDouble(to.dx * go, -14 * lift + to.dy * go, 0, 1)
            ..rotateX(radians(22) * go)
            ..scaleByDouble(scale, scale, 1, 1),
          // The spot is the unturned box, where a card flies in to.
          child: FlightSpot(
            flightKey: widget.cardKeys[i],
            child: Transform.rotate(
              angle: turn,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: YiviCorners.cardRadius,
                  boxShadow: [
                    BoxShadow(
                      color: Color.lerp(
                        const Color(0x1F000000),
                        Flight.shadowLifted.color,
                        up,
                      )!,
                      blurRadius: 18 + 20 * up,
                      offset: Offset(0, 6 + 14 * up),
                    ),
                  ],
                ),
                child: CredentialCardArt(
                  credential: widget.cards[i],
                  width: 260,
                  // Cards that overlap: the top of a taller one.
                  tall: TallCard.top,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Small card [i] (0 the front one) at [ms]: out of the logo onto its
  /// corner, the back one first; null before it comes.
  Widget? _mini(int i, double ms) {
    final order = _count - 1 - i;
    final t = _through(
      ms,
      _lastIn + _Handover._miniAt + order * _miniGap,
      _Handover._mini,
    );
    if (t <= 0) return null;
    final e = YiviMotion.ease.transform(t);
    final (:dx, :dy, :turn) = miniPlace(_Handover._minis, i, _count);
    final palette = YiviPalette.of(context);
    return Positioned(
      left: 0,
      bottom: 0,
      width: 58,
      height: 37,
      child: Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(34 + (dx - 34) * e, -30 + (dy + 30) * e),
          child: Transform.rotate(
            angle: radians(turn * e),
            child: Transform.scale(
              scale: 0.3 + 0.7 * e,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_miniRadius),
                  border: Border.all(color: palette.background, width: 2),
                ),
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    borderRadius: BorderRadius.all(
                      Radius.circular(_miniRadius),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _miniShadow,
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(_miniRadius),
                    child: CredentialCardArt(
                      credential: widget.cards[i],
                      width: 58,
                      tall: TallCard.top,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The check's pop: past its size and back.
  static double _pop(double t) {
    final eased = Curves.easeOut.transform(t);
    return eased < 0.7 ? 1.1 * eased / 0.7 : 1.1 - 0.1 * (eased - 0.7) / 0.3;
  }
}

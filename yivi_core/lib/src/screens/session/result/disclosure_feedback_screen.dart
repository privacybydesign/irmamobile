import "dart:math" as math;

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/session_state.dart";
import "../../../providers/wallet_cards_provider.dart";
import "../../../theme/yivi_corners.dart";
import "../../../theme/yivi_motion.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/after_frame.dart";
import "../../../util/angle.dart";
import "../../../util/card_movement.dart";
import "../../../util/i18n.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/credential_card/received_check.dart";
import "../../../widgets/flight/flight.dart";
import "../disclosure/signed_message.dart";
import "../models/disclosure_plan_view.dart";
import "../models/session_outcome.dart";
import "../requestor/requestor_card.dart";
import "done_flight.dart";
import "session_result.dart";
import "signature_stroke.dart";

/// The corners of the small cards: by the logo, and on the signed paper.
const double _miniRadius = 7;

/// The shadows under the requestor's logo, a small card by it, and the
/// signed paper.
const _logoShadow = Color(0x29102846);
const _miniShadow = Color(0x2E102846);
const _paperShadow = Color(0x24102846);

/// "Shared with {requestor}" (or "Signed for {requestor}"), after the share
/// button: the shared cards handed to the requestor's logo, which ends with
/// the green check ([_Handover]; a signed message instead as a sheet of
/// paper, the cards as a small stack on its corner); the title; one sentence (what
/// was shared, where it goes on, that it is in Activity); and what to do
/// now: on iOS on the same phone a box that says to tap ◀ at the top left,
/// else a button (back to the website, or Done).
///
/// Coming from the share screen the cards, the requestor's logo (and the
/// message) fly in from where they were there ([DoneFlight]); the words
/// fade up after them; then the cards are handed over and the check pops on
/// last.
class DisclosureFeedbackScreen extends ConsumerStatefulWidget {
  /// Who asked: their name in the words, their logo that takes the cards.
  final TrustedParty requestor;
  final VoidCallback onDismiss;
  final bool isSignatureSession;

  /// The message that was signed.
  final String? message;

  /// The cards (with only the shared attributes) the user just shared.
  final List<SelectableCredentialInstance> shared;

  /// What to do now: the result is on the other device ([OtherDevice]);
  /// "Back to {host}" ([ReturnTo]) or "Back to the website"
  /// ([BackToWebsite]), which run [onNext]; on iOS the user goes back
  /// themselves, with ◀ at the top left ([GoBackYourself]). None: just
  /// Done.
  final SharedNext? next;
  final VoidCallback? onNext;

  /// The cards received in return (share and receive): the text says the
  /// first is in the app now.
  final List<Credential> received;

  /// The requestor has a follow-up request: the text says so, and the
  /// button is "Verder", which starts it (2.14). Closing gives it up.
  final VoidCallback? onContinue;

  const DisclosureFeedbackScreen({
    super.key,
    required this.requestor,
    required this.onDismiss,
    this.isSignatureSession = false,
    this.message,
    this.shared = const [],
    this.next,
    this.onNext,
    this.received = const [],
    this.onContinue,
  });

  @override
  ConsumerState<DisclosureFeedbackScreen> createState() =>
      DisclosureFeedbackScreenState();
}

class DisclosureFeedbackScreenState
    extends ConsumerState<DisclosureFeedbackScreen>
    with WidgetsBindingObserver {
  /// The signed message; none for a disclosure (whose session has an
  /// empty one).
  String? get _message {
    final message = widget.message;
    return widget.isSignatureSession && message != null && message.isNotEmpty
        ? message
        : null;
  }

  /// Per card of the pile (or the stack on the paper): its unturned box,
  /// where a card flies to.
  late final _cardKeys = List.generate(
    widget.shared.length,
    (i) => GlobalKey(debugLabel: "done_card_$i"),
  );
  final _paperKey = GlobalKey(debugLabel: "done_paper");
  final _logoKey = GlobalKey(debugLabel: "done_logo");

  /// The cards flew in: the words come up after them, and the check pops on.
  late final bool _arriving = DoneFlight.pending;

  @override
  void initState() {
    WidgetsBinding.instance.addObserver(this);
    super.initState();
    if (_arriving) {
      // The places are hidden from the first frame; the flight shows them
      // as each card lands.
      Flight.hide([..._cardKeys, _paperKey, _logoKey]);
      afterFrame(_land);
    }
  }

  void _land() {
    if (!mounted) {
      DoneFlight.reset();
      Flight.show([..._cardKeys, _paperKey, _logoKey]);
      return;
    }
    final cards = _cards(ref.read(walletCardsProvider));
    final flying = DoneFlight.land(
      context,
      cards: [
        for (final (i, c) in cards.indexed)
          (
            key: _cardKeys[i],
            hash: c.hash,
            z: cards.length - i,
            turn: _turnOf(i),
            picture: (size) => CardArtFrame(credential: c, size: size),
          ),
      ],
      paper: _message == null ? null : _paperKey,
      paperCopy: _message == null
          ? null
          : SignedMessage(
              message: _message!,
              clamp: SignedMessage.paperClamp,
              padding: _paperPadding,
            ),
      // The logo takes the cards; on a signed message there is none.
      logo: _message == null ? _logoKey : null,
      logoCopy: requestorAvatar(widget.requestor, size: _Handover.logo),
    );
    // What does not fly (not captured) just shows.
    Flight.show([
      for (final k in [..._cardKeys, _paperKey, _logoKey])
        if (!flying.contains(k)) k,
    ]);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// All the shared cards, as pictures, from [wallet].
  List<Credential> _cards(List<Credential> wallet) => [
    for (final i in widget.shared) sharedCardFor(i, wallet),
  ];

  /// The turn of the pile's card [i], in radians (see [_pilePlace]).
  double _turnOf(int i) => radians(
    _pilePlace(
      _message != null ? _Paper._seal : _Handover._places,
      i,
      widget.shared.length,
    ).turn,
  );

  static const _paperPadding = EdgeInsets.fromLTRB(44, 26, 44, 34);

  /// When the words come up, in ms: after the cards have flown in; on a
  /// signed message, just before the signature is drawn.
  static const _wordsAt = 380;
  static const _wordsAfterSigning = 750;

  /// When the cards start going to the logo: once the last of [count] has
  /// flown in from the share screen ([DoneFlight.land]: 560 ms each, the
  /// first after 60 ms, 70 ms apart) and has lain there a moment; else a
  /// moment after the screen is there.
  Duration _handOverAt(int count) => _arriving && count > 0
      ? DoneFlight.landedAfter(count) + const Duration(milliseconds: 250)
      : const Duration(milliseconds: 400);

  @override
  Widget build(BuildContext context) {
    final shared = widget.shared;
    final cards = _cards(ref.watch(walletCardsProvider));
    final requestor = widget.requestor.name;
    final sign = widget.isSignatureSession;
    final next = widget.next;
    final onOtherDevice = next is OtherDevice;

    final title = shared.isEmpty && !sign
        ? context.tr("share.done.title_none")
        : context.tr(sign ? "share.done.title_signature" : "share.done.title", {
            "requestor": requestor,
          });
    final what = shared.length == 1
        ? shared.single.name
        : context.tr("share.done.cards", {"count": "${shared.length}"});
    final more = widget.onContinue != null;
    final text = [
      if (shared.isEmpty && !sign)
        context.tr("share.done.text_none", {"requestor": requestor})
      else if (widget.received.isNotEmpty && !sign) ...[
        context.tr("share.receive.done_text", {
          "name": widget.received.first.name,
        }),
        if (onOtherDevice && !more) context.tr("share.done.other_device"),
      ] else ...[
        sign
            ? context.tr("share.done.signed_text")
            : shared.length == 1
            ? context.tr("share.done.shared_one", {"name": what})
            : context.tr("share.done.shared_many", {
                "count": "${shared.length}",
              }),
        if (onOtherDevice && !more) context.tr("share.done.other_device"),
        context.tr("share.done.in_activity"),
      ],
      if (more) context.tr("share.done.more", {"requestor": requestor}),
    ].join(" ");
    final goBackYourself = next is GoBackYourself;
    final nextBox = goBackYourself && !more
        ? _NextBox(
            head: context.tr("share.done.next.back_head"),
            text: context.tr("share.done.next.back_text"),
          )
        : null;
    final (label, done) = switch (next) {
      ReturnTo(:final host) => (
        context.tr("share.done.next.return_head", {"host": host}),
        widget.onNext,
      ),
      BackToWebsite() => (context.tr("share.done.back_website"), widget.onNext),
      _ => (context.tr("share.done.button"), widget.onDismiss),
    };
    // On iOS on the same phone there is nothing to do but go back with ◀
    // (or close): no button.
    final button = more
        ? PrimaryPillButton(
            key: const Key("share_done_continue"),
            label: context.tr("share.done.continue"),
            onPressed: widget.onContinue,
          )
        : goBackYourself
        ? null
        : PrimaryPillButton(
            key: const Key("ok_button"),
            label: label,
            onPressed: () => done?.call(),
          );

    final hero = _message != null
        ? _Paper(
            message: _message!,
            paperKey: _paperKey,
            cards: cards,
            cardKeys: _cardKeys,
            padding: _paperPadding,
            arriving: _arriving,
            onReadAll: () => showSignedMessageSheet(
              context: context,
              message: _message!,
              lead: context.tr("share.message_sheet.lead_done", {
                "requestor": requestor,
              }),
              from: _paperKey,
            ),
          )
        : _Handover(
            requestor: widget.requestor,
            cards: cards,
            cardKeys: _cardKeys,
            logoKey: _logoKey,
            start: _handOverAt(cards.length),
          );

    // Held sideways, and on a tablet: the pile (or the paper) at the left
    // with the button under it; the words at the right, scrolling.
    return SessionResult(
      onClose: widget.onDismiss,
      hero: hero,
      heroGap: _message != null ? 12 : 28,
      title: title,
      titleKey: const Key("share_done_title"),
      text: text,
      textKey: const Key("share_done_text"),
      below: nextBox,
      action: button,
      // The words come up once the cards have flown in.
      words: (words) => _FadeUp(
        on: _arriving,
        // A signed message: once the signature is drawn.
        at: _message != null
            ? _Paper.signAt(true) + _wordsAfterSigning
            : _wordsAt,
        child: words,
      ),
    );
  }

  @override
  Future<void> didChangeAppLifecycleState(AppLifecycleState state) async {
    // If the app is resumed remove the route with this screen from the stack.
    if (state == AppLifecycleState.resumed) {
      widget.onDismiss();
    }
  }
}

/// The words of the done screen coming up after the cards have flown in:
/// from 8 lower, fading in, [_length] ms from [at].
class _FadeUp extends StatelessWidget {
  final bool on;
  final Widget child;

  /// When the words start to come up, in ms.
  final int at;

  const _FadeUp({required this.on, required this.child, required this.at});

  /// How long the words take to come up, in ms.
  static const _length = 320;

  @override
  Widget build(BuildContext context) {
    if (!on || MediaQuery.disableAnimationsOf(context)) return child;
    final total = at + _length;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      child: child,
      builder: (context, t, child) {
        final local = Curves.easeOut.transform(
          ((t * total - at) / _length).clamp(0.0, 1.0),
        );
        return Opacity(
          opacity: local,
          // There for a screen reader from the start: it lands on this
          // screen before the words have come up.
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - local)),
            child: child,
          ),
        );
      },
    );
  }
}

/// The green check popping on: from nothing past its size and back,
/// [_Handover._check] ms from [at] (after the cards have landed).
class _CheckPop extends StatelessWidget {
  final bool on;
  final Widget child;

  /// When the check pops on, in ms.
  final int at;

  const _CheckPop({required this.on, required this.child, required this.at});

  @override
  Widget build(BuildContext context) {
    if (!on || MediaQuery.disableAnimationsOf(context)) return child;
    final total = at + _Handover._check;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      child: child,
      builder: (context, t, child) {
        final local = ((t * total - at) / _Handover._check).clamp(0.0, 1.0);
        final eased = Curves.easeOut.transform(local);
        final scale = eased < 0.7
            ? 1.12 * eased / 0.7
            : 1.12 - 0.12 * (eased - 0.7) / 0.3;
        return Transform.scale(scale: scale, child: child);
      },
    );
  }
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
  if (count <= 3) {
    final (dx, dy, turn) = three[i];
    return (dx: dx, dy: dy, turn: turn);
  }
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
  if (count <= 3) {
    final (dx, dy, turn) = three[i];
    return (dx: dx, dy: dy, turn: turn);
  }
  if (i == 0) {
    final (dx, dy, turn) = three[0];
    return (dx: dx, dy: dy, turn: turn);
  }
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

/// A signed message as a sheet of paper, turned −2°, the green check on its
/// top right corner and the cards it was signed with as a small fanned stack
/// on its bottom left corner, like a seal.
class _Paper extends StatelessWidget {
  final String message;
  final GlobalKey paperKey;
  final List<Credential> cards;
  final List<GlobalKey> cardKeys;
  final EdgeInsets padding;
  final bool arriving;
  final VoidCallback onReadAll;

  const _Paper({
    required this.message,
    required this.paperKey,
    required this.cards,
    required this.cardKeys,
    required this.padding,
    required this.arriving,
    required this.onReadAll,
  });

  /// When the signature starts to draw, in ms: after the cards are down.
  static int signAt(bool arriving) => arriving ? _signArriving : _signHere;
  static const _signArriving = 1850;
  static const _signHere = 300;

  static const _seal = [
    (0.0, 0.0, -5.0),
    (14.0, -7.0, 2.0),
    (26.0, -13.0, 8.0),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 44),
      child: SizedBox(
        key: const Key("share_done_paper"),
        width: 310,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 30),
              child: FlightSpot(
                flightKey: paperKey,
                child: Transform.rotate(
                  angle: radians(-2),
                  // The whole sheet however short the message, and the
                  // signature on it, turned with it.
                  child: Stack(
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 310,
                          minHeight: 132,
                        ),
                        child: SignedMessage(
                          message: message,
                          clamp: SignedMessage.paperClamp,
                          padding: padding,
                          onReadAll: onReadAll,
                          shadow: const [
                            BoxShadow(
                              color: _paperShadow,
                              blurRadius: 22,
                              offset: Offset(0, 8),
                            ),
                          ],
                        ),
                      ),
                      // The signature, drawn once the cards are down (2.7).
                      Positioned(
                        right: 58,
                        bottom: 6,
                        child: SignatureStroke(
                          delay: Duration(
                            milliseconds: _Paper.signAt(arriving),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: -12,
              top: -16,
              child: _CheckPop(
                // Once the signature is drawn.
                at:
                    _Paper.signAt(arriving) +
                    SignatureStroke.draw.inMilliseconds +
                    50,
                on: arriving,
                child: const ReceivedCheck(key: Key("share_done_check")),
              ),
            ),
            Positioned(
              left: -10,
              bottom: 0,
              width: 120,
              height: 76,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final i in [
                    for (var i = cards.length - 1; i >= 0; i--) i,
                  ])
                    Positioned(
                      left: _pilePlace(_seal, i, cards.length).dx,
                      bottom: -_pilePlace(_seal, i, cards.length).dy,
                      width: 96,
                      height: 61,
                      child: FlightSpot(
                        flightKey: cardKeys[i],
                        child: Transform.rotate(
                          angle: radians(
                            _pilePlace(_seal, i, cards.length).turn,
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(_miniRadius),
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x2E000000),
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(5),
                              child: CredentialCardArt(
                                credential: cards[i],
                                width: 92,
                                tall: TallCard.top,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What to do now on the done screen, on iOS without a link back: a small
/// status bar with ◀ lit, where they tap to go back, a head and a line. The bar shows no app name: they may have come from a browser,
/// mail or another app.
class _NextBox extends StatelessWidget {
  final String head;
  final String text;

  const _NextBox({required this.head, required this.text});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Container(
      key: const Key("share_done_next"),
      padding: const EdgeInsets.all(YiviSpace.x16),
      decoration: ShapeDecoration(
        color: palette.infoSurface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: YiviSpace.x4,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: YiviSpace.x12),
            child: ExcludeSemantics(
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(
                      YiviSpace.x8,
                      3,
                      YiviSpace.x8,
                      3,
                    ),
                    decoration: ShapeDecoration(
                      shape: RoundedRectangleBorder(
                        borderRadius: const BorderRadius.all(
                          Radius.circular(7),
                        ),
                        side: BorderSide(color: palette.primary, width: 2),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 5,
                      children: [
                        Text(
                          "\u25C0",
                          style: palette
                              .body(12, weight: FontWeight.w700)
                              .copyWith(color: palette.link),
                        ),
                        Container(
                          width: 46,
                          height: 9,
                          decoration: ShapeDecoration(
                            color: palette.link.withValues(alpha: 0.35),
                            shape: const StadiumBorder(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    "9:41",
                    style: palette
                        .body(12, weight: FontWeight.w600)
                        .copyWith(color: palette.secondaryText),
                  ),
                ],
              ),
            ),
          ),
          Text(head, style: palette.titleSmall.copyWith(color: palette.text)),
          Text(
            text,
            style: palette.paragraphSnug.copyWith(color: palette.heading),
          ),
        ],
      ),
    );
  }
}

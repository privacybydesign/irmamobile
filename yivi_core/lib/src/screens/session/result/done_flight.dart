import "package:material_ui/material_ui.dart";

import "../../../util/laid_out_box.dart";
import "../../../widgets/flight/flight.dart";

/// The flight from the share screen into the done screen: when the user
/// shares, [capture] notes where each card's picture, the message and the
/// requestor's logo are; on its first frame the done screen [land]s them:
/// each picture flies to its place in the pile (or the stack on a signed
/// message), the bottom card first, the message to the paper, and the logo
/// to the done screen's.
class DoneFlight {
  DoneFlight._();

  /// One card's flight (and the message's, and the logo's).
  static const duration = Flight.carryShort;

  /// Before the first card leaves, and after each card the next.
  static const _wait = Duration(milliseconds: 60);
  static const _stagger = Duration(milliseconds: 70);

  /// The logo's flight to the PIN on the way: quicker than the cards', as it
  /// has less far to go and the PIN is waiting for it.
  static const logoToPin = Duration(milliseconds: 480);

  /// When the last of [n] cards has landed, from [land].
  static Duration landedAfter(int n) => _wait + _stagger * (n - 1) + duration;

  static _Captured? _captured;

  /// Notes where [cards] (a picture's key and its card's hash), the message
  /// at [messageKey] and the logo at [logoKey] are, in the overlay's
  /// coordinates. A card scrolled out of view starts just past that edge of
  /// the screen.
  static void capture(
    BuildContext context, {
    GlobalKey? messageKey,
    GlobalKey? logoKey,
    List<(GlobalKey, String)> cards = const [],
  }) {
    final overlay =
        Overlay.of(context, rootOverlay: true).context.findRenderObject()
            as RenderBox?;
    if (overlay == null || !overlay.hasSize) return;
    final height = overlay.size.height;
    Rect clamp(Rect r) => r.top < -r.height
        ? r.shift(Offset(0, -r.height - r.top))
        : r.top > height
        ? r.shift(Offset(0, height - r.top))
        : r;
    _captured = _Captured(
      cards: [
        // Unturned around its middle, with its turn: a card in the share
        // screen's fanned pile starts as it lies.
        for (final (key, hash) in cards)
          if (key.currentContext.placeIn(overlay) case final p?)
            (hash, clamp(p.rect), p.turn),
      ],
      message: messageKey?.currentContext.rectIn(overlay),
      logo: logoKey?.currentContext.rectIn(overlay),
    );
  }

  /// Flies what was captured into the done screen: [cards] are the pile's
  /// pictures (the key of their unturned box, the card's hash, how high they
  /// lie in the pile: the bottom one flies first, and their turn), [paper]
  /// the message, [logo] the requestor's logo ([logoCopy], drawn at any
  /// size). 560 ms each, 70 ms apart. Returns the places that fly (they show
  /// as they land); the others are up to the caller.
  static Set<GlobalKey> land(
    BuildContext context, {
    required List<
      ({GlobalKey key, String hash, int z, double turn, Widget picture})
    >
    cards,
    GlobalKey? paper,
    Widget? paperCopy,
    GlobalKey? logo,
    Widget? logoCopy,
  }) {
    final captured = _captured;
    _captured = null;
    final flying = <GlobalKey>{};
    if (captured == null) return flying;
    final used = <int>{};
    final pairs =
        <
          (
            (Rect, double),
            ({GlobalKey key, String hash, int z, double turn, Widget picture}),
          )
        >[];
    for (final c in cards) {
      final i = captured.cards.indexed
          .where((e) => !used.contains(e.$1) && e.$2.$1 == c.hash)
          .map((e) => e.$1)
          .firstOrNull;
      if (i == null) continue;
      used.add(i);
      final (_, rect, turn) = captured.cards[i];
      pairs.add(((rect, turn), c));
    }
    // The bottom card first: each lands on top of the one before.
    pairs.sort((a, b) => a.$2.z.compareTo(b.$2.z));
    for (final (n, ((from, fromTurn), c)) in pairs.indexed) {
      flying.add(c.key);
      Flight.start(
        context,
        fromRect: from,
        to: Flight.boxOf(c.key),
        // From the turn it had to the place's own; the key is on its
        // unturned box.
        keys: [
          FlightKey(0, FlightKey.start, turn: fromTurn),
          FlightKey(1, FlightKey.end, turn: c.turn),
        ],
        duration: duration,
        delay: _wait + _stagger * n,
        hide: [c.key],
        z: 8 + c.z,
        copy: (context, frame) => SizedBox.fromSize(
          size: frame.size,
          child: FittedBox(fit: BoxFit.fill, child: c.picture),
        ),
      );
    }
    final message = captured.message;
    if (message != null && paper != null && paperCopy != null) {
      flying.add(paper);
      Flight.start(
        context,
        card: false,
        fromRect: message,
        to: Flight.boxOf(paper),
        keys: const [
          FlightKey(0, FlightKey.start),
          FlightKey(1, FlightKey.end),
        ],
        duration: duration,
        hide: [paper],
        // On a transparent material: the copy's text has the app's
        // style, not the bare one (yellow underlines) outside a page.
        copy: (context, frame) => Material(
          type: MaterialType.transparency,
          child: SizedBox.fromSize(
            size: frame.size,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topLeft,
                maxHeight: double.infinity,
                child: SizedBox(width: frame.size.width, child: paperCopy),
              ),
            ),
          ),
        ),
      );
    }
    final from = captured.logo;
    if (from != null && logo != null && logoCopy != null) {
      flying.add(logo);
      Flight.start(
        context,
        card: false,
        fromRect: from,
        to: Flight.boxOf(logo),
        keys: const [
          FlightKey(0, FlightKey.start),
          FlightKey(1, FlightKey.end),
        ],
        duration: duration,
        hide: [logo],
        z: 20,
        copyKey: const Key("done_logo_flight"),
        copy: (context, frame) => SizedBox.fromSize(
          size: frame.size,
          child: FittedBox(fit: BoxFit.fill, child: logoCopy),
        ),
      );
    }
    return flying;
  }

  /// Flies the captured logo to [logo], a page on the way to the done
  /// screen (the PIN that confirms the share), drawn as [copy]. The done
  /// screen's logo then comes from there once [moveLogo] notes it again.
  /// False when there is no logo to fly.
  static bool flyLogo(
    BuildContext context, {
    required GlobalKey logo,
    required Widget copy,
  }) {
    final captured = _captured;
    final from = captured?.logo;
    if (captured == null || from == null) return false;
    _captured = captured.withLogo(null);
    return Flight.start(
      context,
      card: false,
      fromRect: from,
      to: Flight.boxOf(logo),
      keys: const [FlightKey(0, FlightKey.start), FlightKey(1, FlightKey.end)],
      duration: logoToPin,
      hide: [logo],
      z: 20,
      copyKey: const Key("pin_logo_flight"),
      copy: (context, frame) => SizedBox.fromSize(
        size: frame.size,
        child: FittedBox(fit: BoxFit.fill, child: copy),
      ),
    );
  }

  /// Notes the logo at [logoKey] as where the done screen's logo flies
  /// from: the PIN's, after the share screen's flew there.
  static void moveLogo(BuildContext context, GlobalKey logoKey) {
    final captured = _captured;
    if (captured == null) return;
    final overlay =
        Overlay.of(context, rootOverlay: true).context.findRenderObject()
            as RenderBox?;
    if (overlay == null || !overlay.hasSize) return;
    _captured = captured.withLogo(logoKey.currentContext.rectIn(overlay));
  }

  /// Whether something was captured to land.
  static bool get pending => _captured != null;

  /// Forgets a capture, e.g. between tests.
  static void reset() => _captured = null;
}

class _Captured {
  /// Per card: its hash, its box unturned and its turn.
  final List<(String, Rect, double)> cards;
  final Rect? message;
  final Rect? logo;

  const _Captured({
    required this.cards,
    required this.message,
    required this.logo,
  });

  _Captured withLogo(Rect? logo) =>
      _Captured(cards: cards, message: message, logo: logo);
}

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

part "done_handover.dart";
part "done_paper.dart";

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
          Text(head, style: palette.titleSmall),
          Text(text, style: palette.paragraphSnug),
        ],
      ),
    );
  }
}

part of "disclosure_feedback_screen.dart";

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

part of "add_first_page.dart";

/// The cards of [row] to draw in its picture: its one card, or up to three
/// of the cards it offers, the first in front.
List<CredentialDescriptor> _picturedCards(AddStepRow row) => [
  for (final w in row.ways.take(3)) ?addableFor(w.todo.first),
];

/// The one card to add, drawn in a white block: the card drawn empty (its
/// name, its labels and a dashed slot where each value will come), or with
/// a choice up to three of them fanned, the first upright in front; a plus
/// on the front card's corner; under it the card names and one line (the
/// issuer, or "Kies er één om toe te voegen."). The whole block is one
/// button, named by the card names, and does what the row did. An added
/// card lands on the front card ([landingKey]).
class _AddPicture extends StatelessWidget {
  final List<CredentialDescriptor> cards;
  final _Words words;
  final GlobalKey landingKey;
  final VoidCallback onTap;

  const _AddPicture({
    super.key,
    required this.cards,
    required this.words,
    required this.landingKey,
    required this.onTap,
  });

  /// Where each card of the fan lies in its 256 by 160 box, and its turn
  /// (degrees): the first in front, the second at the left, the third at
  /// the right.
  static const _fan = [
    (Offset(52, 22), 0.0),
    (Offset(4, 40), -12.0),
    (Offset(100, 40), 12.0),
  ];

  /// The width of the one card, and of each card of a fan.
  static const _single = 190.0, _fanned = CardFan.cardWidth;

  @override
  Widget build(BuildContext context) {
    final fanned = cards.length > 1;
    final width = fanned ? _fanned : _single;
    Widget card(CredentialDescriptor d, {required bool front}) => DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: CredentialCardArt.radiusFor(width),
        boxShadow: [
          front
              ? const BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                )
              : const BoxShadow(
                  color: Color(0x29000000),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
        ],
      ),
      child: CredentialTypeCard(descriptor: d, width: width),
    );
    final front = FlightSpot(
      flightKey: landingKey,
      child: card(cards.first, front: true),
    );
    const plus = AddPlusBadge();
    final Widget picture;
    if (!fanned) {
      picture = _SingleCardPicture(card: front, badge: plus);
    } else {
      final shown = cards.take(3).toList();
      picture = SizedBox(
        width: 256,
        height: 160,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = shown.length - 1; i > 0; i--)
              Positioned(
                left: _fan[i].$1.dx,
                top: _fan[i].$1.dy,
                child: Transform.rotate(
                  angle: radians(_fan[i].$2),
                  child: card(shown[i], front: false),
                ),
              ),
            Positioned(left: _fan[0].$1.dx, top: _fan[0].$1.dy, child: front),
            const Positioned(left: 190, top: 104, child: plus),
          ],
        ),
      );
    }

    final sub = words.sub;
    return Semantics(
      button: true,
      label: words.title,
      excludeSemantics: true,
      container: true,
      onTap: onTap,
      // Pressed, the card turns grey as a row does; it does not move.
      child: SurfaceCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(
          YiviSpace.x16,
          26,
          YiviSpace.x16,
          22,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: KeyedSubtree(
                key: DisclosureKeys.addPicture,
                child: picture,
              ),
            ),
            SizedBox(height: fanned ? 26 : 14),
            _Caption(words.title),
            if (sub != null && sub.isNotEmpty) _PictureSub(sub, words.tone),
            for (final a in words.asked) Center(child: _AskedTagChip(text: a)),
          ],
        ),
      ),
    );
  }
}

/// A required card that Yivi cannot add or renew, alone: drawn empty and
/// greyed with a "not possible" badge, its name and issuer under it, then
/// a hairline and why, with what to do ([reason]). Cannot be tapped.
class _BlockedPicture extends StatelessWidget {
  final CredentialDescriptor card;
  final String name;
  final String reason;

  const _BlockedPicture({
    super.key,
    required this.card,
    required this.name,
    required this.reason,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final issuer = card.issuer.name;
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(YiviSpace.x16, 26, YiviSpace.x16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: _SingleCardPicture(
              key: DisclosureKeys.addPicture,
              card: _Greyed(
                child: CredentialTypeCard(
                  descriptor: card,
                  width: _AddPicture._single,
                ),
              ),
              badge: const _BlockedBadge(size: 36),
            ),
          ),
          const SizedBox(height: 14),
          _Caption(name),
          if (issuer.isNotEmpty) _PictureSub(issuer, _Tone.plain),
          Container(
            margin: const EdgeInsets.only(top: YiviSpace.x16),
            padding: const EdgeInsets.fromLTRB(
              YiviSpace.x8,
              14,
              YiviSpace.x8,
              0,
            ),
            decoration: BoxDecoration(border: YiviEdges.topLine(palette)),
            child: BalancedText(reason, style: palette.paragraphSnug),
          ),
        ],
      ),
    );
  }
}

/// One card in a picture ([_AddPicture], [_BlockedPicture]), as wide as
/// [_AddPicture._single], with [badge] on its bottom right corner.
class _SingleCardPicture extends StatelessWidget {
  final Widget card;
  final Widget badge;

  const _SingleCardPicture({
    super.key,
    required this.card,
    required this.badge,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _AddPicture._single,
    height: CredentialCardArt.heightFor(_AddPicture._single),
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        card,
        Positioned(
          right: -AddPlusBadge.overhang,
          bottom: -AddPlusBadge.overhang,
          child: badge,
        ),
      ],
    ),
  );
}

/// The line under a picture's [_Caption]: centred, 13.5/19, in [tone].
class _PictureSub extends StatelessWidget {
  final String text;
  final _Tone tone;

  const _PictureSub(this.text, this.tone);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      YiviSpace.x12,
      YiviSpace.x2,
      YiviSpace.x12,
      0,
    ),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: _subStyle(
        YiviPalette.of(context),
        tone,
        13.5,
      ).copyWith(height: 19 / 13.5),
    ),
  );
}

/// The card names under a picture: centred, 15/20, semibold.
class _Caption extends StatelessWidget {
  final String text;
  const _Caption(this.text);

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x12),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: CardHead.nameStyle(palette),
      ),
    );
  }
}

/// "Not possible": a grey disc with a white ring and a barred circle, on a
/// card that cannot be added.
class _BlockedBadge extends StatelessWidget {
  final double size;
  const _BlockedBadge({required this.size});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.secondaryText,
        shape: BoxShape.circle,
        border: Border.all(color: palette.surface, width: 2),
      ),
      child: Icon(
        Icons.block_rounded,
        size: size * 0.55,
        color: palette.surface,
      ),
    );
  }
}

/// A card that cannot be added: three quarters desaturated, at 70%.
class _Greyed extends StatelessWidget {
  final Widget child;
  const _Greyed({required this.child});

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: 0.7,
    child: ColorFiltered(
      colorFilter: const ColorFilter.matrix(<double>[
        0.40945, 0.5364, 0.05415, 0, 0, //
        0.15945, 0.7864, 0.05415, 0, 0, //
        0.15945, 0.5364, 0.30415, 0, 0, //
        0, 0, 0, 1, 0,
      ]),
      child: child,
    ),
  );
}

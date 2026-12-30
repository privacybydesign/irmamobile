part of "add_first_page.dart";

/// One row of the add step.
class _AddRow extends StatelessWidget {
  final DisclosurePlan plan;
  final AddStepRow row;
  final bool line;
  final GlobalKey landingKey;
  final CardSpots spots;
  final Set<String> drawn;
  final VoidCallback? onTap;

  const _AddRow({
    super.key,
    required this.plan,
    required this.row,
    required this.line,
    required this.landingKey,
    required this.spots,
    required this.drawn,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final choice = plan.choices[row.choice];
    final words = _wordsOf(context, plan, row);

    // The pictures per state.
    final List<Widget> arts;
    switch (row.state) {
      case AddRowState.done:
        final option = choice.options[row.doneOption!];
        arts = [
          for (final s in option.slots)
            if (s.candidates.firstWhereOrNull(usable) case final c?)
              _OwnedArt(
                card: c,
                spot: spots.firstOf(SpotPage.add, c.hash, drawn),
              ),
        ];
      case AddRowState.blocked:
        final slot = row.blockedSlot;
        final d = slot == null ? null : addableFor(slot);
        arts = [
          if (d != null)
            _Greyed(
              child: CredentialTypeThumbnail(
                descriptor: d,
                width: CardTile.miniWidth,
              ),
            ),
        ];
      case AddRowState.oneWay:
        final way = row.ways.single;
        final option = choice.options[way.option];
        arts = [
          for (final s in option.slots)
            if (way.todo.contains(s))
              if (addableFor(s) case final d?)
                CredentialTypeThumbnail(
                  descriptor: d,
                  width: CardTile.miniWidth,
                )
              else
                _blank
            else if (s.candidates.firstWhereOrNull(usable) case final c?)
              _OwnedArt(
                card: c,
                spot: spots.firstOf(SpotPage.add, c.hash, drawn),
              ),
        ];
      case AddRowState.severalCards || AddRowState.severalThings:
        arts = [
          for (final w in row.ways.take(3))
            if (addableFor(w.todo.first) case final d?)
              CredentialTypeThumbnail(descriptor: d, width: CardTile.miniWidth),
        ];
    }

    final sub = words.sub;
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 78),
      child: Container(
        decoration: line
            ? BoxDecoration(border: YiviEdges.topLine(palette))
            : null,
        padding: const EdgeInsets.fromLTRB(
          YiviSpace.x16,
          sessionRowInset,
          14,
          sessionRowInset,
        ),
        child: Row(
          spacing: 14,
          children: [
            _Fan(
              arts: arts,
              landingKey: landingKey,
              badge: row.state == AddRowState.blocked
                  ? _Badge.blocked
                  : row.todo
                  ? _Badge.plus
                  : null,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: YiviSpace.x2,
                children: [
                  Text(words.title, style: CardHead.nameStyle(palette)),
                  if (sub != null && sub.isNotEmpty)
                    Text(
                      sub,
                      style: _subStyle(
                        palette,
                        words.tone,
                        13,
                      ).copyWith(height: 18 / 13),
                    ),
                  for (final a in words.asked) _AskedTagChip(text: a),
                ],
              ),
            ),
            if (row.state == AddRowState.done)
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: palette.successInk,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: palette.surface,
                ),
              )
            else if (row.todo)
              Icon(Icons.chevron_right_rounded, size: 22, color: palette.faint),
          ],
        ),
      ),
    );
    if (onTap == null) return content;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: content,
      ),
    );
  }
}

/// A card in the app: its picture, solid.
class _OwnedArt extends ConsumerWidget {
  final SelectableCredentialInstance card;
  final GlobalKey? spot;
  const _OwnedArt({required this.card, required this.spot});

  @override
  Widget build(BuildContext context, WidgetRef ref) => FlightSpot.maybe(
    spot,
    CredentialCardArt(
      credential: sharedCardFor(card, ref.watch(walletCardsProvider)),
      width: CardTile.miniWidth,
    ),
  );
}

/// The room of a card's picture with nothing drawn in it.
const _blank = SizedBox(width: CardTile.miniWidth, height: 37);

/// The badge on a row's pictures: a plus (to add), or "not possible".
enum _Badge { plus, blocked }

/// Up to three pictures, fanned, with a [badge] on the corner. The first
/// is the place an added card lands ([landingKey]): the card itself, at its
/// own size, not the fan's box around it.
class _Fan extends StatelessWidget {
  final List<Widget> arts;
  final GlobalKey landingKey;
  final _Badge? badge;
  const _Fan({
    required this.arts,
    required this.landingKey,
    required this.badge,
  });

  static const _turns = [
    [0.0],
    [-7.0, 7.0],
    [-7.0, 0.0, 7.0],
  ];

  @override
  Widget build(BuildContext context) {
    final shown = arts.take(3).toList();
    final turns = shown.isEmpty ? const <double>[] : _turns[shown.length - 1];
    return SizedBox(
      width: 66,
      height: 46,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (i, art) in shown.indexed)
            Positioned(
              left: i * 4.0,
              top: 4 + i.toDouble(),
              child: Transform.rotate(
                angle: radians(turns[i]),
                child: i == 0
                    ? FlightSpot(flightKey: landingKey, child: art)
                    : art,
              ),
            ),
          // Nothing to draw yet: the place is the fan's first card's.
          if (shown.isEmpty)
            Positioned(
              left: 0,
              top: 4,
              child: FlightSpot(flightKey: landingKey, child: _blank),
            ),
          if (badge == _Badge.plus)
            Positioned(right: -2, bottom: -2, child: AddPlusBadge.small())
          else if (badge == _Badge.blocked)
            const Positioned(
              right: -2,
              bottom: -2,
              child: _BlockedBadge(size: 22),
            ),
        ],
      ),
    );
  }
}

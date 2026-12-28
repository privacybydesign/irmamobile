part of "data_tab.dart";

/// The cards overlap, each showing a strip of [_stripHeight]; the last one is
/// shown in full, as tall as its template ([TallCard.whole]). The ones behind
/// it have the shape of a bank card. Hold a card to drag it to another place.
class _StackView extends ConsumerWidget {
  static const double _stripHeight = 64;

  /// Between the card in the hand and the card below it.
  static const double _landingGap = 8;

  /// How far the card open in the detail pane slides out of the stack.
  static const double nudge = 16;

  /// How far it tilts to the right (clockwise), in radians: about 2°.
  static const double tilt = 0.035;

  final List<Credential> cards;
  final Map<String, String> hintTexts;
  final double width;
  final bool arrangeable;

  /// The card open in the detail pane, if there is one.
  final String? openHash;

  const _StackView({
    required this.cards,
    required this.hintTexts,
    required this.width,
    required this.arrangeable,
    this.openHash,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cardHeight = CredentialCardArt.heightFor(width);
    // The card in front is as tall as its template.
    final last = cards.length - 1;
    final frontHeight = cards.isEmpty
        ? cardHeight
        : CredentialCardArt.heightOf(
            context,
            cards.last,
            width,
            tall: TallCard.whole,
          );
    final onMove = _reorder(ref);
    final flight = IssuanceFlight.state.value;
    return DragToArrange(
      keys: [for (final c in cards) c.hash],
      size: Size(width, last * _stripHeight + frontHeight),
      slotWidth: width,
      slot: (i) => Offset(0, i * _stripHeight),
      indexAt: (at) => (at.dy / _stripHeight).round(),
      // The cards below the one in the hand clear all of it (lifted), and a
      // little more, so it lands without dropping through them.
      room: Offset(
        0,
        cardHeight * DragToArrange.lift - _stripHeight + _landingGap,
      ),
      enabled: arrangeable,
      // A received card lands as a card let go does: the others make room
      // for all of it, and close up over it once it is down.
      incoming: flight != null && flight.inserted ? flight.hash : null,
      // The cards slide down when a received card joins the top.
      slide: _slideForFlight(),
      curve: IssuanceFlight.curve,
      onMove: onMove,
      builder: (context, i) {
        final c = cards[i];
        // Measured here, outside the card's press (it gives way under the
        // finger): the card's place at rest, for the card transition.
        return CardSlot(
          hash: c.hash,
          view: CardSlotView.stack,
          index: i,
          // Under the next card only its strip shows.
          revealHeight: i == last ? null : _stripHeight,
          flightTarget: i == 0,
          child: IssuanceFlightHidden(
            hash: c.hash,
            child: _Nudge(
              key: Key("stack_nudge_${c.hash}"),
              open: c.hash == openHash,
              width: width,
              child: _CardButton(
                credential: c,
                origin: CardOrigin.stack,
                selected: c.hash == openHash,
                hintText: hintTexts[c.hash],
                pressDepth: 6,
                moves: arrangeable
                    ? moveActions(
                        context,
                        index: i,
                        count: cards.length,
                        onMove: onMove,
                      )
                    : null,
                // Sinks or falls while a card opens; the open card
                // itself is drawn by its details.
                child: StackCardFollow(
                  index: i,
                  width: width,
                  child: _BehindFront(
                    // A front card less tall than a bank card: the ones
                    // behind it end above its bottom corners, so none shows
                    // under it.
                    height: i < last && frontHeight < cardHeight
                        ? (last - i) * _stripHeight +
                              frontHeight -
                              CredentialCardArt.radiusFor(width).topLeft.y
                        : null,
                    child: CredentialCardArt(
                      credential: c,
                      width: width,
                      hintText: hintTexts[c.hash],
                      problem: cardProblemOf(context, c),
                      tall: i == last ? TallCard.whole : TallCard.top,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A card of the stack behind a front card that is less tall than it: shown
/// down to [height] only, but whole in the hand. Null: all of it.
class _BehindFront extends StatelessWidget {
  final double? height;
  final Widget child;

  const _BehindFront({required this.height, required this.child});

  @override
  Widget build(BuildContext context) {
    final height = this.height;
    if (height == null || DragToArrange.isLifted(context)) return child;
    return ClipRect(clipper: _TopClipper(height), child: child);
  }
}

class _TopClipper extends CustomClipper<Rect> {
  final double height;

  const _TopClipper(this.height);

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width, min(size.height, height));

  @override
  bool shouldReclip(_TopClipper old) => old.height != height;
}

/// How fast cards slide to their places by themselves: when a flight
/// starts the cards close the gap at once, under the curtain; they slide
/// only to make room for the new card.
Duration _slideForFlight() {
  final flight = IssuanceFlight.state.value;
  return flight != null && !flight.inserted ? Duration.zero : _slideDuration;
}

const _slideDuration = Duration(milliseconds: 400);

/// The card open in the detail pane slides [_StackView.nudge] to the right,
/// out of the stack toward its details, and tilts a little to the right
/// ([_StackView.tilt]), on a deeper shadow; it slides back when another
/// card opens.
class _Nudge extends StatelessWidget {
  final bool open;
  final double width;
  final Widget child;

  const _Nudge({
    super.key,
    required this.open,
    required this.width,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: open ? 1 : 0),
      duration: YiviMotion.duration(context, YiviMotion.standard),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, t, child) => Transform.translate(
        offset: Offset(t * _StackView.nudge, 0),
        child: Transform.rotate(
          angle: t * _StackView.tilt,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: CredentialCardArt.radiusFor(width),
              boxShadow: [
                if (t > 0)
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.26 * t),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// The card the list marks as open in the detail pane: the [selected] one
/// while it is among the list's [cards] (the results, while searching),
/// otherwise the first. The pane itself follows dataPaneCardProvider.
String? _paneCardHash(String? selected, List<Credential> cards) =>
    cards.any((c) => c.hash == selected) ? selected : cards.firstOrNull?.hash;

/// The cards as rows of one band from edge to edge, as the Add data sheet's
/// list: a row a card, its picture, name and hint, with a line between the
/// rows. Hold a row to drag it to another place.
class _ListView extends ConsumerWidget {
  final List<Credential> cards;
  final Map<String, String> hintTexts;

  /// The band's width: the whole scroll view's.
  final double width;

  /// Where the rows' content starts and ends: the content column's side, so
  /// the text lines up with the search field above it.
  final double inset;
  final bool arrangeable;

  /// While searching: the query, and why each card matched (by hash).
  final String query;
  final Map<String, CardSearchResult> results;

  /// The card open in the detail pane, if there is one.
  final String? openHash;

  const _ListView({
    required this.cards,
    required this.hintTexts,
    required this.width,
    required this.inset,
    required this.arrangeable,
    this.query = "",
    this.results = const {},
    this.openHash,
  });

  /// The height of every row: its picture, or its lines of text when they
  /// are taller (large text), and its padding. One height for all, so the
  /// rows have fixed places to be dragged between. With [matchLine] there
  /// is room for the line that says why a search found the card.
  static double rowHeight(BuildContext context, {bool matchLine = false}) {
    final scaler = MediaQuery.textScalerOf(context);
    double line(TextStyle style) => (TextPainter(
      text: TextSpan(text: "Ag", style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout()).height;
    final text =
        line(_ListRow.nameStyle(context)) +
        line(_ListRow.secondStyle(context)) +
        (matchLine ? line(_MatchLine.style(context)) : 0);
    return 2 * _ListRow.padding +
        max(CredentialCardArt.heightFor(_ListRow.picture), text).ceilToDouble();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = YiviPalette.of(context);
    final onMove = _reorder(ref);
    final row = rowHeight(
      context,
      matchLine: results.values.any(_ListRow.hasMatchLine),
    );
    // A hairline above and below the band in light mode, as the Add data
    // sheet's (SliverInsetGroup.fullWidth); the rows paint inside them.
    final edge = palette.isDark ? 0.0 : 1.0;
    return RowHighlightGroup(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          border: palette.isDark
              ? null
              : Border.symmetric(
                  horizontal: BorderSide(color: palette.divider),
                ),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: edge),
          child: DragToArrange(
            keys: [for (final c in cards) c.hash],
            size: Size(width, cards.length * row),
            slotWidth: width,
            slotHeight: row,
            slot: (i) => Offset(0, i * row),
            indexAt: (at) => (at.dy / row).round(),
            enabled: arrangeable,
            slide: _slideForFlight(),
            curve: IssuanceFlight.curve,
            onMove: onMove,
            // A row lifts square, as wide as the band.
            liftRadius: BorderRadius.zero,
            builder: (context, i) {
              final c = cards[i];
              return CardSlot(
                hash: c.hash,
                view: CardSlotView.list,
                // Nothing lands in a search result.
                flightTarget: i == 0 && results.isEmpty,
                child: IssuanceFlightHidden(
                  hash: c.hash,
                  child: RowHighlightSlot(
                    index: i,
                    child: _ListRow(
                      credential: c,
                      hintText: hintTexts[c.hash],
                      inset: inset,
                      last: i == cards.length - 1,
                      selected: c.hash == openHash,
                      query: query,
                      result: results[c.hash],
                      moves: arrangeable
                          ? moveActions(
                              context,
                              index: i,
                              count: cards.length,
                              onMove: onMove,
                            )
                          : null,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A row of the [_ListView]: the card's picture, its name, and under it its
/// hint (the issuer for a card without one), with a chevron at the end and
/// a line under it that starts past the picture. It lights up grey under
/// the finger, as every list row.
class _ListRow extends StatelessWidget {
  /// The width of its card picture, the room above and below it, and the
  /// gap between its parts.
  static const double picture = 88;
  static const double padding = YiviSpace.x12;
  static const double gap = YiviSpace.x16;

  final Credential credential;
  final String? hintText;

  /// Where its content starts and ends ([_ListView.inset]).
  final double inset;

  /// The last row has no line under it.
  final bool last;

  /// Whether the detail pane shows this card.
  final bool selected;

  /// The screen reader's ways to move it ([moveActions]).
  final Map<CustomSemanticsAction, VoidCallback>? moves;

  /// While searching: the query, and why the card matched.
  final String query;
  final CardSearchResult? result;

  const _ListRow({
    required this.credential,
    required this.inset,
    required this.last,
    this.hintText,
    this.selected = false,
    this.moves,
    this.query = "",
    this.result,
  });

  /// The name, as the Add data sheet's rows have it.
  static TextStyle nameStyle(BuildContext context) {
    final palette = YiviPalette.of(context);
    return palette
        .body(16, weight: FontWeight.w600)
        .copyWith(color: palette.text);
  }

  /// The hint, or the issuer.
  static TextStyle secondStyle(BuildContext context) {
    final palette = YiviPalette.of(context);
    return palette.paragraphSmall.copyWith(
      height: 20 / 14,
      color: palette.secondaryText,
    );
  }

  /// Whether the row says why the search found it: only when its name and
  /// hint (or issuer) don't already show it.
  static bool hasMatchLine(CardSearchResult r) =>
      !r.byName && r.hits.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final result = this.result;
    final folded = foldQuery(query);
    // Name, hint and issuer are marked where the name search found them
    // (not for a near miss: nothing there to mark).
    SearchMatch? mark(String text) =>
        result != null && result.byName ? findAnywhere(text, folded) : null;
    // Plain text unless something in it is marked.
    Widget line(String text, TextStyle style) {
      final m = mark(text);
      return m == null
          ? Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            )
          : Text.rich(
              searchMarkSpan(text, m, palette),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            );
    }

    final hint = hintText ?? "";
    final issuer = credential.issuer.name;
    // The second line is the hint; the issuer when there is no hint, or
    // when the search found the card by its issuer alone (the row would
    // not show why otherwise).
    final byIssuerOnly =
        mark(credential.name) == null &&
        (hint.isEmpty || mark(hint) == null) &&
        mark(issuer) != null;
    final second = hint.isEmpty || byIssuerOnly ? issuer : hint;

    final match = result != null && hasMatchLine(result)
        ? _MatchLine(result: result)
        : null;
    // In the hand, the row floats over the others without its line.
    final lifted = DragToArrange.isLifted(context);
    return _CardButton(
      credential: credential,
      // Results are list rows; they open on the field found.
      origin: query.trim().isEmpty
          ? CardOrigin.listRow
          : CardOrigin.searchResult,
      hintText: hintText,
      matchText: match?.plainText(context),
      found: result?.hits.firstOrNull?.field.claimKey,
      pressDepth: 0,
      rowFill: selected ? pickedRowFill(context) : palette.surface,
      selected: selected,
      moves: moves,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              inset,
              padding,
              YiviSpace.x12,
              padding,
            ),
            child: Row(
              spacing: gap,
              children: [
                CardSlotPicture(
                  child: CredentialCardArt(
                    credential: credential,
                    width: picture,
                    hintText: hintText,
                    tall: TallCard.fade,
                  ),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      line(credential.name, nameStyle(context)),
                      line(second, secondStyle(context)),
                      ?match,
                    ],
                  ),
                ),
                // A card that no longer works says so, as on its card in
                // the stack.
                if (cardProblemOf(context, credential) case final problem?)
                  StatusChip(
                    key: Key("${credential.hash}_problem"),
                    label: problem,
                    tone: YiviTone.danger,
                  ),
                // A tablet's list stays beside the details: the fill says
                // which card is open, no chevron.
                if (!isTabletWindow(context))
                  Icon(
                    Icons.chevron_right,
                    color: selected ? palette.link : palette.faint,
                  ),
              ],
            ),
          ),
          if (!last && !lifted)
            PositionedDirectional(
              start: inset + picture + gap,
              end: 0,
              bottom: 0,
              height: 1,
              child: RowLine.below(child: ColoredBox(color: palette.divider)),
            ),
        ],
      ),
    );
  }
}

/// Two cards a row, each with its name and hint under it. Hold a card to
/// drag it to another place.
class _GridView extends ConsumerWidget {
  static const double gap = YiviSpace.x16;

  final List<Credential> cards;
  final Map<String, String> hintTexts;
  final double width;
  final bool arrangeable;

  /// The card open in the detail pane, if there is one.
  final String? openHash;

  const _GridView({
    required this.cards,
    required this.hintTexts,
    required this.width,
    required this.arrangeable,
    this.openHash,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = YiviPalette.of(context);
    final cardWidth = (width - gap) / 2;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final captionHeight = 8 + 40 * textScale;
    final cellHeight = CredentialCardArt.heightFor(cardWidth) + captionHeight;
    final rows = (cards.length + 1) ~/ 2;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final onMove = _reorder(ref);
    // The column of a place, the first one on the reading side.
    double x(int column) => (rtl ? 1 - column : column) * (cardWidth + gap);
    return DragToArrange(
      keys: [for (final c in cards) c.hash],
      size: Size(width, rows * cellHeight + max(0, rows - 1) * gap),
      slotWidth: cardWidth,
      slotHeight: cellHeight,
      slot: (i) => Offset(x(i % 2), (i ~/ 2) * (cellHeight + gap)),
      indexAt: (at) {
        final row = (at.dy / (cellHeight + gap)).round();
        final column = (at.dx / (cardWidth + gap)).round().clamp(0, 1);
        return row * 2 + (rtl ? 1 - column : column);
      },
      enabled: arrangeable,
      slide: _slideForFlight(),
      curve: IssuanceFlight.curve,
      onMove: onMove,
      builder: (context, i) {
        final c = cards[i];
        return CardSlot(
          hash: c.hash,
          view: CardSlotView.grid,
          flightTarget: i == 0,
          child: IssuanceFlightHidden(
            hash: c.hash,
            child: _CardButton(
              credential: c,
              origin: CardOrigin.gridCell,
              selected: c.hash == openHash,
              hintText: hintTexts[c.hash],
              pressDepth: 4,
              moves: arrangeable
                  ? moveActions(
                      context,
                      index: i,
                      count: cards.length,
                      onMove: onMove,
                    )
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CardSlotPicture(
                    // The card open in the detail pane: a red border
                    // around the card.
                    child: DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: ShapeDecoration(
                        shape: RoundedRectangleBorder(
                          borderRadius: CredentialCardArt.radiusFor(cardWidth),
                          side: BorderSide(
                            width: 2,
                            strokeAlign: BorderSide.strokeAlignOutside,
                            color: c.hash == openHash
                                ? palette.primary
                                : Colors.transparent,
                          ),
                        ),
                      ),
                      child: CredentialCardArt(
                        credential: c,
                        width: cardWidth,
                        hintText: hintTexts[c.hash],
                        problem: cardProblemOf(context, c),
                        tall: TallCard.fade,
                      ),
                    ),
                  ),
                  const SizedBox(height: YiviSpace.x8),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: YiviSpace.x4,
                    ),
                    child: Text(
                      c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: palette.display(14).copyWith(color: palette.text),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: YiviSpace.x4,
                    ),
                    child: Text(
                      hintTexts[c.hash] ?? "",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: palette.caption.copyWith(color: palette.heading),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Makes a card tappable and gives it one clear screen reader label:
/// "{name}, {hint}, {issuer}".
class _CardButton extends StatefulWidget {
  final Credential credential;

  /// Where it opens from.
  final CardOrigin origin;
  final String? hintText;
  final Widget child;

  /// How far the card moves down while it is pressed: it gives way under
  /// the finger, so a press is felt before the card opens. A little less in
  /// the list and grid, where the cards are smaller.
  final double pressDepth;

  /// The screen reader's ways to move it to another place ([moveActions]).
  final Map<CustomSemanticsAction, VoidCallback>? moves;

  /// The card open in the detail pane beside the list: read as selected.
  final bool selected;

  /// Why a search found it, read after the rest ([_MatchLine]).
  final String? matchText;

  /// The field a search found it by (a claim path key): the card opens on it.
  final String? found;

  /// A list row: it lights up grey under the finger on this fill, as every
  /// list row, instead of giving way ([pressDepth] is not used).
  final Color? rowFill;

  const _CardButton({
    required this.credential,
    required this.origin,
    required this.child,
    this.hintText,
    this.matchText,
    this.found,
    required this.pressDepth,
    this.moves,
    this.selected = false,
    this.rowFill,
  });

  @override
  State<_CardButton> createState() => _CardButtonState();
}

class _CardButtonState extends State<_CardButton> {
  bool _pressed = false;

  /// A card goes down quickly as it is pressed, and springs back.
  static const _pressIn = Duration(milliseconds: 90);
  static const _pressOut = Duration(milliseconds: 260);

  void _press(bool pressed) {
    if (mounted && pressed != _pressed) setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final credential = widget.credential;
    final label = [
      credential.name,
      if ((widget.hintText ?? "").isNotEmpty) widget.hintText,
      credential.issuer.name,
      if ((widget.matchText ?? "").isNotEmpty) widget.matchText,
    ].join(", ");
    void open() => openCard(
      context,
      credential,
      origin: widget.origin,
      found: widget.found,
    );
    final rowFill = widget.rowFill;
    if (rowFill != null) {
      // A list row: the theme's grey highlight (no splash), on a fill of
      // its own so it stays opaque while it is in the hand; the lines next
      // to it give way while it is lit.
      return Semantics(
        button: true,
        selected: widget.selected ? true : null,
        label: label,
        customSemanticsActions: widget.moves,
        excludeSemantics: true,
        onTap: open,
        child: Material(
          color: rowFill,
          child: RowPress(
            key: Key("${credential.credentialId}_tile"),
            onTap: open,
            onHighlightChanged: RowHighlight.of(context),
            child: widget.child,
          ),
        ),
      );
    }
    final depth = widget.pressDepth;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: widget.selected ? true : null,
      label: label,
      customSemanticsActions: widget.moves,
      excludeSemantics: true,
      onTap: open,
      child: GestureDetector(
        key: Key("${credential.credentialId}_tile"),
        behavior: HitTestBehavior.opaque,
        // A tap down arrives only once it is not a scroll (or after a short
        // wait), so scrolling over the stack does not push cards.
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        onTap: open,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: _pressed && !reduceMotion ? depth : 0),
          duration: _pressed ? _pressIn : _pressOut,
          curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
          child: widget.child,
          builder: (context, dy, child) =>
              Transform.translate(offset: Offset(0, dy), child: child),
        ),
      ),
    );
  }
}

/// Under a search result that was found through one of its fields, which
/// field: "Woonplaats: Utrecht" for a value, "Bevat BSN" for a label (never
/// its value: a result shows no more than was typed), and how many more.
class _MatchLine extends StatelessWidget {
  final CardSearchResult result;

  const _MatchLine({required this.result});

  FieldHit get _hit => result.hits.first;

  static TextStyle style(BuildContext context) {
    final palette = YiviPalette.of(context);
    return palette.rowSubtitle.copyWith(color: palette.heading);
  }

  String _more(BuildContext context) => result.hits.length > 1
      ? " · ${context.tr("wallet.search.more", {"count": "${result.hits.length - 1}"})}"
      : "";

  /// What a screen reader says.
  String plainText(BuildContext context) {
    final f = _hit.field;
    final what = _hit.kind == FieldHitKind.label
        ? context.tr("wallet.search.contains", {"label": f.label})
        : "${f.label}: ${f.value}";
    return what + _more(context);
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final f = _hit.field;
    final InlineSpan what;
    if (_hit.kind == FieldHitKind.label) {
      // The label goes where {label} is in the sentence, marked.
      const slot = "\u0000";
      final parts = context
          .tr("wallet.search.contains", {"label": slot})
          .split(slot);
      what = TextSpan(
        children: [
          TextSpan(text: parts.first),
          searchMarkSpan(f.label, _hit.match, palette),
          if (parts.length > 1) TextSpan(text: parts[1]),
        ],
      );
    } else {
      what = TextSpan(
        children: [
          TextSpan(text: "${f.label}: "),
          searchMarkSpan(f.value ?? "", _hit.match, palette),
        ],
      );
    }
    return Text.rich(
      key: const Key("search_match_line"),
      TextSpan(
        children: [
          what,
          TextSpan(text: _more(context)),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style(context),
    );
  }
}

/// Moves a card in the user's order ([DragToArrange.onMove]).
void Function(int from, int to) _reorder(WidgetRef ref) =>
    ref.read(credentialOrderControllerProvider.notifier).reorder;

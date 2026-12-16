import "package:collection/collection.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:intl/intl.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/activity_query.dart";
import "../../../models/log_entry.dart";
import "../../../providers/pane_selection_provider.dart";
import "../../../providers/wallet_cards_provider.dart";
import "../../../routing/navigation.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/i18n.dart";
import "../../../widgets/credential_card/card_pile.dart";
import "../../../widgets/surfaces/corner_badge.dart";
import "../../../widgets/surfaces/row_highlight.dart";
import "../activity_entry.dart";
import "activity_detail_parts.dart";

/// One log entry as a row of the Activity tab: the entry's cards as a small
/// pile with the other party's logo on its corner, the party and when, and
/// one line with what happened (a small badge, the row's one colour) and to
/// which cards. Every row is as high as the next. Rows sit edge to edge on
/// a white band, a divider between them; pressed, a row turns grey.
class ActivityCard extends ConsumerWidget {
  final LogInfo logEntry;

  /// Whether the detail pane shows this entry: the row is tinted.
  final bool selected;

  /// The card the list is filtered on: the row then says which of its
  /// fields went along instead of naming the cards.
  final ActivityCardRef? focusCard;

  /// A divider under the row, from the text to the edge: all but the last
  /// row of a band.
  final bool divider;

  /// Only the time, not the day: in a list with a header per day.
  final bool timeOnly;

  /// Whether the row is on a card's own details, that card being the page:
  /// it then says only what happened, without the fields or cards that went
  /// along or their pictures (the entry itself lists them), and has a
  /// chevron.
  final bool onCard;

  /// Opens the entry: on the Activity tab, or over the card for a card's
  /// activity.
  final VoidCallback onTap;

  const ActivityCard({
    super.key,
    required this.logEntry,
    this.selected = false,
    this.focusCard,
    this.divider = false,
    this.timeOnly = false,
    this.onCard = false,
    required this.onTap,
  });

  /// The other party's logo at the start of a card's own row ([onCard]),
  /// and of a row without cards.
  static const double logoSize = 44;

  /// The cards at the start of the row, and the logo on their corner.
  static const double pileCardWidth = 44;
  static const double pileLogoSize = 26;

  /// How far the logo sticks out of the pile's box: it lies on the corner
  /// of one card in the middle, and of a full fan.
  static const Offset _logoOut = Offset(4, 6);

  static const double minHeight = 72;

  /// How wide the row's start is: the pile with the logo's overhang, or on
  /// a card's own row the logo.
  static double leadWidth({required bool onCard}) =>
      onCard ? logoSize : CardPile.sizeFor(pileCardWidth).width + _logoOut.dx;

  /// Where the divider starts: under the text.
  static double dividerIndent({required bool onCard}) =>
      YiviSpace.x16 + leadWidth(onCard: onCard) + YiviSpace.x12;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = YiviPalette.of(context);
    final wallet = ref.watch(walletCardsProvider);
    final entry = ActivityEntry.fromLog(logEntry, wallet: wallet);
    final kind = entry.kind;
    // Deleted cards with nothing to draw keep the old row (the issuer).
    final deleted = kind == ActivityKind.deleted && entry.cards.isNotEmpty;
    final time = entry.localTime;
    final timestamp = timeOnly
        ? activityTime(context, time)
        : _formatActivityTimestamp(context, time);
    final titles = [for (final c in entry.cards) c.credential.name];
    final focus = focusCard;
    final focused = focus == null
        ? null
        : entry.cards.firstWhereOrNull(
            (c) =>
                c.credential.credentialId == focus.credentialId &&
                (focus.hash == null ||
                    c.credential.hash.isEmpty ||
                    c.credential.hash == focus.hash),
          );
    final shared = focused == null
        ? ""
        : describeShared(focused.credential.attributes);
    final cardsText = shared.isNotEmpty
        ? shared
        : titles.length > 2
        ? "${titles.take(2).join(", ")} +${titles.length - 2}"
        : titles.join(", ");

    return Semantics(
      label: context.tr(kind.semanticsKey, {
        "otherParty": entry.party.name,
        "issuerName": entry.party.name,
        "date": timestamp,
      }),
      button: true,
      selected: selected,
      excludeSemantics: true,
      child: Material(
        color: selected
            ? palette.primary.withValues(alpha: palette.isDark ? 0.22 : 0.12)
            : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          // The lines next to the row give way while it is lit.
          onHighlightChanged: RowHighlight.of(context),
          child: Stack(
            children: [
              Container(
                // As high as the next row; higher only with large text.
                constraints: BoxConstraints(minHeight: onCard ? 0 : minHeight),
                alignment: AlignmentDirectional.centerStart,
                padding: EdgeInsetsDirectional.fromSTEB(
                  YiviSpace.x16,
                  YiviSpace.x12,
                  onCard ? 40 : YiviSpace.x16,
                  YiviSpace.x12,
                ),
                child: Row(
                  spacing: YiviSpace.x12,
                  children: [
                    ExcludeSemantics(
                      child: onCard
                          ? _LogoLead(entry: entry)
                          : _PileLead(entry: entry),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: YiviSpace.x2,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            spacing: YiviSpace.x8,
                            children: [
                              Expanded(
                                child: Text(
                                  deleted ? cardsText : entry.party.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: palette
                                      .display(16, weight: FontWeight.w500)
                                      .copyWith(color: palette.text),
                                ),
                              ),
                              Text(
                                timestamp,
                                style: palette.rowSubtitle.copyWith(
                                  color: palette.secondaryText,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            spacing: 6,
                            children: [
                              // On the Activity tab the logo has the
                              // corner, so what happened is said here, in
                              // its colour.
                              if (!onCard)
                                CornerBadge(
                                  icon: kind.icon,
                                  fill: kind.badge,
                                  size: 16,
                                  iconSize: 10,
                                ),
                              Flexible(
                                child: Text(
                                  !onCard && !deleted && cardsText.isNotEmpty
                                      ? "${context.tr(kind.labelKey)} · $cardsText"
                                      : context.tr(kind.labelKey),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: palette.paragraphSmall.copyWith(
                                    color: palette.heading,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // On a card's details, among rows that only show something,
              // the chevron says this one opens; on the Activity tab every
              // row does.
              if (onCard)
                PositionedDirectional(
                  end: 12,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 22,
                      color: palette.faint,
                    ),
                  ),
                ),
              if (divider)
                PositionedDirectional(
                  start: dividerIndent(onCard: onCard),
                  end: 0,
                  bottom: 0,
                  child: RowLine.below(
                    child: Divider(height: 1, color: palette.divider),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The start of a row on a card's own details: the other party's logo with
/// what happened on its corner.
class _LogoLead extends StatelessWidget {
  final ActivityEntry entry;

  const _LogoLead({required this.entry});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final kind = entry.kind;
    return SizedBox.square(
      dimension: ActivityCard.logoSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ActivityPartyLogo(party: entry.party, size: ActivityCard.logoSize),
          PositionedDirectional(
            end: -3,
            bottom: -3,
            child: CornerBadge(
              icon: kind.icon,
              fill: kind.badge,
              size: 20,
              iconSize: 12,
              ring: palette.surface,
              ringWidth: 2,
            ),
          ),
        ],
      ),
    );
  }
}

/// The start of a row on the Activity tab: the entry's cards as a pile with
/// the other party's logo on its corner. Deleted cards are grey and have
/// the bin there (no party was involved); an entry without cards is the
/// logo alone.
class _PileLead extends StatelessWidget {
  final ActivityEntry entry;

  const _PileLead({required this.entry});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final kind = entry.kind;
    final cards = entry.cards;
    final deleted = kind == ActivityKind.deleted;
    final pile = CardPile.sizeFor(ActivityCard.pileCardWidth);
    const out = ActivityCard._logoOut;
    const logo = ActivityCard.pileLogoSize;
    return SizedBox(
      width: ActivityCard.leadWidth(onCard: false),
      height: pile.height,
      child: cards.isEmpty
          ? Center(
              child: OverflowBox(
                maxHeight: ActivityCard.logoSize,
                maxWidth: ActivityCard.logoSize,
                child: ActivityPartyLogo(
                  party: entry.party,
                  size: ActivityCard.logoSize,
                ),
              ),
            )
          : Stack(
              clipBehavior: Clip.none,
              children: [
                PositionedDirectional(
                  start: 0,
                  top: 0,
                  child: CardPile(
                    key: Key(
                      deleted
                          ? "activity_row_deleted_cards"
                          : "activity_row_cards",
                    ),
                    cards: [for (final c in cards) c.art],
                    cardWidth: ActivityCard.pileCardWidth,
                    greyedOut: deleted,
                  ),
                ),
                PositionedDirectional(
                  end: 0,
                  bottom: -out.dy,
                  child: deleted
                      ? CornerBadge(
                          icon: kind.icon,
                          fill: kind.badge,
                          size: logo,
                          iconSize: 14,
                          ring: palette.surface,
                          ringWidth: 2,
                        )
                      : ActivityPartyLogo(
                          party: entry.party,
                          size: logo,
                          ring: palette.surface,
                        ),
                ),
              ],
            ),
    );
  }
}

/// When an entry happened, for its row: the time today, "Yesterday", or
/// else the day and month ("11 Oct").
String _formatActivityTimestamp(BuildContext context, DateTime time) {
  final daysAgo = activityDaysAgo(time);
  if (daysAgo == 0) return activityTime(context, time);
  if (daysAgo == 1) return context.tr("activity.yesterday");
  final lang = context.lang;
  if (time.year == DateTime.now().year) {
    return DateFormat.MMMd(lang).format(time);
  }
  return DateFormat.yMMMd(lang).format(time);
}

/// Whether [a] and [b] are the same entry of the log (the list makes new
/// objects when it reloads).
bool sameLog(LogInfo a, LogInfo b) => logKey(a) == logKey(b);

/// Opens the details of [logEntry]: in the detail pane in the tablet layout,
/// else on a screen of its own.
void openActivity(BuildContext context, LogInfo logEntry) {
  if (useHomePanes(context)) {
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(selectedActivityProvider.notifier).select(logEntry);
    return;
  }
  context.pushActivityDetailsScreen(logInfo: logEntry);
}

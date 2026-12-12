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
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/surfaces/corner_badge.dart";
import "../../../widgets/surfaces/row_highlight.dart";
import "../activity_entry.dart";
import "activity_detail_parts.dart";

/// One log entry as a row of the Activity tab: the other party's logo with
/// a badge for what happened (the row's one colour), the party and when,
/// what happened and to which cards, and the cards' pictures under that.
/// Rows sit edge to edge on a white band, a divider between them; pressed,
/// a row turns grey.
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

  /// The other party's logo at the start of the row.
  static const double logoSize = 44;

  /// Where the divider starts: under the text, past the logo.
  static const double dividerIndent = 16 + logoSize + 12;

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
              Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  YiviSpace.x16,
                  YiviSpace.x12,
                  onCard ? 40 : YiviSpace.x16,
                  YiviSpace.x12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: YiviSpace.x12,
                  children: [
                    ExcludeSemantics(
                      child: SizedBox.square(
                        dimension: logoSize,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // Deleted: no party was involved, so the
                            // cards themselves stand where its logo would.
                            if (deleted)
                              _DeletedCards(entry: entry)
                            else
                              ActivityPartyLogo(
                                party: entry.party,
                                size: logoSize,
                              ),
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
                      ),
                    ),
                    Expanded(
                      child: Column(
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
                                style: palette
                                    .body(13)
                                    .copyWith(color: palette.secondaryText),
                              ),
                            ],
                          ),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  // In the line's grey: the badge alone says
                                  // it in colour.
                                  text: context.tr(kind.labelKey),
                                ),
                                if (!onCard && !deleted && cardsText.isNotEmpty)
                                  TextSpan(text: " · $cardsText"),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: palette
                                .body(14)
                                .copyWith(color: palette.heading),
                          ),
                          if (!onCard && !deleted && entry.cards.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: YiviSpace.x4),
                              child: ActivityCardThumbs(entry: entry),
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
                  start: dividerIndent,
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

/// The deleted cards at the start of their row, in grey: the first one, and
/// with more than one, the next peeking out behind it.
class _DeletedCards extends StatelessWidget {
  final ActivityEntry entry;

  const _DeletedCards({required this.entry});

  @override
  Widget build(BuildContext context) {
    final cards = entry.cards;
    const size = ActivityCard.logoSize;
    final many = cards.length > 1;
    final width = many ? size - 5 : size;
    return SizedBox.square(
      key: const Key("activity_row_deleted_cards"),
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (many)
            Align(
              alignment: const Alignment(1, -0.35),
              child: Opacity(
                opacity: 0.6,
                child: CredentialCardArt(
                  credential: cards[1].art,
                  width: width,
                  greyedOut: true,
                ),
              ),
            ),
          Align(
            alignment: many ? const Alignment(-1, 0.35) : Alignment.center,
            child: CredentialCardArt(
              credential: cards.first.art,
              width: width,
              greyedOut: true,
            ),
          ),
        ],
      ),
    );
  }
}

/// The pictures of an entry's cards in a row, a little apart; past four,
/// a "+n".
class ActivityCardThumbs extends StatelessWidget {
  final ActivityEntry entry;

  const ActivityCardThumbs({super.key, required this.entry});

  static const double cardWidth = 34;
  static const double _gap = 4;
  static const int _max = 4;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final cards = entry.cards;
    final shown = cards.take(_max).toList();
    // Side by side, a little apart: each card reads on its own.
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: _gap,
        children: [
          for (final card in shown)
            CredentialCardArt(
              credential: card.art,
              width: cardWidth,
              greyedOut: card.deleted,
            ),
          if (cards.length > _max)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: YiviSpace.x2),
              child: Text(
                "+${cards.length - _max}",
                style: palette
                    .body(12, weight: FontWeight.w600)
                    .copyWith(color: palette.secondaryText),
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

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
import "../../../widgets/surfaces/party_row.dart";
import "../../../widgets/surfaces/row_highlight.dart";
import "../activity_entry.dart";
import "activity_detail_parts.dart";

/// One log entry as a row, on the Activity tab and on a card's details: the
/// other party's logo with what happened on its corner (a small badge, the
/// row's one colour), the party, and one grey line with what happened.
///
/// On the Activity tab names are long and rows many, so a row has room: the
/// name has the whole line, and the grey line under it is short (what
/// happened and how much: the details shared, the cards received; the time
/// at its end). Rows sit edge to
/// edge on a white band, a divider between them; pressed, a row turns grey.
/// On a card's details the time is next to the name.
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
  /// along (the entry itself lists them), and has a chevron.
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

  /// The other party's logo at the start of the row; deleted cards lie in
  /// a box as wide.
  static const double logoSize = PartyRow.logoSize;

  /// The deleted cards at the start of their row.
  static const double deletedCardWidth = 40;

  /// Between the logo and the text on the Activity tab.
  static const double _tabLeadGap = 14;

  /// Where the divider starts: under the text.
  static double dividerIndent({required bool onCard}) =>
      YiviSpace.x16 + logoSize + (onCard ? PartyRow.gap : _tabLeadGap);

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
    // The cards by name: the title of a row about deleted cards.
    final cardsText = titles.length > 2
        ? "${titles.take(2).join(", ")} +${titles.length - 2}"
        : titles.join(", ");
    // What the grey line of the Activity tab says after what happened: the
    // fields of the card the list is about, else a number (the entry
    // itself names them). Shared and signed: how many details went out;
    // received: how many cards came in.
    final received = entry.cards
        .where((c) => c.role == ActivityRole.received)
        .length;
    final sent = [
      for (final c in entry.cards)
        if (c.role == ActivityRole.shared || c.role == ActivityRole.signedWith)
          ...c.credential.attributes.where((a) => a.value != null),
    ].length;
    final about = deleted
        ? ""
        : shared.isNotEmpty
        ? shared
        : sent > 0
        ? context.plural("activity.details_count", sent)
        : received > 0
        ? context.plural("wallet.count", received)
        : "";
    final happened = context.tr(kind.labelKey);
    final line = Text(
      onCard || about.isEmpty ? happened : "$happened · $about",
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: PartyRow.secondStyle(palette),
    );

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
        child: RowPress(
          onTap: onTap,
          // The lines next to the row give way while it is lit.
          onHighlightChanged: RowHighlight.of(context),
          child: Stack(
            children: [
              // On a card's details, among rows that only show something,
              // the chevron says this one opens; on the Activity tab every
              // row does.
              PartyRow(
                chevron: onCard,
                verticalPadding: onCard ? YiviSpace.x12 : 18,
                leadGap: onCard ? PartyRow.gap : _tabLeadGap,
                lineGap: onCard ? YiviSpace.x2 : 5,
                // Deleted cards are the row's subject, no party was
                // involved: they stand where the logo would.
                lead: ExcludeSemantics(
                  child: deleted && !onCard
                      ? _DeletedLead(entry: entry)
                      : _LogoLead(entry: entry),
                ),
                title: deleted ? cardsText : entry.party.name,
                time: onCard ? timestamp : null,
                second: onCard
                    ? line
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        spacing: YiviSpace.x8,
                        children: [
                          Expanded(child: line),
                          Text(
                            timestamp,
                            style: palette.rowSubtitle.copyWith(
                              color: palette.secondaryText,
                            ),
                          ),
                        ],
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

/// The start of a row: the other party's logo with what happened on its
/// corner.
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
              fill: kind.badge(YiviPalette.of(context)),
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

/// The start of a row about deleted cards: the cards, grey, with the bin on
/// their corner, in a box as wide as a logo (a fan of several sticks out a
/// little at both sides).
class _DeletedLead extends StatelessWidget {
  final ActivityEntry entry;

  const _DeletedLead({required this.entry});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final kind = entry.kind;
    final pile = CardPile.sizeFor(ActivityCard.deletedCardWidth);
    return SizedBox.square(
      dimension: ActivityCard.logoSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Center(
            child: OverflowBox(
              maxWidth: pile.width,
              maxHeight: pile.height,
              child: CardPile(
                key: const Key("activity_row_deleted_cards"),
                cards: [for (final c in entry.cards) c.art],
                cardWidth: ActivityCard.deletedCardWidth,
                greyedOut: true,
              ),
            ),
          ),
          PositionedDirectional(
            end: -3,
            bottom: -3,
            child: CornerBadge(
              icon: kind.icon,
              fill: kind.badge(palette),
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

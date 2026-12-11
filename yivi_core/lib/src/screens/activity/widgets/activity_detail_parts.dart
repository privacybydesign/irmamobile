import "package:intl/intl.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/log_entry.dart";
import "../../../models/requestor_trust.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../theme/yivi_tone.dart";
import "../../../util/i18n.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/bars/compact_bar.dart";
import "../../../widgets/buttons/press_scale.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/credential_card/card_attribute_list.dart";
import "../../../widgets/credential_card/card_fan.dart";
import "../../../widgets/credential_card/card_pile_row.dart";
import "../../../widgets/credential_card/card_tile.dart";
import "../../../widgets/flight/flight.dart";
import "../../../widgets/layout/centred_max_width.dart";
import "../../../widgets/surfaces/corner_badge.dart";
import "../../../widgets/surfaces/list_row.dart";
import "../../../widgets/surfaces/party_avatar.dart";
import "../../../widgets/surfaces/status_chip.dart";
import "../../../widgets/surfaces/surface_card.dart";
import "../../../widgets/text/balanced_text.dart";
import "../../../widgets/text/section_header.dart";
import "../../../widgets/text/translated_text.dart";
import "../../need_help/activity_help.dart";
import "../../session/disclosure/card_spots.dart";
import "../../session/disclosure/disclosure_value_list.dart";
import "../../session/disclosure/disclosure_words.dart";
import "../../session/disclosure/signed_message.dart";
import "../../session/models/technical_details.dart";
import "../../session/requestor/party_hero.dart";
import "../../session/requestor/requestor_trust_page.dart";
import "../activity_entry.dart";

/// The text colour of [kind] on a surface, in both themes.
Color activityKindInk(YiviPalette palette, ActivityKind kind) => switch (kind) {
  ActivityKind.shared => palette.link,
  ActivityKind.received => palette.successTextInk,
  ActivityKind.signed => palette.heading,
  ActivityKind.deleted => palette.danger,
};

/// "Sun 11 Oct", the date on the pass header and the compact bar.
String activityShortDate(BuildContext context, DateTime time) =>
    DateFormat("EEE d MMM", context.lang).format(time);

/// The time of day ("14:05").
String activityTime(BuildContext context, DateTime time) =>
    DateFormat.jm(context.lang).format(time);

/// When, for the header of an entry's details: "Today 14:05", "Yesterday
/// 14:05", else "11 Oct 2026, 14:05".
String activityWhen(BuildContext context, DateTime time) {
  final at = activityTime(context, time);
  return switch (activityDaysAgo(time)) {
    <= 0 => "${context.tr("activity.ago.today")} $at",
    1 => "${context.tr("activity.yesterday")} $at",
    _ => "${DateFormat.yMMMd(context.lang).format(time)}, $at",
  };
}

/// How many days before today [time] was (0 today, 1 yesterday).
int activityDaysAgo(DateTime time) {
  final n = DateTime.now();
  return DateTime(
    n.year,
    n.month,
    n.day,
  ).difference(DateTime(time.year, time.month, time.day)).inDays;
}

/// "Today", "Yesterday", "6 days ago", "3 weeks ago" …
String activityAgo(BuildContext context, DateTime time) {
  final days = activityDaysAgo(time);
  if (days <= 0) return context.tr("activity.ago.today");
  if (days == 1) return context.tr("activity.yesterday");
  if (days < 7) return context.plural("activity.ago.days", days);
  if (days < 30) {
    return context.plural("activity.ago.weeks", days ~/ 7);
  }
  if (days < 365) {
    return context.plural("activity.ago.months", days ~/ 30);
  }
  return context.plural("activity.ago.years", days ~/ 365);
}

/// The other party's logo, round as on the share screen ([PartyAvatar]).
class ActivityPartyLogo extends StatelessWidget {
  final ActivityParty party;
  final double size;

  /// A 2 pt ring around the logo, drawn inside [size], that sets it apart
  /// from the cards under it (on the hero's pile).
  final Color? ring;

  const ActivityPartyLogo({
    super.key,
    required this.party,
    required this.size,
    this.ring,
  });

  @override
  Widget build(BuildContext context) {
    final ring = this.ring;
    final avatar = PartyAvatar(
      name: party.name,
      image: party.logo,
      imagePath: party.logoPath,
      size: ring == null ? size : size - 4,
      pale: true,
    );
    if (ring == null) return avatar;
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(YiviSpace.x2),
      decoration: BoxDecoration(color: ring, shape: BoxShape.circle),
      child: avatar,
    );
  }
}

/// The bar's title on an entry's details once the header has gone under
/// it: the party's logo and name, and under them what happened and when
/// ("↓ Received · 1 Nov").
class ActivityBarTitle extends StatelessWidget {
  final ActivityEntry entry;

  const ActivityBarTitle({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final kind = entry.kind;
    final party = entry.party;
    final when = DateFormat.MMMd(context.lang).format(entry.localTime);
    final deleted = kind == ActivityKind.deleted && entry.cards.isNotEmpty;
    final name = ActivityHeroHeader.nameOf(context, entry);
    return Semantics(
      label: name,
      excludeSemantics: true,
      child: Column(
        key: const Key("activity_bar_title"),
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: YiviSpace.x8,
            children: [
              // Deleted cards: the card, as in the header.
              if (deleted)
                CredentialCardArt(
                  credential: entry.cards.first.art,
                  width: 28,
                  greyedOut: true,
                )
              else
                ActivityPartyLogo(party: party, size: 20),
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: palette
                      .display(15)
                      .copyWith(color: palette.text, height: 20 / 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 1),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: YiviSpace.x4,
            children: [
              CornerBadge(
                icon: kind.icon,
                fill: kind.badge,
                size: 14,
                iconSize: 9,
              ),
              Flexible(
                child: Text(
                  "${context.tr(kind.labelKey)} · $when",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: palette
                      .body(12)
                      .copyWith(color: palette.secondaryText, height: 16 / 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Opens the party of [entry] on its page, as it was then: the request is
/// over, so there is nothing to decide ([RequestorTrustPage.past]), and the
/// technical details are what the log keeps. Null when the log has no party
/// to show (a deletion), or its trust was not evaluated.
VoidCallback? activityPartyOpener(
  BuildContext context,
  ActivityEntry entry, {
  Object? logoHeroTag,
}) {
  final party = entry.party.trusted;
  if (party == null) return null;
  if (requestorTrustOf(party) == RequestorTrust.unevaluated) return null;
  final log = entry.log;
  final received = entry.kind == ActivityKind.received;
  final DisclosureLog? disclosure = log.disclosureLog ?? log.signedMessageLog;
  final issuance = log.issuanceLog;
  final protocol = issuance?.protocol ?? disclosure?.protocol;
  final cards = issuance?.credentials ?? disclosure?.credentials ?? const [];
  return () => pushRequestorTrustPage(
    context: context,
    requestor: party,
    issuer: received,
    past: true,
    logoHeroTag: logoHeroTag,
    technicalDetails: protocol == null
        ? null
        : loggedTechnicalDetailsOf(
            party: party,
            protocol: protocol,
            cards: cards,
            received: received,
            t: context.tr,
          ),
    technicalIntro: context.tr("activity.tech.intro"),
  );
}

/// The top of an entry's details, on the page colour, as the party hero
/// of a request ([PartyHero]): the other party's logo (96) with what
/// happened as a badge on its corner, a grey sentence that says what
/// happened ("You shared data with"), the party's name, the line that says
/// who vouches for it, and two pills: the day and the time. Each fact
/// once: the cards themselves are under it.
///
/// What you received is drawn as its cards, fanned out, with the party's
/// logo on their corner ([CardFan]).
///
/// With [onParty] the logo and the line open the party's page.
class ActivityHeroHeader extends StatelessWidget {
  final ActivityEntry entry;

  /// The room above the logo: it runs up under the bar and the status bar.
  final double top;

  /// On the party's name, the page's large title, so the page can tell
  /// when it has gone under the bar (and show the party there).
  final Key? nameKey;

  /// Opens the party's page ([activityPartyOpener]).
  final VoidCallback? onParty;

  /// The logo's hero tag into the party's page.
  final Object? logoHeroTag;

  const ActivityHeroHeader({
    super.key,
    required this.entry,
    required this.top,
    this.nameKey,
    this.onParty,
    this.logoHeroTag,
  });

  static const double logoSize = PartyHero.logoSize;
  static const double badgeSize = 32;

  /// What happened, above the party's name.
  static String sentenceOf(BuildContext context, ActivityEntry entry) =>
      switch (entry.kind) {
        ActivityKind.shared => context.tr("activity.hero.shared"),
        ActivityKind.received => context.plural(
          "activity.hero.received",
          _received(entry).length,
        ),
        ActivityKind.signed => context.tr("activity.hero.signed"),
        ActivityKind.deleted => context.tr("activity.hero.deleted"),
      };

  /// What the sentence is about, as the page's large title: the other
  /// party, or for deleted cards (no party was involved) the card's name,
  /// with more than one how many.
  static String nameOf(BuildContext context, ActivityEntry entry) {
    if (entry.kind != ActivityKind.deleted || entry.cards.isEmpty) {
      return entry.party.name;
    }
    final cards = entry.cards;
    return cards.length == 1
        ? cards.single.credential.name
        : context.plural("activity.hero.deleted_cards", cards.length);
  }

  static List<ActivityEntryCard> _received(ActivityEntry entry) => [
    for (final c in entry.cards)
      if (c.role == ActivityRole.received) c,
  ];

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final kind = entry.kind;
    final party = entry.party;
    final trusted = party.trusted;
    final onParty = this.onParty;
    final heroTag = logoHeroTag;
    final sentence = sentenceOf(context, entry);
    final received = kind == ActivityKind.received
        ? _received(entry)
        : const <ActivityEntryCard>[];
    // Deleted cards: no party was involved, the cards are the picture.
    final deleted = kind == ActivityKind.deleted && entry.cards.isNotEmpty;
    final name = nameOf(context, entry);

    // As one hero into the party's page: what is on the logo flies with
    // it, so it is never under it on the way back.
    Widget flies(Widget logo) => heroTag == null
        ? logo
        : Hero(
            tag: heroTag,
            transitionOnUserGestures: true,
            flightShuttleBuilder: (_, _, _, _, to) => Material(
              type: MaterialType.transparency,
              child: (to.widget as Hero).child,
            ),
            child: logo,
          );

    final Widget picture;
    if (deleted) {
      // What you deleted, in grey, with the bin on the corner.
      picture = Padding(
        padding: const EdgeInsets.only(bottom: CardFan.badgeBelow),
        child: CardFan(
          key: const Key("activity_hero_deleted"),
          cards: [for (final c in entry.cards) c.art],
          greyedOut: true,
          ring: palette.background,
          logo: CornerBadge(
            icon: kind.icon,
            fill: kind.badge,
            size: CardFan.logoSize,
            iconSize: 18,
          ),
        ),
      );
    } else if (received.isNotEmpty) {
      // What you got, with who gave it on the corner.
      picture = Padding(
        padding: const EdgeInsets.only(bottom: CardFan.badgeBelow),
        child: CardFan(
          key: const Key("activity_hero_fan"),
          cards: [for (final c in received) c.art],
          ring: palette.background,
          logo: flies(ActivityPartyLogo(party: party, size: CardFan.logoSize)),
        ),
      );
    } else {
      // The logo with what happened on its corner.
      picture = SizedBox.square(
        key: const Key("activity_hero_logo"),
        dimension: logoSize,
        child: flies(
          SizedBox.square(
            dimension: logoSize,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ActivityPartyLogo(party: party, size: logoSize),
                Positioned(
                  right: -7,
                  bottom: -7,
                  child: CornerBadge(
                    icon: kind.icon,
                    fill: kind.badge,
                    size: badgeSize,
                    iconSize: 18,
                    ring: palette.background,
                    ringWidth: 3,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final time = entry.localTime;
    final column = Column(
      children: [
        // Opens the party's page, as the line does.
        if (onParty == null)
          ExcludeSemantics(child: picture)
        else
          Semantics(
            button: true,
            label: context.tr("share.party_line.unevaluated"),
            excludeSemantics: true,
            child: PressScale(
              child: GestureDetector(
                key: const Key("activity_hero_party"),
                behavior: HitTestBehavior.opaque,
                onTap: onParty,
                child: picture,
              ),
            ),
          ),
        const SizedBox(height: YiviSpace.x16),
        // One heading: what happened and with whom.
        Semantics(
          header: true,
          label: "$sentence $name",
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BalancedText(
                sentence,
                textKey: const Key("activity_hero_sentence"),
                maxScale: 2,
                style: palette
                    .display(15, weight: FontWeight.w600)
                    .copyWith(height: 20 / 15, color: palette.secondaryText),
              ),
              const SizedBox(height: 2),
              BalancedText(
                name,
                textKey: nameKey,
                maxScale: 2,
                keepWords: true,
                style: palette
                    .display(26, weight: FontWeight.w700)
                    .copyWith(height: 32 / 26, color: palette.text),
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        // Who vouches for the party, as the share screen says it. No web
        // address: it can differ from the name and confuse; the party's
        // page has it.
        if (deleted)
          // No party, so no line about one.
          const SizedBox(height: YiviSpace.x4)
        else if (trusted != null)
          PartyLine(
            key: const Key("activity_hero_trust"),
            requestor: trusted,
            onTap: onParty,
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              heightFactor: 1,
              child: Text(
                context.tr("activity.unknown_party"),
                key: const Key("activity_hero_trust"),
                textAlign: TextAlign.center,
                style: palette
                    .body(15.5, weight: FontWeight.w600)
                    .copyWith(height: 22 / 15.5, color: palette.secondaryText),
              ),
            ),
          ),
        const SizedBox(height: YiviSpace.x8),
        // When: the day and the time, each in its pill.
        Wrap(
          alignment: WrapAlignment.center,
          spacing: YiviSpace.x8,
          runSpacing: YiviSpace.x8,
          children: [
            _HeroPill(
              key: const Key("activity_hero_date"),
              icon: Icons.calendar_today_outlined,
              text: DateFormat.yMMMMEEEEd(context.lang).format(time),
            ),
            _HeroPill(
              key: const Key("activity_hero_time"),
              icon: Icons.schedule_rounded,
              text: activityTime(context, time),
            ),
          ],
        ),
      ],
    );

    return KeyedSubtree(
      key: const Key("activity_hero"),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          YiviSpace.x16,
          top + YiviSpace.x4,
          YiviSpace.x16,
          YiviSpace.x16,
        ),
        child: column,
      ),
    );
  }
}

/// A pill under the hero's line: an icon and a few words, on the surface
/// colour, 40 high.
class _HeroPill extends StatelessWidget {
  final IconData icon;
  final String text;

  const _HeroPill({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 40),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: ShapeDecoration(
        color: palette.surface,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: YiviSpace.x8,
        children: [
          ExcludeSemantics(
            child: Icon(icon, size: 18, color: palette.secondaryText),
          ),
          Flexible(
            child: Text(
              text,
              style: palette
                  .display(14, weight: FontWeight.w600)
                  .copyWith(height: 20 / 14, color: palette.text),
            ),
          ),
        ],
      ),
    );
  }
}

/// The entry in one line, as the header of the low detail pane of a phone
/// held sideways: logo, name, and "Shared · Sun 11 Oct · 14:32".
class ActivityCompactBar extends StatelessWidget {
  final ActivityEntry entry;

  const ActivityCompactBar({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final time = entry.localTime;
    return CompactBar(
      leading: ActivityPartyLogo(party: entry.party, size: 32),
      title: entry.party.name,
      subtitle: TextSpan(
        children: [
          TextSpan(
            text: context.tr(entry.kind.labelKey),
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: activityKindInk(palette, entry.kind),
            ),
          ),
          TextSpan(
            text:
                " · ${activityShortDate(context, time)}"
                " · ${activityTime(context, time)}",
          ),
        ],
      ),
    );
  }
}

/// The heading above a section's cards ("You received"), only when an
/// entry has more than one: otherwise the header says it already.
class ActivitySectionLabel extends StatelessWidget {
  final ActivityRole role;

  const ActivitySectionLabel({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    return SectionHeader(context.tr(role.titleKey));
  }
}

/// One card of a log entry, as a share screen tile: small card art, its
/// name and issuer, "Deleted" when it was, and the values in the log (only the
/// shared ones for a disclosure).
class ActivityCredentialTile extends StatelessWidget {
  final LogCredential credential;
  final ActivityEntryCard card;

  /// Where the card's art is drawn, for flights to and from it
  /// ([FlightSpot]).
  final GlobalKey? artKey;

  ActivityCredentialTile({super.key, required this.card, this.artKey})
    : credential = card.credential;

  @override
  Widget build(BuildContext context) {
    final chip = switch (card.role) {
      ActivityRole.deleted => StatusChip(
        label: context.tr("activity.kind.deleted"),
        tone: YiviTone.danger,
      ),
      _ => null,
    };
    return CardTile(
      art: FlightSpot.maybe(
        artKey,
        CredentialCardArt(
          credential: card.art,
          width: CardTile.miniWidth,
          greyedOut: card.deleted,
        ),
      ),
      title: credential.name,
      subtitle: credential.issuer.name,
      chip: chip,
      bottomPadding: credential.attributes.isEmpty ? YiviSpace.x12 : 0,
      body: [
        if (credential.attributes.isNotEmpty)
          Opacity(
            opacity: card.deleted ? 0.55 : 1,
            child: CardAttributeList(
              credential.attributes,
              credentialId: credential.credentialId,
              namespaced: credential.formats.contains(CredentialFormat.msoMdoc),
              disclosure: card.disclosure,
            ),
          ),
      ],
    );
  }
}

/// What went along in a shared or signed entry, as the share screen lists
/// it: one white card with all values, flat, and under it the cards they
/// came from ("Uit twee kaartjes in je app · Bekijk ›"), which opens them on
/// a page of their own ([ActivityCardsPage]).
class ActivityValues extends StatefulWidget {
  final ActivityEntry entry;

  const ActivityValues({super.key, required this.entry});

  @override
  State<ActivityValues> createState() => _ActivityValuesState();
}

class _ActivityValuesState extends State<ActivityValues> {
  /// Where the cards are drawn, in the pile ("overview") and on their page
  /// ("change"): they fly between the two as on the share screen
  /// ([CardSpots.carry]).
  final _spots = CardSpots();

  /// The cards' page, while it is open.
  Route<void>? _cardsRoute;

  Credential? _artOf(String hash) {
    for (final card in widget.entry.cards) {
      if (card.art.hash == hash) return card.art;
    }
    return null;
  }

  /// The cards at [boxes] on [from] fly to their places on [to] while the
  /// pages slide.
  void _carry(
    Map<String, Rect> boxes, {
    required String from,
    required String to,
  }) => _spots.carry(
    context,
    from: boxes,
    page: to,
    fromPage: from,
    settled: true,
    art: _artOf,
  );

  /// "Bekijk": the cards' page slides in, the cards flying from the pile to
  /// their places on it.
  void _open() {
    if (_cardsRoute?.isActive ?? false) return;
    final boxes = _spots.boxes(context, "overview");
    final route = MaterialPageRoute<void>(
      builder: (_) =>
          ActivityCardsPage(entry: widget.entry, spots: _spots, onBack: _close),
    );
    _cardsRoute = route;
    Navigator.of(context).push(route).whenComplete(() {
      if (_cardsRoute == route) _cardsRoute = null;
    });
    _carry(boxes, from: "overview", to: "change");
  }

  /// Back on the cards' page: it goes and its cards fly back into the
  /// pile. A swipe takes the page away under the finger, its cards with it.
  void _close() {
    final route = _cardsRoute;
    if (route == null || !route.isCurrent) return;
    final boxes = _spots.boxes(context, "change");
    route.navigator?.pop();
    _carry(boxes, from: "change", to: "overview");
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final cards = entry.cards;
    final n = cards.length;
    // A card drawn twice in the pile has one place.
    final drawn = <String>{};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DisclosureValueCard(
          key: const Key("activity_values"),
          children: [
            Padding(
              // As the share screen's block; its rows keep their own room.
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, card) in cards.indexed) ...[
                    // A line where another card's values start.
                    if (i > 0 && !_sameCard(cards[i - 1], card))
                      const CardValuesLine(),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: DisclosureValueList.logged(
                        card: card.credential,
                        requestor: entry.party.name,
                        foldable: true,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        CardPileRow(
          tapKey: const Key("activity_pile"),
          actionKey: const Key("activity_view_cards"),
          cards: [for (final c in cards) c.art],
          keyOf: (hash) => _spots.firstOf("overview", hash, drawn),
          text: n == 1
              ? context.tr("share.overview.from_one")
              : context.tr("share.overview.from_many", {
                  "count": countWord(context, n),
                }),
          action: context.tr("share.overview.view"),
          onTap: _open,
        ),
      ],
    );
  }
}

/// Whether [a] and [b] are the same card of a log entry (one card can be
/// listed twice); a log without the card's hash tells cards apart.
bool _sameCard(ActivityEntryCard a, ActivityEntryCard b) =>
    a.credential.hash.isNotEmpty && a.credential.hash == b.credential.hash;

/// The cards a shared or signed entry's values came from, each with the
/// values that came from it. Only to look at: a card here does not open
/// (its details lead back to this activity).
///
/// With [spots] the cards' art are places cards fly to and from (the pile
/// on the entry's details); [onBack] is the back button then, so they fly
/// back.
class ActivityCardsPage extends StatelessWidget {
  final ActivityEntry entry;
  final CardSpots? spots;
  final VoidCallback? onBack;

  const ActivityCardsPage({
    super.key,
    required this.entry,
    this.spots,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final padding = MediaQuery.paddingOf(context);
    final cards = entry.cards;
    final drawn = <String>{};
    return Scaffold(
      key: const Key("activity_cards_page"),
      extendBodyBehindAppBar: true,
      backgroundColor: palette.background,
      appBar: YiviAppBar(
        titleString: context.tr(
          cards.length == 1
              ? "activity.cards.title_one"
              : "activity.cards.title_many",
        ),
        leading: YiviBackButton(onTap: onBack),
      ),
      body: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          YiviSpace.x16,
          padding.top + YiviAppBar.contentTop,
          YiviSpace.x16,
          padding.bottom + 32,
        ),
        children: [
          CentredMaxWidth(
            maxWidth: 460,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: YiviSpace.x8,
              children: [
                Padding(
                  padding: const EdgeInsets.all(YiviSpace.x8),
                  child: Text(
                    context.tr(
                      entry.kind == ActivityKind.signed
                          ? "activity.cards.lead_signed"
                          : "activity.cards.lead_shared",
                      {"party": entry.party.name},
                    ),
                    style: palette
                        .body(14)
                        .copyWith(
                          height: 20 / 14,
                          color: palette.secondaryText,
                        ),
                  ),
                ),
                for (final card in cards)
                  ActivityCredentialTile(
                    card: card,
                    artKey: spots?.firstOf("change", card.art.hash, drawn),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The line under a deletion's cards: it is final.
class ActivityFootnote extends StatelessWidget {
  const ActivityFootnote({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    // In line with the text in the cards above it.
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ListRow.side,
        YiviSpace.x16,
        ListRow.side,
        0,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: YiviSpace.x8,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: YiviSpace.x2),
            child: Icon(
              Icons.delete_outline_rounded,
              size: 16,
              color: palette.secondaryText,
            ),
          ),
          Expanded(
            child: Text(
              context.tr("activity.note.deleted"),
              style: palette
                  .body(13)
                  .copyWith(height: 19 / 13, color: palette.secondaryText),
            ),
          ),
        ],
      ),
    );
  }
}

/// Everything about a log entry, top to bottom: the hero header from edge
/// to edge, then (16 in, at most [maxWidth] wide) for a shared or signed
/// entry the message and the values that went along, for others the cards
/// per section; then "Hulp nodig?".
class ActivityDetailBody extends StatelessWidget {
  final ActivityEntry entry;

  /// The room above the hero's pile (it runs up under the bar).
  final double top;

  /// On the header's party name ([ActivityHeroHeader.nameKey]).
  final Key? nameKey;

  /// The compact bar as the only header, instead of the hero: in the low
  /// detail pane of a phone held sideways.
  final bool compactHeader;

  final double maxWidth;

  const ActivityDetailBody({
    super.key,
    required this.entry,
    required this.top,
    this.nameKey,
    this.compactHeader = false,
    this.maxWidth = 460,
  });

  @override
  Widget build(BuildContext context) {
    final sections = entry.sections;
    final kind = entry.kind;
    final flat = kind == ActivityKind.shared || kind == ActivityKind.signed;
    final message = entry.message ?? "";
    final heroTag = ("activity_party_logo", entry.key);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compactHeader)
          Padding(
            padding: EdgeInsets.fromLTRB(YiviSpace.x16, top, YiviSpace.x16, 0),
            child: ActivityCompactBar(
              key: const Key("activity_detail_compact_header"),
              entry: entry,
            ),
          )
        else
          ActivityHeroHeader(
            entry: entry,
            top: top,
            nameKey: nameKey,
            logoHeroTag: heroTag,
            onParty: activityPartyOpener(context, entry, logoHeroTag: heroTag),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
          child: CentredMaxWidth(
            maxWidth: maxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (kind == ActivityKind.signed && message.isNotEmpty) ...[
                  SectionHeader(
                    context.tr("share.message_label"),
                    top: YiviSpace.x16,
                  ),
                  SignedMessage(
                    key: const Key("activity_message"),
                    message: message,
                  ),
                ],
                if (sections.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: YiviSpace.x24),
                    // Nothing was disclosed: one card that says so.
                    child: SurfaceCard(
                      key: const Key("activity_no_data"),
                      padding: const EdgeInsets.all(YiviSpace.x16),
                      child: Center(
                        child: TranslatedText(
                          "credential.no_data",
                          style: YiviPalette.of(context).paragraph,
                        ),
                      ),
                    ),
                  )
                else if (flat) ...[
                  SectionHeader(
                    kind == ActivityKind.signed
                        ? context.tr("activity.values.signed")
                        : context.tr("activity.values.shared", {
                            "party": entry.party.name,
                          }),
                    top: message.isEmpty ? YiviSpace.x16 : YiviSpace.x32,
                  ),
                  ActivityValues(entry: entry),
                ] else
                  for (final section in sections) ...[
                    if (sections.length > 1)
                      ActivitySectionLabel(role: section.role)
                    else
                      const SizedBox(height: YiviSpace.x24),
                    for (final (i, card) in section.cards.indexed) ...[
                      if (i > 0) const SizedBox(height: YiviSpace.x12),
                      ActivityCredentialTile(card: card),
                    ],
                  ],
                if (kind == ActivityKind.deleted) const ActivityFootnote(),
                ActivityNeedHelp(log: entry.log),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

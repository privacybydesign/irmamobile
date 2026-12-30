import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/requestor_trust.dart";
import "../../../theme/yivi_palette.dart";
import "../../../util/i18n.dart";
import "../../../widgets/flight/flight.dart";
import "../../../widgets/surfaces/corner_badge.dart";
import "../../../widgets/surfaces/party_avatar.dart";
import "../../../widgets/surfaces/party_row.dart";
import "../../../widgets/surfaces/row_highlight.dart";
import "../../../widgets/surfaces/surface_card.dart";

/// The colours and words of a [RequestorTrust] tier, in one place: the badge
/// on the logo, the line under the name, and the party's page.
class RequestorTrustStyle {
  final RequestorTrust trust;

  /// Fill of the badge on the logo; null for no badge (unevaluated).
  final Color? badge;

  /// The one-line label under the name; null for none (unevaluated).
  final String? label;

  const RequestorTrustStyle._({
    required this.trust,
    required this.badge,
    required this.label,
  });

  /// The colour of [label] as text: in dark mode the badge's green is too
  /// dark for it.
  Color labelInk(YiviPalette palette) => trust == RequestorTrust.yivi
      ? palette.successTextInk
      : badge ?? palette.secondaryText;

  factory RequestorTrustStyle.of(BuildContext context, TrustedParty party) {
    final palette = YiviPalette.of(context);
    final trust = requestorTrustOf(party);
    return switch (trust) {
      RequestorTrust.yivi => RequestorTrustStyle._(
        trust: trust,
        badge: palette.successInk,
        label: context.tr("share.trust.pill.yivi"),
      ),
      RequestorTrust.elsewhere => RequestorTrustStyle._(
        trust: trust,
        badge: palette.link,
        label: switch (elsewhereSourceOf(party)) {
          ElsewhereSource.euTrustedList => context.tr("share.trust.pill.eu"),
          ElsewhereSource.namedAnchor => context.tr("share.trust.pill.anchor", {
            "anchor": party.trustAnchor!,
          }),
          ElsewhereSource.unspecified => context.tr(
            "share.trust.pill.confirmed",
          ),
        },
      ),
      RequestorTrust.unknown => RequestorTrustStyle._(
        trust: trust,
        badge: palette.dangerFill,
        label: context.tr("share.trust.pill.unknown"),
      ),
      RequestorTrust.unevaluated => RequestorTrustStyle._(
        trust: trust,
        badge: null,
        label: null,
      ),
    };
  }
}

/// The round badge on a requestor's logo: a check when someone vouches, a
/// cross when nobody does, nothing when it was not evaluated.
class RequestorTrustBadge extends StatelessWidget {
  final RequestorTrustStyle style;
  final double size;

  /// The ring around it: the colour of what it sits on; the card's colour
  /// when null.
  final Color? ring;

  /// The ring's width; a tenth of [size] when null.
  final double? ringWidth;

  const RequestorTrustBadge({
    super.key,
    required this.style,
    required this.size,
    this.ring,
    this.ringWidth,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final fill = style.badge;
    if (fill == null) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: CornerBadge(
        icon: style.trust.vouched ? Icons.check_rounded : Icons.close_rounded,
        fill: fill,
        size: size,
        iconSize: size * 0.55,
        ring: ring ?? palette.surface,
        ringWidth: ringWidth ?? size / 10,
      ),
    );
  }
}

/// The hero tag of [requestor]'s logo ([RequestorLogo.heroTag]).
Object requestorLogoHeroTag(TrustedParty requestor) =>
    ("requestor_logo", requestor.id, requestor.name);

/// A party's logo (with what is on it) as a hero with [tag] into the
/// party's page and back, also back when that page is swiped or dragged
/// away. In flight it is drawn on no material of its own. Without a tag
/// just [child].
class LogoHero extends StatelessWidget {
  final Object? tag;
  final Widget child;

  const LogoHero({super.key, required this.tag, required this.child});

  @override
  Widget build(BuildContext context) {
    final tag = this.tag;
    if (tag == null) return child;
    return Hero(
      tag: tag,
      transitionOnUserGestures: true,
      flightShuttleBuilder: (_, _, _, _, to) => Material(
        type: MaterialType.transparency,
        child: (to.widget as Hero).child,
      ),
      child: child,
    );
  }
}

/// A requestor's logo with its trust badge on the corner, at [size]. It is
/// drawn at one size and scaled, so the badge keeps its place at any size
/// and the logo can fly between a card (44 pt) or the header (96 pt) and
/// the party's page (88 pt) as one hero ([heroTag]), or into the done screen
/// ([flightKey], see [Flight]).
class RequestorLogo extends StatelessWidget {
  final TrustedParty requestor;
  final RequestorTrustStyle style;
  final double size;

  /// The trust badge on the corner.
  final bool showBadge;

  /// Where it flies from or to ([FlightSpot]).
  final GlobalKey? flightKey;

  /// The tag of a hero between a card and the party's page; also back into
  /// the card as a swipe takes the page back by hand. Usually
  /// [requestorLogoHeroTag]; one of its own where the same party can be on
  /// screen twice.
  final Object? heroTag;

  /// The badge as on the party's page: 32 on a logo of 88, 4 past its
  /// corner, in a 3 pt ring of this colour (the page's). Null for the card's
  /// badge.
  final Color? badgeRing;

  /// In the trust badge's place: which way the data goes (the party hero,
  /// 32 on a logo of 96, 7 past its corner, in a 3 pt ring of [badgeRing]).
  final ({IconData icon, Color fill})? mark;

  const RequestorLogo({
    super.key,
    required this.requestor,
    required this.style,
    required this.size,
    this.showBadge = true,
    this.flightKey,
    this.heroTag,
    this.badgeRing,
    this.mark,
  });

  static const double _drawn = 84;

  @override
  Widget build(BuildContext context) {
    final logo = ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: FittedBox(
          child: SizedBox.square(
            dimension: _drawn,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                requestorAvatar(requestor, size: _drawn),
                if (showBadge)
                  if (mark case final mark?)
                    // As drawn on a logo of 96: 32, 7 past its corner.
                    Positioned(
                      right: -7 * _drawn / 96,
                      bottom: -7 * _drawn / 96,
                      child: CornerBadge(
                        icon: mark.icon,
                        fill: mark.fill,
                        size: 32 * _drawn / 96,
                        iconSize: 18 * _drawn / 96,
                        ring: badgeRing,
                        ringWidth: 3 * _drawn / 96,
                      ),
                    )
                  else if (badgeRing case final ring?)
                    Positioned(
                      right: -4 * _drawn / 88,
                      bottom: -4 * _drawn / 88,
                      child: RequestorTrustBadge(
                        style: style,
                        size: 32 * _drawn / 88,
                        ring: ring,
                        ringWidth: 3 * _drawn / 88,
                      ),
                    )
                  else
                    Positioned(
                      right: -8,
                      bottom: -8,
                      child: RequestorTrustBadge(style: style, size: 36),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
    final key = flightKey;
    if (heroTag case final tag?) {
      final flies = LogoHero(tag: tag, child: logo);
      // Still found by [flightKey], for the flight into the done screen.
      return key == null ? flies : KeyedSubtree(key: key, child: flies);
    }
    return FlightSpot.maybe(key, logo);
  }
}

/// [requestor]'s logo, or its initial on a coloured disc when it has none
/// (not the pale grey placeholder: this is the subject of the screen).
Widget requestorAvatar(TrustedParty requestor, {required double size}) =>
    PartyAvatar(
      name: requestor.name,
      image: requestor.image,
      imagePath: requestor.imagePath,
      size: size,
    );

/// Who gives a card (the add-data details, a card's details): the party
/// as a card of its own.
///
/// A white card around a [PartyRow], the look of every row about a party:
/// the logo (44) with its badge (a green check when Yivi knows the party,
/// blue when someone else vouches, a red cross when nobody does), the
/// name, one line saying who vouches in the badge's colour ("Known to
/// Yivi", "Not known by Yivi"), and a grey chevron at the end. The whole
/// card is one button: it opens the party's page ([onInfo]). An
/// unevaluated party gets no badge, no line, no chevron and no tap.
class RequestorCard extends StatelessWidget {
  final TrustedParty requestor;

  /// Opens the party's page.
  final VoidCallback? onInfo;

  /// Where the logo is: it flies from there into the done screen.
  final GlobalKey? logoKey;

  /// The logo is a hero into the party's page ([RequestorLogo.heroTag]).
  final Object? logoHeroTag;

  /// The party's page is open beside it (a home tab's column stack): the
  /// row is tinted, as a picked row of a list.
  final bool selected;

  /// The row's least height ([PartyRow.minHeight]).
  final double minHeight;

  const RequestorCard({
    super.key,
    required this.requestor,
    this.onInfo,
    this.logoKey,
    this.logoHeroTag,
    this.selected = false,
    this.minHeight = 0,
  });

  @override
  Widget build(BuildContext context) {
    final style = RequestorTrustStyle.of(context, requestor);
    final label = style.label;
    final tap = style.trust == RequestorTrust.unevaluated ? null : onInfo;
    final card = _card(context, style, label, onTap: tap);
    final status = label ?? "";
    if (tap == null) {
      return Semantics(
        container: true,
        label: [requestor.name, status].where((s) => s.isNotEmpty).join(", "),
        excludeSemantics: true,
        child: card,
      );
    }
    return Semantics(
      button: true,
      label: context.tr("share.trust.card_semantics", {
        "name": requestor.name,
        "status": status,
      }),
      excludeSemantics: true,
      container: true,
      onTap: tap,
      child: card,
    );
  }

  Widget _card(
    BuildContext context,
    RequestorTrustStyle style,
    String? label, {
    required VoidCallback? onTap,
  }) {
    final palette = YiviPalette.of(context);
    final chevron = onTap != null;
    // A row on a card of its own: pressed, it turns grey as a row of a
    // list, within the card's corners.
    final row = PartyRow(
      lead: RequestorLogo(
        requestor: requestor,
        style: style,
        size: PartyRow.logoSize,
        flightKey: logoKey,
        heroTag: logoHeroTag,
      ),
      title: requestor.name,
      titleKey: const Key("session_requestor_name"),
      // The page is about them: the whole name.
      titleMaxLines: 2,
      second: label == null
          ? null
          : Text(
              label,
              key: const Key("session_requestor_trust"),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: PartyRow.secondStyle(
                palette,
                color: style.labelInk(palette),
              ),
            ),
      chevron: chevron,
      chevronKey: const Key("session_requestor_chevron"),
      minHeight: minHeight,
    );
    final ground = selected ? ColoredBox(color: palette.tint, child: row) : row;
    return SurfaceCard(
      key: const Key("session_requestor_header"),
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? ground
          : RowPress(
              key: const Key("session_requestor_info"),
              onTap: onTap,
              child: ground,
            ),
    );
  }
}

/// A red wash behind the top of a page about a party nobody vouches for,
/// [height] down (the wash itself has [washKey]). With [fill] the page
/// fills the wash's stack; without, the stack takes the page's own size
/// (a sheet page, whose height follows its content).
class TrustWash extends StatelessWidget {
  final bool on;
  final Key washKey;
  final double height;
  final bool fill;
  final Widget child;

  const TrustWash({
    super.key,
    required this.on,
    required this.washKey,
    this.height = 460,
    this.fill = false,
    required this.child,
  });

  /// The wash's [height] behind a sideways layout.
  static const double sidewaysHeight = 300;

  @override
  Widget build(BuildContext context) {
    if (!on) return child;
    final palette = YiviPalette.of(context);
    return Stack(
      children: [
        Positioned(
          key: washKey,
          left: 0,
          right: 0,
          top: 0,
          height: height,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    palette.errorSurface,
                    palette.errorSurface.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (fill) Positioned.fill(child: child) else child,
      ],
    );
  }
}

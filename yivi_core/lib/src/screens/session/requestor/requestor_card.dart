import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/requestor_trust.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../../widgets/bars/compact_bar.dart";
import "../../../widgets/buttons/press_scale.dart";
import "../../../widgets/flight/flight.dart";
import "../../../widgets/surfaces/corner_badge.dart";
import "../../../widgets/surfaces/party_avatar.dart";
import "../../../widgets/surfaces/surface_card.dart";

/// The colours and words of a [RequestorTrust] tier, in one place: the badge
/// on the logo, the pill under the name, and the party's page.
class RequestorTrustStyle {
  final RequestorTrust trust;

  /// Fill of the badge on the logo; null for no badge (unevaluated).
  final Color? badge;
  final Color pillFill;
  final Color pillInk;

  /// The one-line label under the name; null for none (unevaluated).
  final String? label;

  const RequestorTrustStyle._({
    required this.trust,
    required this.badge,
    required this.pillFill,
    required this.pillInk,
    required this.label,
  });

  factory RequestorTrustStyle.of(BuildContext context, TrustedParty party) {
    final palette = YiviPalette.of(context);
    final trust = requestorTrustOf(party);
    return switch (trust) {
      RequestorTrust.yivi => RequestorTrustStyle._(
        trust: trust,
        badge: palette.successText,
        pillFill: palette.successSurface,
        pillInk: palette.successText,
        label: context.tr("share.trust.pill.yivi"),
      ),
      RequestorTrust.elsewhere => RequestorTrustStyle._(
        trust: trust,
        badge: palette.link,
        pillFill: palette.infoSurface,
        pillInk: palette.noteText,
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
        pillFill: palette.errorSurface,
        pillInk: palette.errorText,
        label: context.tr("share.trust.pill.unknown"),
      ),
      RequestorTrust.unevaluated => RequestorTrustStyle._(
        trust: trust,
        badge: null,
        pillFill: palette.surface,
        pillInk: palette.secondaryText,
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
    this.size = 26,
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

/// A requestor's logo with its trust badge on the corner, at [size]. It is
/// drawn at one size and scaled, so the badge keeps its place at any size
/// and the logo can fly between the card (52 pt) and the party's page (84 pt)
/// as one hero ([heroTag]), or into the done screen ([flightKey], see
/// [Flight]).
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

  const RequestorLogo({
    super.key,
    required this.requestor,
    required this.style,
    required this.size,
    this.showBadge = true,
    this.flightKey,
    this.heroTag,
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
      final flies = Hero(
        tag: tag,
        // Also back into the card when the sheet is dragged closed.
        transitionOnUserGestures: true,
        flightShuttleBuilder: (_, _, _, _, to) => Material(
          type: MaterialType.transparency,
          child: (to.widget as Hero).child,
        ),
        child: logo,
      );
      // Still found by [flightKey], for the flight into the done screen.
      return key == null ? flies : KeyedSubtree(key: key, child: flies);
    }
    return FlightSpot.maybe(key, logo);
  }
}

/// [requestor]'s logo, or its initial on a coloured disc when it has none
/// (not the pale grey placeholder: this is the subject of the screen).
Widget requestorAvatar(TrustedParty requestor, {double size = 46}) =>
    PartyAvatar(
      name: requestor.name,
      image: requestor.image,
      imagePath: requestor.imagePath,
      size: size,
    );

/// Who is asking (the share screen, [RequestorCard.compact]) or who gives a
/// card (the question page of adding one), and the pairing screen: the party
/// as the subject of the page.
///
/// The compact form: a white card with the logo (52) and its badge (a green
/// check when Yivi knows the party, blue when someone else vouches, a red
/// cross when nobody does), the name, one line saying who vouches in the
/// badge's colour ("Registered with Yivi", "Not known to Yivi"), and a grey
/// chevron at the right end. The whole card is one button: it opens the
/// party's page ([onInfo]). An unevaluated party gets no badge, no line, no
/// chevron and no tap.
///
/// The centred form (pairing): the logo, the name and the pill, with the
/// chevron after the pill; the whole card is the button too.
class RequestorCard extends StatelessWidget {
  final TrustedParty requestor;

  /// Opens the party's page.
  final VoidCallback? onInfo;

  /// Where the logo is: it flies from there into the done screen.
  final GlobalKey? logoKey;

  /// The logo is a hero into the party's page ([RequestorLogo.heroTag]).
  final Object? logoHeroTag;

  /// The share screen's form, under its title and in the landscape panel:
  /// the logo (52) beside the name and who vouches, with the chevron, all
  /// aligned to the left like the title. Without it the centred form of the
  /// pairing screen.
  final bool compact;

  /// The share overview's tile above its button: the compact form with one
  /// running sentence instead of the name and who vouches ("**{name}** mag
  /// deze gegevens vragen.", or in red "Deze partij is niet bekend bij
  /// Yivi."). The badge on the logo says who vouches.
  final bool sentence;

  const RequestorCard({
    super.key,
    required this.requestor,
    this.onInfo,
    this.logoHeroTag,
  }) : compact = false,
       sentence = false,
       logoKey = null;

  const RequestorCard.compact({
    super.key,
    required this.requestor,
    this.onInfo,
    this.logoKey,
    this.logoHeroTag,
  }) : compact = true,
       sentence = false;

  const RequestorCard.sentence({
    super.key,
    required this.requestor,
    this.onInfo,
    this.logoKey,
    this.logoHeroTag,
  }) : compact = true,
       sentence = true;

  /// The tile's sentence ([RequestorCard.sentence]) as spans: the name,
  /// where the language puts it, in bold.
  static TextSpan sentenceOf(
    BuildContext context,
    TrustedParty requestor,
    TextStyle style,
  ) {
    final palette = YiviPalette.of(context);
    if (requestorTrustOf(requestor).risky) {
      return TextSpan(
        text: context.tr("share.trust.tile.unknown"),
        style: style.copyWith(
          color: palette.errorText,
          fontWeight: FontWeight.w600,
        ),
      );
    }
    const slot = "\u0000";
    final parts = context
        .tr("share.trust.tile.may_ask", {"requestor": slot})
        .split(slot);
    return TextSpan(
      style: style,
      children: [
        for (final (i, part) in parts.indexed) ...[
          if (i > 0)
            TextSpan(
              text: requestor.name,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          if (part.isNotEmpty) TextSpan(text: part),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = RequestorTrustStyle.of(context, requestor);
    final label = style.label;
    final tap = style.trust == RequestorTrust.unevaluated ? null : onInfo;
    final card = sentence
        ? _sentence(context, style, chevron: tap != null)
        : compact
        ? _compact(context, style, label, chevron: tap != null)
        : _centred(context, style, label, chevron: tap != null);
    final status = label ?? "";
    final said = sentence
        ? sentenceOf(context, requestor, const TextStyle()).toPlainText()
        : null;
    if (tap == null) {
      return Semantics(
        container: true,
        label:
            said ??
            [requestor.name, status].where((s) => s.isNotEmpty).join(", "),
        excludeSemantics: true,
        child: card,
      );
    }
    return Semantics(
      button: true,
      label:
          said ??
          context.tr("share.trust.card_semantics", {
            "name": requestor.name,
            "status": status,
          }),
      hint: said == null ? null : context.tr("share.trust.tile.hint"),
      excludeSemantics: true,
      child: PressScale(
        scale: PressScale.card,
        child: GestureDetector(
          key: const Key("session_requestor_info"),
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          child: card,
        ),
      ),
    );
  }

  Widget _centred(
    BuildContext context,
    RequestorTrustStyle style,
    String? label, {
    required bool chevron,
  }) {
    final palette = YiviPalette.of(context);
    final pillRow = label == null
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            spacing: YiviSpace.x4,
            children: [
              Flexible(
                child: RequestorTrustPill(
                  key: const Key("session_requestor_trust"),
                  style: style,
                  label: label,
                ),
              ),
              if (chevron) const RequestorChevron(),
            ],
          );
    return DecoratedBox(
      key: const Key("session_requestor_header"),
      decoration: SurfaceCard.decoration(context),
      child: Padding(
        padding: const EdgeInsets.all(YiviSpace.x16),
        child: Column(
          children: [
            RequestorLogo(
              requestor: requestor,
              style: style,
              size: 64,
              // The check of a vouched party is in the pill, once.
              showBadge: !style.trust.vouched,
              heroTag: logoHeroTag,
            ),
            const SizedBox(height: YiviSpace.x12),
            Text(
              requestor.name,
              key: const Key("session_requestor_name"),
              textAlign: TextAlign.center,
              style: palette.titleCompact.copyWith(color: palette.text),
            ),
            if (pillRow != null) ...[
              const SizedBox(height: YiviSpace.x8),
              pillRow,
            ],
          ],
        ),
      ),
    );
  }

  Widget _compact(
    BuildContext context,
    RequestorTrustStyle style,
    String? label, {
    required bool chevron,
  }) {
    final palette = YiviPalette.of(context);
    final ink = style.badge ?? palette.secondaryText;
    return DecoratedBox(
      key: const Key("session_requestor_header"),
      decoration: SurfaceCard.decoration(context),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          YiviSpace.x16,
          YiviSpace.x12,
          chevron ? YiviSpace.x8 : YiviSpace.x12,
          YiviSpace.x12,
        ),
        child: Row(
          spacing: YiviSpace.x12,
          children: [
            RequestorLogo(
              requestor: requestor,
              style: style,
              size: 52,
              flightKey: logoKey,
              heroTag: logoHeroTag,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    requestor.name,
                    key: const Key("session_requestor_name"),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: palette
                        .display(17, weight: FontWeight.w700)
                        .copyWith(height: 22 / 17, color: palette.text),
                  ),
                  if (label != null)
                    Padding(
                      padding: const EdgeInsets.only(top: YiviSpace.x4),
                      child: Text(
                        label,
                        key: const Key("session_requestor_trust"),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: palette
                            .body(14, weight: FontWeight.w600)
                            .copyWith(height: 19 / 14, color: ink),
                      ),
                    ),
                ],
              ),
            ),
            if (chevron) const RequestorChevron(),
          ],
        ),
      ),
    );
  }

  Widget _sentence(
    BuildContext context,
    RequestorTrustStyle style, {
    required bool chevron,
  }) {
    final palette = YiviPalette.of(context);
    return DecoratedBox(
      key: const Key("session_requestor_header"),
      decoration: SurfaceCard.decoration(context),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          YiviSpace.x16,
          YiviSpace.x12,
          chevron ? YiviSpace.x8 : YiviSpace.x12,
          YiviSpace.x12,
        ),
        child: Row(
          spacing: YiviSpace.x12,
          children: [
            RequestorLogo(
              requestor: requestor,
              style: style,
              size: 52,
              flightKey: logoKey,
              heroTag: logoHeroTag,
            ),
            Expanded(
              child: Text.rich(
                key: const Key("session_requestor_sentence"),
                RequestorCard.sentenceOf(
                  context,
                  requestor,
                  palette
                      .body(15.5)
                      .copyWith(height: 21 / 15.5, color: palette.text),
                ),
              ),
            ),
            if (chevron) const RequestorChevron(),
          ],
        ),
      ),
    );
  }
}

/// The grey chevron at the end of a party's card: the card opens the
/// party's page. Grey for every party, also one nobody vouches for.
class RequestorChevron extends StatelessWidget {
  const RequestorChevron({super.key});

  @override
  Widget build(BuildContext context) => Icon(
    Icons.chevron_right,
    key: const Key("session_requestor_chevron"),
    color: YiviPalette.of(context).faint,
  );
}

/// [RequestorCard] in one line, for the glass bar once the card has
/// scrolled away, as on the activity and credential detail pages: the logo
/// with a small check (vouched) or red ! (nobody vouches), the name, and
/// [subtitle] ("is asking for your data"). With [onInfo] the logo and name
/// are one button, 44 high, that opens the party's page; no icon.
class RequestorCompactBar extends StatelessWidget {
  final TrustedParty requestor;
  final String subtitle;
  final double opacity;

  /// Where the logo is, for a flight from it.
  final GlobalKey? logoKey;

  /// Opens the party's page; the bar is not a button when null.
  final VoidCallback? onInfo;

  const RequestorCompactBar({
    super.key,
    required this.requestor,
    required this.subtitle,
    this.opacity = 1,
    this.logoKey,
    this.onInfo,
  });

  @override
  Widget build(BuildContext context) {
    final style = RequestorTrustStyle.of(context, requestor);
    final bar = CompactBar(
      key: const Key("requestor_compact_bar"),
      opacity: opacity,
      leading: ExcludeSemantics(
        child: SizedBox.square(
          dimension: 32,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              KeyedSubtree(
                key: logoKey,
                child: requestorAvatar(requestor, size: 32),
              ),
              Positioned(
                right: -3,
                bottom: -3,
                child: RequestorTrustBadge(
                  key: const Key("requestor_compact_badge"),
                  style: style,
                  size: 15,
                ),
              ),
            ],
          ),
        ),
      ),
      title: requestor.name,
      subtitle: TextSpan(text: subtitle),
    );
    final tap = style.trust == RequestorTrust.unevaluated ? null : onInfo;
    if (tap == null) return bar;
    return Semantics(
      button: true,
      label: context.tr("share.trust.card_semantics", {
        "name": requestor.name,
        "status": style.label ?? "",
      }),
      excludeSemantics: true,
      child: PressScale(
        child: GestureDetector(
          key: const Key("requestor_compact_info"),
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          child: bar,
        ),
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

/// The one-line pill under the name. A label too long for the line ends in
/// "…": the party's page spells it out.
class RequestorTrustPill extends StatelessWidget {
  final RequestorTrustStyle style;
  final String label;

  const RequestorTrustPill({
    super.key,
    required this.style,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Container(
      height: 26,
      padding: const EdgeInsetsDirectional.fromSTEB(6, 0, 10, 0),
      decoration: ShapeDecoration(
        color: style.pillFill,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(
            style.trust.vouched
                ? Icons.check_circle_rounded
                : Icons.warning_rounded,
            size: 16,
            color: style.badge ?? style.pillInk,
          ),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: palette
                  .body(12, weight: FontWeight.w700)
                  .copyWith(color: style.pillInk),
            ),
          ),
        ],
      ),
    );
  }
}

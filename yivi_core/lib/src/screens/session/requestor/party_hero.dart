import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/requestor_trust.dart";
import "../../../theme/yivi_palette.dart";
import "../../../util/i18n.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/buttons/press_scale.dart";
import "../../../widgets/text/balanced_text.dart";
import "../../activity/activity_entry.dart";
import "requestor_card.dart";

/// Which way the data goes between you and the party of a [PartyHero]: the
/// badge on its logo.
enum PartyDirection {
  /// You give: a blue arrow up.
  give,

  /// You receive: a green arrow down.
  receive,

  /// Nothing moves yet: no badge.
  none;

  /// The badge, as the activity list draws what happened.
  ({IconData icon, Color fill})? get mark => switch (this) {
    give => (icon: ActivityKind.shared.icon, fill: ActivityKind.shared.badge),
    receive => (
      icon: ActivityKind.received.icon,
      fill: ActivityKind.received.badge,
    ),
    none => null,
  };
}

/// The other party as the subject of a page, at its top: centred, the
/// party's logo (96) with which way the data goes on its corner
/// ([direction]), a grey sentence that says what happens ([sentence]:
/// "Gegevens delen met"), the party's name as the page's heading, and one
/// line that says whether the party is known and opens its page ([onInfo];
/// the logo opens it too). Under that at most one sentence ([lead]).
///
/// [picture] takes the logo's place (the cards you get, with the party's
/// logo on their corner).
///
/// The name is never cut off: a long one takes more lines, balanced over
/// them. For a party nobody vouches for only the line turns red; the
/// page's wash and the button say the rest.
class PartyHero extends StatelessWidget {
  final TrustedParty requestor;
  final String sentence;
  final PartyDirection direction;
  final String? lead;

  /// In the logo's place.
  final Widget? picture;

  /// What a screen reader hears for the heading, when [sentence] and the
  /// name do not say enough ("{party} asks for data you don't have yet").
  final String? semanticsHeading;

  /// Opens the party's page.
  final VoidCallback onInfo;

  /// The colour the badge's ring takes: what the logo sits on. The page's
  /// colour when null (its wash for a party nobody vouches for).
  final Color? ground;

  /// Where the logo is, for the flight into the done screen.
  final GlobalKey? logoKey;

  /// Where the heading is, for the bar: its title comes once the heading
  /// has gone under the bar ([headerUnderBar]).
  final GlobalKey? headingBoxKey;

  /// The keys of the name's and the lead's [Text], and of the line.
  final Key? headingKey;
  final Key? sentenceKey;
  final Key? lineKey;

  const PartyHero({
    super.key,
    required this.requestor,
    required this.sentence,
    required this.onInfo,
    this.direction = PartyDirection.none,
    this.lead,
    this.picture,
    this.semanticsHeading,
    this.ground,
    this.logoKey,
    this.headingBoxKey,
    this.headingKey,
    this.sentenceKey,
    this.lineKey,
  });

  static const double logoSize = 96;

  /// Where the hero starts on a page that scrolls under the bars
  /// ([BarInsets]): 16 under the row of the bar's buttons (the close
  /// button), so the logo is clear of them.
  static double top(EdgeInsets insets) =>
      insets.top -
      YiviAppBar.toolbarHeight +
      YiviAppBar.buttonTop +
      _barButton +
      16;

  /// The height of the bar's round buttons (the close button).
  static const double _barButton = 44;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final style = RequestorTrustStyle.of(context, requestor);
    final ring =
        ground ??
        (style.trust.risky ? palette.errorSurface : palette.background);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child:
                picture ??
                // The logo opens the party's page too, as the line does.
                Semantics(
                  key: const Key("party_hero_logo"),
                  button: true,
                  label: context.tr("share.party_line.unevaluated"),
                  excludeSemantics: true,
                  child: PressScale(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onInfo,
                      child: RequestorLogo(
                        requestor: requestor,
                        style: style,
                        size: logoSize,
                        mark: direction.mark,
                        showBadge: direction != PartyDirection.none,
                        badgeRing: ring,
                        flightKey: logoKey,
                        heroTag: requestorLogoHeroTag(requestor),
                      ),
                    ),
                  ),
                ),
          ),
          const SizedBox(height: 16),
          PartyHeroText(
            requestor: requestor,
            sentence: sentence,
            lead: lead,
            semanticsHeading: semanticsHeading,
            onInfo: onInfo,
            headingBoxKey: headingBoxKey,
            headingKey: headingKey,
            sentenceKey: sentenceKey,
            lineKey: lineKey,
          ),
        ],
      ),
    );
  }
}

/// The words of a [PartyHero], under its logo or picture: the grey
/// sentence, the party's name, the line that opens its page, and the lead.
class PartyHeroText extends StatelessWidget {
  final TrustedParty requestor;
  final String sentence;
  final String? lead;
  final String? semanticsHeading;
  final VoidCallback? onInfo;
  final GlobalKey? headingBoxKey;
  final Key? headingKey;
  final Key? sentenceKey;
  final Key? lineKey;

  const PartyHeroText({
    super.key,
    required this.requestor,
    required this.sentence,
    required this.onInfo,
    this.lead,
    this.semanticsHeading,
    this.headingBoxKey,
    this.headingKey,
    this.sentenceKey,
    this.lineKey,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final lead = this.lead;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // One heading: what happens and with whom.
        Semantics(
          key: headingBoxKey,
          header: true,
          label: semanticsHeading ?? "$sentence ${requestor.name}",
          excludeSemantics: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BalancedText(
                sentence,
                textKey: const Key("party_hero_sentence"),
                maxScale: 2,
                style: palette
                    .display(15, weight: FontWeight.w600)
                    .copyWith(height: 20 / 15, color: palette.secondaryText),
              ),
              const SizedBox(height: 2),
              BalancedText(
                requestor.name,
                textKey: headingKey,
                // At the largest sizes it stays a heading, in whole words.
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
        Center(
          child: PartyLine(key: lineKey, requestor: requestor, onTap: onInfo),
        ),
        if (lead != null)
          BalancedText(
            lead,
            textKey: sentenceKey,
            style: palette
                .body(16.5)
                .copyWith(height: 23 / 16.5, color: palette.secondaryText),
          ),
      ],
    );
  }
}

/// What the hero's line says about [requestor], in a few words: that it is
/// known, who else vouches for it, that Yivi does not know it, or (not
/// evaluated) only that the line opens its page.
String partyLineOf(BuildContext context, TrustedParty requestor) =>
    switch (requestorTrustOf(requestor)) {
      RequestorTrust.yivi => context.tr("share.party_short.yivi"),
      RequestorTrust.unevaluated => context.tr("share.party_line.unevaluated"),
      _ => RequestorTrustStyle.of(context, requestor).label!,
    };

/// The hero's line: a shield in the trust's colour (a check when someone
/// vouches, a cross when nobody does, none when it was not evaluated), what
/// [partyLineOf] says, and a small chevron after it. One button, labelled
/// by its text, at least 44 pt high. Blue; red for a party nobody vouches
/// for. A long text wraps; it is never cut off.
class PartyLine extends StatelessWidget {
  final TrustedParty requestor;

  /// Opens the party's page; without it the line only says who vouches (no
  /// chevron, no button).
  final VoidCallback? onTap;

  const PartyLine({super.key, required this.requestor, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final style = RequestorTrustStyle.of(context, requestor);
    final text = partyLineOf(context, requestor);
    final ink = style.trust.risky ? palette.errorText : palette.link;
    final shield = style.badge;
    final onTap = this.onTap;
    return Semantics(
      button: onTap != null,
      label: text,
      excludeSemantics: true,
      child: PressScale(
        enabled: onTap != null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              // The shield before the first word and the chevron after the
              // last, also when the text wraps.
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text.rich(
                  TextSpan(
                    children: [
                      if (shield != null)
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(
                            padding: const EdgeInsetsDirectional.only(end: 6),
                            child: CustomPaint(
                              key: const Key("party_line_shield"),
                              size: const Size(16, 18),
                              painter: _Shield(
                                fill: shield,
                                vouched: style.trust.vouched,
                              ),
                            ),
                          ),
                        ),
                      TextSpan(text: text),
                      if (onTap != null)
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(
                            // 1 under the middle, where the eye puts it.
                            padding: const EdgeInsetsDirectional.only(
                              start: 5,
                              top: 2,
                            ),
                            child: CustomPaint(
                              size: const Size(5.5, 9),
                              painter: _Chevron(ink),
                            ),
                          ),
                        ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  style: palette
                      .body(15.5, weight: FontWeight.w600)
                      .copyWith(height: 22 / 15.5, color: ink),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The party in the top bar once its name has scrolled under it: its logo
/// (30) with the badge, its name on one line, ending in "…" when it is too
/// long for the room between the bar's buttons, and under the name, small,
/// whether Yivi knows it ("Bekend bij Yivi"), as the header's line says.
class PartyBarTitle extends StatelessWidget {
  final TrustedParty requestor;

  /// Whether the line under the name says who vouches for the party. Without
  /// it the name sits in the middle, by the logo.
  final bool showTrust;

  const PartyBarTitle({
    super.key,
    required this.requestor,
    this.showTrust = true,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final style = RequestorTrustStyle.of(context, requestor);
    final trust = showTrust ? style.label : null;
    return Row(
      key: const Key("party_bar_title"),
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        RequestorLogo(requestor: requestor, style: style, size: 30),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                requestor.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: palette
                    .display(15, weight: FontWeight.w600)
                    .copyWith(height: 20 / 15, color: palette.text),
              ),
              if (trust != null)
                Text(
                  trust,
                  key: const Key("party_bar_trust"),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: palette
                      .body(12)
                      .copyWith(height: 16 / 12, color: palette.secondaryText),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The line's chevron, drawn as the design draws it: 5.5 by 9, a 1.6
/// stroke.
class _Chevron extends CustomPainter {
  final Color color;
  const _Chevron(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(1, 1)
        ..lineTo(size.width - 1, size.height / 2)
        ..lineTo(1, size.height - 1),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Chevron old) => old.color != color;
}

/// The line's shield, 16 by 18: filled, with a white check ([vouched]) or
/// cross on it.
class _Shield extends CustomPainter {
  final Color fill;
  final bool vouched;
  const _Shield({required this.fill, required this.vouched});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 16, size.height / 18);
    canvas.drawPath(
      Path()
        ..moveTo(8, 0.8)
        ..relativeLineTo(7, 2.6)
        ..relativeLineTo(0, 5.2)
        ..relativeCubicTo(0, 4.2, -2.9, 7.4, -7, 8.6)
        ..relativeCubicTo(-4.1, -1.2, -7, -4.4, -7, -8.6)
        ..lineTo(1, 3.4)
        ..close(),
      Paint()..color = fill,
    );
    final mark = vouched
        ? (Path()
            ..moveTo(4.8, 8.9)
            ..relativeLineTo(2.3, 2.3)
            ..relativeLineTo(4.2, -4.4))
        : (Path()
            ..moveTo(5.4, 6.2)
            ..relativeLineTo(5.2, 5.2)
            ..moveTo(10.6, 6.2)
            ..relativeLineTo(-5.2, 5.2));
    canvas.drawPath(
      mark,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Shield old) => old.fill != fill || old.vouched != vouched;
}

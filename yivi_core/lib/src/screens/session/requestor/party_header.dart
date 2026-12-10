import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/requestor_trust.dart";
import "../../../theme/yivi_palette.dart";
import "../../../util/i18n.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/buttons/press_scale.dart";
import "../../../widgets/text/balanced_text.dart";
import "requestor_card.dart";

/// Who asks, at the top of the add step and the overview of a request:
/// centred, the party's logo (64) with its trust badge, one heading that
/// names the party ([heading]), one blue line that says whether the party
/// is known and opens its page ([onInfo], see [partyLineOf]; the logo opens
/// it too), and at most
/// one sentence ([sentence]).
///
/// The heading is never cut off: a long name takes more lines, balanced
/// over them. Nothing in it turns red for a party nobody vouches for: the
/// page's wash, the cross on the logo and the button say that.
class PartyHeader extends StatelessWidget {
  final TrustedParty requestor;
  final String heading;
  final String? sentence;

  /// Opens the party's page.
  final VoidCallback onInfo;

  /// Where the logo is, for the flight into the done screen.
  final GlobalKey? logoKey;

  /// Where the heading is, for the bar: its title comes once the heading
  /// has gone under the bar ([headerUnderBar]).
  final GlobalKey? headingBoxKey;

  /// The keys of the heading's and the sentence's [Text], and of the line.
  final Key? headingKey;
  final Key? sentenceKey;
  final Key? lineKey;

  const PartyHeader({
    super.key,
    required this.requestor,
    required this.heading,
    required this.onInfo,
    this.sentence,
    this.logoKey,
    this.headingBoxKey,
    this.headingKey,
    this.sentenceKey,
    this.lineKey,
  });

  /// Where the header starts on a page that scrolls under the bars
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
    final sentence = this.sentence;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The logo opens the party's page too, as the line does.
          Center(
            child: Semantics(
              key: const Key("party_header_logo"),
              button: true,
              label: context.tr("share.party_line.unevaluated"),
              excludeSemantics: true,
              child: PressScale(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onInfo,
                  child: RequestorLogo(
                    requestor: requestor,
                    style: RequestorTrustStyle.of(context, requestor),
                    size: 64,
                    flightKey: logoKey,
                    heroTag: requestorLogoHeroTag(requestor),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            key: headingBoxKey,
            header: true,
            child: BalancedText(
              heading,
              textKey: headingKey,
              // At the largest sizes it stays a heading, in whole words.
              maxScale: 2,
              keepWords: true,
              style: palette
                  .display(26, weight: FontWeight.w700)
                  .copyWith(height: 32 / 26, color: palette.text),
            ),
          ),
          // 6 under the heading, 4 above the sentence, as drawn: the line's
          // 44 pt to touch reach past its text by 11 on each side.
          const SizedBox(height: 2),
          Center(
            child: PartyLine(
              key: lineKey,
              text: partyLineOf(context, requestor),
              onTap: onInfo,
            ),
          ),
          if (sentence != null)
            BalancedText(
              sentence,
              textKey: sentenceKey,
              style: palette
                  .body(16.5)
                  .copyWith(height: 23 / 16.5, color: palette.secondaryText),
            ),
        ],
      ),
    );
  }
}

/// What the party header's blue line says about [requestor]: whether Yivi
/// knows it, who else vouches for it, or (not evaluated) only that it opens
/// its page.
String partyLineOf(BuildContext context, TrustedParty requestor) =>
    switch (requestorTrustOf(requestor)) {
      RequestorTrust.yivi => context.tr("share.party_line.yivi"),
      RequestorTrust.elsewhere => switch (elsewhereSourceOf(requestor)) {
        ElsewhereSource.euTrustedList => context.tr("share.party_line.eu"),
        ElsewhereSource.namedAnchor => context.tr("share.party_line.anchor", {
          "anchor": requestor.trustAnchor!,
        }),
        ElsewhereSource.unspecified => context.tr("share.party_line.confirmed"),
      },
      RequestorTrust.unknown => context.tr("share.party_line.unknown"),
      RequestorTrust.unevaluated => context.tr("share.party_line.unevaluated"),
    };

/// The party header's line: [text] in the link colour with a small chevron
/// after it, one button (labelled [text]) at least 44 pt high. A long text
/// wraps; it is never cut off.
class PartyLine extends StatelessWidget {
  final String text;
  final VoidCallback onTap;

  const PartyLine({super.key, required this.text, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Semantics(
      button: true,
      label: text,
      excludeSemantics: true,
      child: PressScale(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              // The chevron after the last word, also when the text wraps.
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text.rich(
                  TextSpan(
                    text: text,
                    children: [
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(start: 6),
                          child: CustomPaint(
                            size: const Size(7, 12),
                            painter: _Chevron(palette.link),
                          ),
                        ),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  style: palette
                      .body(16.5, weight: FontWeight.w600)
                      .copyWith(height: 22 / 16.5, color: palette.link),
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

/// The line's chevron, drawn as the design draws it: 7 by 12, a 1.8 stroke.
class _Chevron extends CustomPainter {
  final Color color;
  const _Chevron(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 7;
    final sy = size.height / 11;
    canvas.drawPath(
      Path()
        ..moveTo(1 * sx, 1 * sy)
        ..lineTo(5.5 * sx, 5.5 * sy)
        ..lineTo(1 * sx, 10 * sy),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Chevron old) => old.color != color;
}

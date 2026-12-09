import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/requestor_trust.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../../widgets/buttons/press_scale.dart";
import "../requestor/requestor_card.dart";

/// Where the offered cards come from, centred under the title of the
/// question whether to add them: "Van", the issuer's logo (28) with its
/// trust badge on the corner, the issuer's name and a chevron. The line is
/// one button that opens the issuer's page ([onTap]). At large text the
/// name wraps, the chevron staying on its last line.
///
/// For a document read from its chip there is no issuer: a chip icon and
/// "Gelezen uit de chip van je {document}" instead, not a button.
/// How a card's details say who issued it: [logo] "Issued by", the logo
/// and the name on one line when it fits, else "Issued by" above them;
/// [text] "Issued by" and the name, no logo; [name] only the name, grey.
enum IssuedLook { logo, text, name }

class IssuerSourceLine extends StatelessWidget {
  final TrustedParty? issuer;

  /// The credential type of the document read from its chip.
  final String? documentCredentialId;

  /// Opens the issuer's page; the line is not a button when null.
  final VoidCallback? onTap;

  /// The issuer's logo is a hero into the issuer's page
  /// ([RequestorLogo.heroTag]).
  final Object? logoHeroTag;

  /// Centred (under a centred title); else at the start, beside a card.
  final bool centred;

  /// On a card's details: "Issued by" before the logo and the name when
  /// that fits on one line, else small and grey above them (an offer says
  /// "From" before them).
  final bool issued;

  /// With [issued]: how.
  final IssuedLook look;

  /// The line for cards from [issuer].
  const IssuerSourceLine.issuer({
    super.key,
    required TrustedParty this.issuer,
    this.onTap,
    this.logoHeroTag,
    this.centred = true,
    this.issued = false,
    this.look = IssuedLook.logo,
  }) : documentCredentialId = null;

  /// The line for a document read from its chip ([documentCredentialId]).
  const IssuerSourceLine.document({
    super.key,
    required String this.documentCredentialId,
  }) : issuer = null,
       onTap = null,
       logoHeroTag = null,
       centred = true,
       issued = false,
       look = IssuedLook.logo;

  /// The logo's size.
  static const double logoSize = 28;

  /// The trust badge's size on the logo.
  static const double badgeSize = 13;

  @override
  Widget build(BuildContext context) {
    final issuer = this.issuer;
    return issuer == null ? _document(context) : _issuer(context, issuer);
  }

  Widget _document(BuildContext context) {
    final palette = YiviPalette.of(context);
    final kind = documentCredentialId!.split(".").last;
    return ConstrainedBox(
      key: const Key("issuance_source"),
      constraints: const BoxConstraints(minHeight: 32),
      child: Center(
        child: Text.rich(
          TextSpan(
            children: [
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ExcludeSemantics(
                    child: Icon(
                      Icons.memory_rounded,
                      size: 16,
                      color: palette.successInk,
                    ),
                  ),
                ),
              ),
              TextSpan(text: context.tr("issuance.source.chip.$kind")),
            ],
          ),
          textAlign: TextAlign.center,
          style: palette
              .body(15, weight: FontWeight.w600)
              .copyWith(height: 20 / 15, color: palette.text),
        ),
      ),
    );
  }

  String get _fromKey =>
      issued ? "issuance.source.issued_by" : "issuance.source.from";

  Widget _issuer(BuildContext context, TrustedParty issuer) {
    final palette = YiviPalette.of(context);
    final style = RequestorTrustStyle.of(context, issuer);
    final tap = style.trust == RequestorTrust.unevaluated ? null : onTap;
    final logo = _logo(context, issuer, style);
    final textStyle = palette
        .body(15)
        .copyWith(height: 20 / 15, color: palette.secondaryText);
    final nameStyle = TextStyle(
      fontWeight: FontWeight.w600,
      color: palette.text,
    );
    const logoGap = 7.0;
    const chevronWidth = 24.0;
    Widget line({required bool withFrom}) => Text.rich(
      TextSpan(
        children: [
          if (withFrom) TextSpan(text: context.tr(_fromKey)),
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: withFrom ? logoGap : 0,
                end: logoGap,
              ),
              child: logo,
            ),
          ),
          TextSpan(
            // A word joiner keeps the chevron on the name's last line.
            text: tap == null ? issuer.name : "${issuer.name}\u2060",
            style: nameStyle,
          ),
          if (tap != null)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 4),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: palette.faint,
                ),
              ),
            ),
        ],
      ),
      textAlign: centred ? TextAlign.center : TextAlign.start,
      style: textStyle,
    );

    // On a card's details: "Issued by" on the line when the whole line
    // fits, else small and grey above the logo and the name (it labels
    // them, close above, as the label over a value in the details).
    // Without the logo: the name after "Issued by" in the text colour (or
    // under it, as with the logo, when that does not fit), or the name
    // alone in grey.
    Widget textLine({bool withFrom = true}) => Text.rich(
      TextSpan(
        children: [
          if (look == IssuedLook.text) ...[
            if (withFrom) TextSpan(text: "${context.tr(_fromKey)} "),
            TextSpan(
              text: tap == null ? issuer.name : "${issuer.name}\u2060",
              style: nameStyle,
            ),
          ] else
            TextSpan(text: tap == null ? issuer.name : "${issuer.name}\u2060"),
          if (tap != null)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 2),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: palette.faint,
                ),
              ),
            ),
        ],
      ),
      textAlign: centred ? TextAlign.center : TextAlign.start,
      style: textStyle,
    );

    Widget issuedLine(double maxWidth) {
      final withLogo = look == IssuedLook.logo;
      final measure = TextPainter(
        text: TextSpan(
          style: textStyle,
          children: [
            TextSpan(text: "${context.tr(_fromKey)}${withLogo ? "" : " "}"),
            TextSpan(text: issuer.name, style: nameStyle),
          ],
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final width =
          measure.width +
          (withLogo ? 2 * logoGap + logoSize : 0) +
          (tap == null ? 0 : (withLogo ? chevronWidth : 22));
      measure.dispose();
      if (width <= maxWidth) {
        return withLogo ? line(withFrom: true) : textLine();
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: centred
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(
            context.tr(_fromKey),
            key: const Key("issuance_source_issued_label"),
            textAlign: centred ? TextAlign.center : TextAlign.start,
            style: palette
                .body(13)
                .copyWith(height: 18 / 13, color: palette.secondaryText),
          ),
          if (withLogo) line(withFrom: false) else textLine(withFrom: false),
        ],
      );
    }

    final from = context.tr(_fromKey);
    final label = switch (style.label) {
      final status? when tap != null => context.tr(
        issued
            ? "issuance.source.issued_semantics"
            : "issuance.source.semantics",
        {"issuer": issuer.name, "status": status},
      ),
      _ => "$from ${issuer.name}",
    };
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: centred ? YiviSpace.x4 : 0,
          vertical: YiviSpace.x4,
        ),
        child: Align(
          alignment: centred
              ? Alignment.center
              : AlignmentDirectional.centerStart,
          widthFactor: 1,
          child: !issued
              ? line(withFrom: true)
              : look == IssuedLook.name
              ? textLine()
              : LayoutBuilder(
                  builder: (context, constraints) =>
                      issuedLine(constraints.maxWidth),
                ),
        ),
      ),
    );
    return Semantics(
      key: const Key("issuance_source"),
      button: tap != null,
      label: label,
      excludeSemantics: true,
      child: Align(
        alignment: centred
            ? Alignment.center
            : AlignmentDirectional.centerStart,
        child: tap == null
            ? body
            : PressScale(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: tap,
                  child: body,
                ),
              ),
      ),
    );
  }

  /// The issuer's logo with its trust badge on the corner, ringed in the
  /// colour of the page; a hero into the issuer's page.
  Widget _logo(
    BuildContext context,
    TrustedParty issuer,
    RequestorTrustStyle style,
  ) {
    // Drawn at one size and scaled, so it grows and shrinks as one as it
    // flies to and from the issuer's page.
    final logo = ExcludeSemantics(
      child: SizedBox.square(
        key: const Key("issuance_source_logo"),
        dimension: logoSize,
        child: FittedBox(
          child: SizedBox.square(
            dimension: logoSize,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                requestorAvatar(issuer, size: logoSize),
                Positioned(
                  right: -3,
                  bottom: -3,
                  child: RequestorTrustBadge(
                    key: const Key("issuance_source_badge"),
                    style: style,
                    size: badgeSize,
                    ring: YiviPalette.of(context).background,
                    ringWidth: 2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final tag = logoHeroTag;
    if (tag == null) return logo;
    return Hero(
      tag: tag,
      // Also back into the line when the page is swiped back by hand.
      transitionOnUserGestures: true,
      flightShuttleBuilder: (_, _, _, _, to) => Material(
        type: MaterialType.transparency,
        child: (to.widget as Hero).child,
      ),
      child: logo,
    );
  }
}

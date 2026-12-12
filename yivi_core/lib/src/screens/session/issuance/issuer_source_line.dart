import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/requestor_trust.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../../widgets/buttons/press_scale.dart";
import "../requestor/requestor_card.dart";

/// Who issued a card, on its details: "Issued by" and the issuer's name,
/// on one line when that fits, else "Issued by" small and grey above the
/// name. The line is one button that opens the issuer's page ([onTap]); at
/// large text the name wraps, the chevron staying on its last line.
///
/// For a document read from its chip, in an offer, there is no issuer: a
/// chip icon and "Gelezen uit de chip van je {document}" instead, not a
/// button.
class IssuerSourceLine extends StatelessWidget {
  final TrustedParty? issuer;

  /// The credential type of the document read from its chip.
  final String? documentCredentialId;

  /// Opens the issuer's page; the line is not a button when null.
  final VoidCallback? onTap;

  /// Centred (under a centred title); else at the start, beside a card.
  final bool centred;

  /// The line for cards from [issuer].
  const IssuerSourceLine.issuer({
    super.key,
    required TrustedParty this.issuer,
    this.onTap,
    this.centred = true,
  }) : documentCredentialId = null;

  /// The line for a document read from its chip ([documentCredentialId]).
  const IssuerSourceLine.document({
    super.key,
    required String this.documentCredentialId,
  }) : issuer = null,
       onTap = null,
       centred = true;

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

  static const _fromKey = "issuance.source.issued_by";

  Widget _issuer(BuildContext context, TrustedParty issuer) {
    final palette = YiviPalette.of(context);
    final style = RequestorTrustStyle.of(context, issuer);
    final tap = style.trust == RequestorTrust.unevaluated ? null : onTap;
    final textStyle = palette.paragraph.copyWith(
      height: 20 / 15,
      color: palette.secondaryText,
    );
    final nameStyle = TextStyle(
      fontWeight: FontWeight.w600,
      color: palette.text,
    );

    // "Issued by" on the line when the whole line fits, else small and grey
    // above the name (it labels it, close above, as the label over a value
    // in the details).
    Widget textLine({bool withFrom = true}) => Text.rich(
      TextSpan(
        children: [
          if (withFrom) TextSpan(text: "${context.tr(_fromKey)} "),
          TextSpan(
            // A word joiner keeps the chevron on the name's last line.
            text: tap == null ? issuer.name : "${issuer.name}\u2060",
            style: nameStyle,
          ),
          if (tap != null)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: YiviSpace.x2),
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
      final measure = TextPainter(
        text: TextSpan(
          style: textStyle,
          children: [
            TextSpan(text: "${context.tr(_fromKey)} "),
            TextSpan(text: issuer.name, style: nameStyle),
          ],
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final width = measure.width + (tap == null ? 0 : 22);
      measure.dispose();
      if (width <= maxWidth) return textLine();
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: centred
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        spacing: YiviSpace.x2,
        children: [
          Text(
            context.tr(_fromKey),
            key: const Key("issuance_source_issued_label"),
            textAlign: centred ? TextAlign.center : TextAlign.start,
            style: palette.rowSubtitle.copyWith(
              height: 18 / 13,
              color: palette.secondaryText,
            ),
          ),
          textLine(withFrom: false),
        ],
      );
    }

    final from = context.tr(_fromKey);
    final label = switch (style.label) {
      final status? when tap != null => context.tr(
        "issuance.source.issued_semantics",
        {"issuer": issuer.name, "status": status},
      ),
      _ => "$from ${issuer.name}",
    };
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: YiviSpace.minTap),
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
          child: LayoutBuilder(
            builder: (context, constraints) => issuedLine(constraints.maxWidth),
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
}

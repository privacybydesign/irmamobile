import "dart:math" as math;

import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/log_entry.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/date_formatter.dart";
import "../../../util/i18n.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/credential_card/attribute_groups/attribute_value_formatting.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/credential_card/models/credential_card_status.dart";
import "../../../widgets/layout/centred_max_width.dart";
import "../../../widgets/sheet/sheet.dart";
import "../../../widgets/surfaces/inset_group.dart";
import "../../../widgets/surfaces/list_row.dart";
import "../../../widgets/surfaces/point_row.dart";
import "../../../widgets/surfaces/surface_card.dart";

/// About this card, as one card on its details: until when it is valid and
/// since when you have it, how many times it can still be shared (with a
/// button that explains why that is a number), and a row to the technical
/// details.
///
/// The validity is never tinted: the notice above says what is wrong.
class CredentialAboutCard extends StatelessWidget {
  final Credential credential;
  final CredentialCardStatus status;

  /// How many times the card can still be shared; null when there is no
  /// limit to show.
  final int? sharesLeft;

  const CredentialAboutCard({
    super.key,
    required this.credential,
    required this.status,
    required this.sharesLeft,
  });

  String _validity(BuildContext context) {
    final lang = context.lang;
    final expiry = status.expiryDate?.dateTime;
    if (status.revoked) return context.tr("credential.revoked");
    if (expiry == null) return context.tr("wallet.detail.no_end_date");
    final date = {"date": printableDate(expiry, lang)};
    return status.timeExpireState == ExpireState.expired
        ? context.tr("wallet.detail.expired_on", date)
        : context.tr("wallet.detail.valid_until", date);
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final issued = credential.issuedAt;
    final shares = sharesLeft;
    final headline = palette.display(17).copyWith(color: palette.text);
    final line = Divider(
      height: 1,
      thickness: 1,
      indent: YiviSpace.x16,
      color: palette.divider,
    );
    return SurfaceCard(
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            key: const Key("credential_detail_validity"),
            padding: const EdgeInsets.fromLTRB(
              YiviSpace.x16,
              YiviSpace.x16,
              YiviSpace.x16,
              14,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: YiviSpace.x4,
              children: [
                Text(
                  _validity(context),
                  key: const Key("credential_detail_validity_value"),
                  style: headline,
                ),
                if (issued != null)
                  Text(
                    context.tr("wallet.detail.added_on", {
                      "date": printableDate(issued, context.lang),
                    }),
                    key: const Key("credential_detail_added"),
                    style: palette.paragraphSmall.copyWith(
                      height: 20 / 14,
                      color: palette.secondaryText,
                    ),
                  ),
              ],
            ),
          ),
          if (shares != null) ...[
            line,
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: YiviSpace.x16,
                  end: YiviSpace.x4,
                ),
                child: Row(
                  spacing: YiviSpace.x8,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: YiviSpace.x8,
                        ),
                        child: Text(
                          context.plural("wallet.detail.shares_left", shares),
                          key: const Key("credential_detail_shares"),
                          style: headline,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key("credential_detail_share_info"),
                      tooltip: context.tr("wallet.detail.share_info"),
                      constraints: const BoxConstraints.tightFor(
                        width: YiviSpace.minTap,
                        height: YiviSpace.minTap,
                      ),
                      icon: Icon(
                        Icons.info_outline_rounded,
                        size: 22,
                        color: palette.link,
                      ),
                      onPressed: () => _showShareSheet(context, credential),
                    ),
                  ],
                ),
              ),
            ),
          ],
          line,
          ListRow(
            key: const Key("credential_detail_technical"),
            title: context.tr("wallet.detail.technical_details"),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _TechnicalDetailsPage(credential: credential),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Why a card can be shared a number of times, in plain words: a picture of
/// the card's copies, the heading, and three points.
Future<void> _showShareSheet(BuildContext context, Credential credential) =>
    showSheet<void>(
      context: context,
      builder: (context) => _ShareSheet(credential: credential),
    );

class _ShareSheet extends StatelessWidget {
  final Credential credential;

  const _ShareSheet({required this.credential});

  static const _points = [
    (Icons.copy_rounded, "point_1"),
    (Icons.visibility_off_outlined, "point_2"),
    (Icons.refresh_rounded, "point_3"),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final title = context.tr("wallet.detail.share_sheet.title");
    final issuer = {"issuer": credential.issuer.name};
    return SheetPage.scroll(
      key: const Key("credential_share_sheet"),
      // The heading in the page says it; the bar only closes.
      title: SheetTitle(title, reveal: const SheetTitleReveal.never()),
      padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: YiviSpace.x8),
          Center(
            child: ExcludeSemantics(child: _Copies(credential: credential)),
          ),
          const SizedBox(height: 40),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x8),
            child: Semantics(
              header: true,
              child: Text(
                title,
                key: const Key("credential_share_sheet_heading"),
                textAlign: TextAlign.center,
                style: palette.titleStep.copyWith(color: palette.text),
              ),
            ),
          ),
          const SizedBox(height: YiviSpace.x24),
          InsetGroup(
            dividerIndent: PointRow.dividerIndent,
            children: [
              for (final (icon, point) in _points)
                PointRow(
                  icon: icon,
                  title: context.tr("wallet.detail.share_sheet.${point}_title"),
                  text: context.tr(
                    "wallet.detail.share_sheet.${point}_text",
                    issuer,
                  ),
                ),
            ],
          ),
          const SizedBox(height: YiviSpace.x24),
        ],
      ),
    );
  }
}

/// The card three times, fanned, the ones behind fainter: its copies.
class _Copies extends StatelessWidget {
  final Credential credential;

  const _Copies({required this.credential});

  /// Offset, turn (degrees) and opacity, back to front.
  static const _fan = [
    (Offset(-22, -6), -9.0, 0.55),
    (Offset(-8, -2), -3.0, 0.8),
    (Offset(8, 2), 4.0, 1.0),
  ];

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 200,
    height: 118,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        for (final (offset, turn, opacity) in _fan)
          Positioned(
            left: 34 + offset.dx,
            top: 18 + offset.dy,
            child: Transform.rotate(
              angle: turn * math.pi / 180,
              child: Opacity(
                opacity: opacity,
                child: CredentialCardArt(credential: credential, width: 132),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The card's technical details, pushed over its details: the formats it is
/// kept in and where its design comes from.
class _TechnicalDetailsPage extends StatelessWidget {
  final Credential credential;

  const _TechnicalDetailsPage({required this.credential});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Scaffold(
      key: const Key("credential_technical_details_page"),
      extendBodyBehindAppBar: true,
      backgroundColor: palette.background,
      appBar: YiviAppBar(
        titleTranslationKey: "wallet.detail.technical_details",
      ),
      body: SizedBox(
        height: double.infinity,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            YiviSpace.x16,
            YiviSpace.x8,
            YiviSpace.x16,
            YiviSpace.x48,
          ),
          child: SafeArea(
            child: CentredMaxWidth(
              maxWidth: detailsColumnWidth,
              child: SurfaceCard(
                padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Fact(
                      key: const Key("credential_detail_format"),
                      valueKey: const Key("credential_detail_format_value"),
                      label: context.tr("wallet.detail.format"),
                      value: _formatLabel(credential),
                    ),
                    Divider(height: 1, thickness: 1, color: palette.divider),
                    _Fact(
                      label: context.tr("wallet.detail.card_design"),
                      value: _sourceLabel(context, credential),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A fact, as a field in the card's details: its label over its value, at
/// least 44 high.
class _Fact extends StatelessWidget {
  final String label;
  final String value;
  final Key? valueKey;

  const _Fact({
    super.key,
    required this.label,
    required this.value,
    this.valueKey,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: YiviSpace.minTap),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: YiviSpace.x8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: YiviSpace.x2,
          children: [
            Text(label, style: attributeLabelStyle(context)),
            Text(
              value,
              key: valueKey,
              style: attributeValueStyle(
                context,
                AttributeColors.of(context).value,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatLabel(Credential c) {
  final formats = c.credentialInstanceIds.keys.toSet();
  return [
    if (formats.contains(CredentialFormat.idemix)) "Yivi (idemix)",
    if (formats.contains(CredentialFormat.sdjwtvc)) "SD-JWT VC",
    if (formats.contains(CredentialFormat.sdjwtVcdm)) "SD-JWT VCDM",
    if (formats.contains(CredentialFormat.msoMdoc)) "mdoc",
  ].join(", ");
}

String _sourceLabel(BuildContext context, Credential c) {
  final display = c.display;
  final key = (display?.svgTemplates.isNotEmpty ?? false)
      ? "credential_card.source.issuer_design"
      : (display?.backgroundColor != null || display?.backgroundImage != null)
      ? "credential_card.source.issuer_colours"
      : "credential_card.source.yivi";
  return context.tr(key);
}

import "dart:math" as math;

import "package:intl/intl.dart";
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
import "../../../widgets/text/section_header.dart";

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

  /// The validity as a label and its value: until when, since when it has
  /// expired, or that it was revoked.
  (String, String) _validity(BuildContext context) {
    String tr(String key) => context.tr("wallet.detail.rows.$key");
    final expiry = status.expiryDate?.dateTime;
    if (status.revoked) {
      return (tr("validity"), context.tr("credential.revoked"));
    }
    if (expiry == null) {
      return (tr("valid_until"), context.tr("wallet.detail.no_end_date"));
    }
    return (
      tr(
        status.timeExpireState == ExpireState.expired
            ? "expired_on"
            : "valid_until",
      ),
      _shortDate(context, expiry),
    );
  }

  static String _shortDate(BuildContext context, DateTime date) =>
      DateFormat.yMMMd(context.lang).format(date);

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final issued = credential.issuedAt;
    final shares = sharesLeft;
    final (validityLabel, validity) = _validity(context);
    final rows = <Widget>[
      _AboutRow(
        key: const Key("credential_detail_validity"),
        valueKey: const Key("credential_detail_validity_value"),
        label: validityLabel,
        value: validity,
      ),
      if (issued != null)
        _AboutRow(
          key: const Key("credential_detail_added"),
          label: context.tr("wallet.detail.rows.added_on"),
          value: _shortDate(context, issued),
        ),
      if (shares != null)
        _AboutRow(
          valueKey: const Key("credential_detail_shares"),
          label: context.tr("wallet.detail.rows.to_share"),
          value: context.plural("wallet.detail.rows.left", shares),
          trailing: IconButton(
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
        ),
      ListRow(
        key: const Key("credential_detail_technical"),
        dense: true,
        title: context.tr("wallet.detail.technical_details"),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => _TechnicalDetailsPage(credential: credential),
          ),
        ),
      ),
    ];
    return SurfaceCard(
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: YiviSpace.x16,
                color: palette.divider,
              ),
            row,
          ],
        ],
      ),
    );
  }
}

/// A fact about the card as a row, like a row of Settings: what it is at
/// the start, its value in grey at the end, and at times a button after it.
class _AboutRow extends StatelessWidget {
  final String label;
  final String value;
  final Key? valueKey;
  final Widget? trailing;

  const _AboutRow({
    super.key,
    required this.label,
    required this.value,
    this.valueKey,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final style = palette.rowTitle;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: ListRow.heightDense),
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: YiviSpace.x16,
          end: trailing == null ? YiviSpace.x16 : YiviSpace.x4,
        ),
        child: Row(
          children: [
            Expanded(
              child: MergeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: YiviSpace.x12),
                  // Each may take half the row, and wraps when it is
                  // longer (large text).
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    spacing: YiviSpace.x12,
                    children: [
                      Flexible(
                        child: Text(
                          label,
                          style: style.copyWith(color: palette.text),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          value,
                          key: valueKey,
                          textAlign: TextAlign.end,
                          style: style.copyWith(color: palette.secondaryText),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ?trailing,
          ],
        ),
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

/// The card's technical details, pushed over its details: what the card is
/// to the system (its type, its issuer's identifier, where its design comes
/// from), its exact validity, and the formats it is kept in.
class _TechnicalDetailsPage extends StatelessWidget {
  final Credential credential;

  const _TechnicalDetailsPage({required this.credential});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final lang = context.lang;
    String tr(String key) => context.tr("wallet.detail.tech.$key");
    String yesNo(bool value) => tr(value ? "yes" : "no");
    // The day as everywhere else, and the time with it.
    String moment(int seconds) {
      final at = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
      return "${printableDate(at, lang)}, ${DateFormat.Hm(lang).format(at)}";
    }

    final issued = credential.issuedAt;
    final expiry = credential.expiryDate;
    final copies = _copiesLabel(context, credential);
    final groups = <(String, List<Widget>)>[
      (
        tr("section_card"),
        [
          _Fact(
            key: const Key("credential_detail_type"),
            label: tr("type"),
            value: credential.credentialId,
          ),
          if (credential.issuer.id.isNotEmpty)
            _Fact(label: tr("issuer_id"), value: credential.issuer.id),
          _Fact(
            label: context.tr("wallet.detail.card_design"),
            value: _sourceLabel(context, credential),
          ),
          _Fact(label: tr("singleton"), value: yesNo(credential.isSingleton)),
        ],
      ),
      (
        tr("section_validity"),
        [
          if (issued != null)
            _Fact(label: tr("issued"), value: printableDate(issued, lang)),
          _Fact(
            label: tr("expires"),
            value: expiry == null
                ? context.tr("wallet.detail.no_end_date")
                : moment(expiry),
          ),
          _Fact(
            label: tr("revocable"),
            value: yesNo(credential.revocationSupported),
          ),
          if (credential.revoked)
            _Fact(label: tr("revoked"), value: yesNo(true)),
          _Fact(
            label: tr("reobtainable"),
            value: yesNo((credential.issueUrl ?? "").isNotEmpty),
          ),
        ],
      ),
      (
        tr("section_storage"),
        [
          _Fact(
            key: const Key("credential_detail_format"),
            valueKey: const Key("credential_detail_format_value"),
            label: context.tr("wallet.detail.format"),
            value: _formatLabel(credential),
          ),
          if (copies != null)
            _Fact(
              key: const Key("credential_detail_copies"),
              label: tr("copies"),
              value: copies,
            ),
          _Fact(label: tr("fields"), value: "${credential.attributes.length}"),
        ],
      ),
    ];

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
            0,
            YiviSpace.x16,
            YiviSpace.x48,
          ),
          child: SafeArea(
            child: CentredMaxWidth(
              maxWidth: detailsColumnWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, (title, facts)) in groups.indexed) ...[
                    SectionHeader(
                      title,
                      top: i == 0 ? YiviSpace.x8 : YiviSpace.x32,
                      below: 6,
                    ),
                    SurfaceCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: YiviSpace.x16,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (j, fact) in facts.indexed) ...[
                            if (j > 0)
                              Divider(
                                height: 1,
                                thickness: 1,
                                color: palette.divider,
                              ),
                            fact,
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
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
    for (final MapEntry(key: format, value: name) in _formatNames.entries)
      if (formats.contains(format)) name,
  ].join(", ");
}

const _formatNames = {
  CredentialFormat.idemix: "Yivi (idemix)",
  CredentialFormat.sdjwtvc: "SD-JWT VC",
  CredentialFormat.sdjwtVcdm: "SD-JWT VCDM",
  CredentialFormat.msoMdoc: "mdoc",
};

/// How many copies are left in each format that counts them ("SD-JWT VC: 6"),
/// or null when none does.
String? _copiesLabel(BuildContext context, Credential c) {
  final counted = [
    for (final MapEntry(key: format, value: left)
        in c.batchInstanceCountsRemaining.entries)
      if (left != null) "${_formatNames[format]}: $left",
  ];
  return counted.isEmpty ? null : counted.join("\n");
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

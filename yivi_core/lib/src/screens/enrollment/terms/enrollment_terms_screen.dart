import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../providers/irma_repository_provider.dart";
import "../../../providers/preferences_provider.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/i18n.dart";
import "../../../widgets/sheet/sheet.dart";
import "../../../widgets/surfaces/inset_group.dart";
import "../../../widgets/surfaces/list_row.dart";
import "../../../widgets/text/section_header.dart";
import "../widgets/enrollment_actions.dart";
import "../widgets/enrollment_layout.dart";
import "../widgets/enrollment_page.dart";
import "../widgets/enrollment_pictures.dart";
import "../widgets/enrollment_point_row.dart";
import "../widgets/enrollment_sheet_hero.dart";

/// The terms, "Before you start": the terms of use and the privacy policy, each
/// a row that opens it in a sheet (in short, and the full text online), and
/// Accept and continue, which accepts the terms. The privacy policy is only
/// there to read.
class EnrollmentTermsScreen extends ConsumerWidget {
  final EnrollmentStepActions actions;

  const EnrollmentTermsScreen({super.key, required this.actions});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = YiviPalette.of(context);
    final layout = EnrollmentLayout.of(context);
    final gap = layout.tablet ? enrollmentTabletGap : null;

    final picture = EnrollmentPictureView(
      key: const Key("enrollment_terms_picture"),
      picture: EnrollmentPicture.terms,
      // On a tablet held sideways the picture has the left half to itself.
      width: layout == EnrollmentLayout.tabletSideways
          ? EnrollmentPictureView.largeWidth(context)
          : EnrollmentPictureView.pageWidth(context),
      // Upright only the picture sits higher, not the text.
      raised: !layout.sideways,
    );
    // The title and the lead: in the left column on a phone held sideways,
    // centred as upright; on a tablet held sideways at the start of the
    // right column.
    final align = layout == EnrollmentLayout.tabletSideways
        ? TextAlign.start
        : TextAlign.center;
    final title = EnrollmentTitle("enrollment.terms.title", textAlign: align);
    final lead = EnrollmentLead("enrollment.terms.lead", textAlign: align);
    final rows = InsetGroup(
      dividerIndent: EnrollmentPointRow.dividerIndent,
      children: [
        _DocumentRow(
          key: const Key("enrollment_terms_open"),
          icon: Icons.description_outlined,
          titleKey: "enrollment.terms.terms_row_title",
          textKey: "enrollment.terms.terms_row_text",
          onTap: () => _showLegalSheet(context, LegalDocument.terms),
        ),
        _DocumentRow(
          key: const Key("enrollment_privacy_open"),
          icon: Icons.verified_user_outlined,
          titleKey: "enrollment.terms.privacy_row_title",
          textKey: "enrollment.terms.privacy_row_text",
          onTap: () => _showLegalSheet(context, LegalDocument.privacy),
        ),
      ],
    );
    final agree = Text(
      context.tr("enrollment.terms.agree"),
      key: const Key("enrollment_terms_agree"),
      textAlign: TextAlign.center,
      style: palette.rowSubtitleLoose.copyWith(color: palette.secondaryText),
    );
    final buttons = EnrollmentStepButtons(actions: actions);

    final Widget about;
    final Widget action;
    switch (layout) {
      case EnrollmentLayout.uprightPhone || EnrollmentLayout.uprightTablet:
        about = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            picture,
            SizedBox(height: gap ?? YiviSpace.x16),
            title,
            const SizedBox(height: YiviSpace.x8),
            lead,
            SizedBox(height: gap ?? YiviSpace.x24),
            rows,
          ],
        );
        action = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            agree,
            const SizedBox(height: YiviSpace.x12),
            buttons,
          ],
        );
      case EnrollmentLayout.phoneSideways:
        // The picture and the title on the left, the documents with the
        // button on the right, as every step held sideways.
        about = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            picture,
            const SizedBox(height: YiviSpace.x16),
            title,
            const SizedBox(height: YiviSpace.x8),
            lead,
          ],
        );
        action = EnrollmentSidewaysAction(
          content: rows,
          gap: YiviSpace.x16,
          buttons: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              agree,
              const SizedBox(height: YiviSpace.x12),
              buttons,
            ],
          ),
        );
      case EnrollmentLayout.tabletSideways:
        about = picture;
        action = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title,
            const SizedBox(height: YiviSpace.x8),
            lead,
            const SizedBox(height: enrollmentTabletGap),
            rows,
            const SizedBox(height: enrollmentTabletGap),
            agree,
            const SizedBox(height: YiviSpace.x12),
            buttons,
          ],
        );
    }

    return EnrollmentPage(
      about: about,
      action: action,
      fillAction: layout == EnrollmentLayout.phoneSideways,
    );
  }
}

/// A document to open: its icon, its name and what it is about.
class _DocumentRow extends StatelessWidget {
  final IconData icon;
  final String titleKey;
  final String textKey;
  final VoidCallback onTap;

  const _DocumentRow({
    super.key,
    required this.icon,
    required this.titleKey,
    required this.textKey,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final square = EnrollmentPointRow.iconSquare(palette, icon);
    return ListRow(
      // On a tablet the rows are about 88 high, as the points on the other
      // pages: the icon's room is taller than the icon.
      leading: isTabletWindow(context)
          ? SizedBox(height: 64, child: Center(child: square))
          : square,
      title: context.tr(titleKey),
      subtitle: context.tr(textKey),
      subtitleMaxLines: 2,
      onTap: onTap,
    );
  }
}

/// The terms of use and the privacy policy.
enum LegalDocument { terms, privacy }

/// [document] in the app's sheet: in short at the top, then a way to the
/// full text, online on yivi.app (the version that is accepted).
Future<void> _showLegalSheet(BuildContext context, LegalDocument document) =>
    showSheet<void>(
      context: context,
      standalone: true,
      builder: (context) => _LegalSheet(document: document),
    );

class _LegalSheet extends ConsumerWidget {
  final LegalDocument document;

  const _LegalSheet({required this.document});

  static const _termsPoints = [
    (
      Icons.shield_outlined,
      "enrollment.terms.point_1_title",
      "enrollment.terms.point_1_text",
    ),
    (
      Icons.visibility_off_outlined,
      "enrollment.terms.point_2_title",
      "enrollment.terms.point_2_text",
    ),
    (
      Icons.smartphone_rounded,
      "enrollment.terms.point_3_title",
      "enrollment.terms.point_3_text",
    ),
  ];

  static const _privacyPoints = [
    (
      Icons.smartphone_rounded,
      "enrollment.terms.privacy_point_1_title",
      "enrollment.terms.privacy_point_1_text",
    ),
    (
      Icons.dns_outlined,
      "enrollment.terms.privacy_point_2_title",
      "enrollment.terms.privacy_point_2_text",
    ),
    (
      Icons.person_outline_rounded,
      "enrollment.terms.privacy_point_3_title",
      "enrollment.terms.privacy_point_3_text",
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = YiviPalette.of(context);
    final terms = document == LegalDocument.terms;
    final preferences = ref.watch(preferencesProvider);
    // The terms in the version the user accepts, as everywhere in the app;
    // the privacy policy where the More tab links to it.
    final url = terms
        ? preferences.termsUrlFor(context.lang)
        : context.tr("more_tab.privacy_policy_link");
    final points = terms ? _termsPoints : _privacyPoints;
    return SheetPage.scroll(
      key: Key(terms ? "legal_sheet_terms" : "legal_sheet_privacy"),
      title: SheetTitle(
        context.tr(
          terms
              ? "enrollment.terms.terms_row_title"
              : "enrollment.terms.privacy_row_title",
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EnrollmentSheetHero(
            picture: terms
                ? EnrollmentPicture.terms
                : EnrollmentPicture.privacy,
          ),
          // Under the hero: its own room is enough.
          SectionHeader(
            context.tr("enrollment.terms.in_short"),
            top: YiviSpace.x24,
          ),
          InsetGroup(
            dividerIndent: EnrollmentPointRow.dividerIndent,
            children: [
              for (final (icon, title, text) in points)
                EnrollmentPointRow(icon: icon, titleKey: title, textKey: text),
            ],
          ),
          const SizedBox(height: YiviSpace.x16),
          InsetGroup(
            children: [
              ListRow(
                key: const Key("legal_sheet_read_full"),
                title: context.tr(
                  terms
                      ? "enrollment.terms.read_terms"
                      : "enrollment.terms.read_privacy",
                ),
                link: true,
                trailingWidget: Icon(
                  Icons.open_in_new_rounded,
                  size: 18,
                  color: palette.link,
                ),
                onTap: () => browserOf(context).openInApp(url),
              ),
            ],
          ),
          const SizedBox(height: YiviSpace.x24),
        ],
      ),
    );
  }
}

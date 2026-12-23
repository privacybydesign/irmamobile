import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/i18n.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/feedback/app_toast.dart";
import "../../../widgets/layout/column_page.dart";
import "../../../widgets/sheet/sheet.dart";
import "../../../widgets/surfaces/fact_row.dart";
import "../../../widgets/surfaces/surface_card.dart";
import "../../../widgets/text/section_header.dart";
import "../layout/session_scaffold.dart";
import "../models/technical_details.dart";

/// The technical details of a request, for the curious, over the party's
/// page ([RequestorTrustPage]); nothing in it is needed to decide.
///
/// Pushed as a page of its own it has a back arrow; as one of a sheet's
/// pages ([SheetPages], over the issuer's page there) it is a [SheetPage]
/// with the sheet's bar, and its back arrow calls [onBack].
class TechnicalDetailsPage extends StatelessWidget {
  final List<TechGroup> groups;

  /// In a sheet: back to the issuer's page.
  final VoidCallback? onBack;

  /// The line above the groups, in place of the one for a request in
  /// progress (a past one's, from its activity).
  final String? intro;

  /// A column of a home tab beside the rail (over the party of an activity
  /// entry): the title on the page, the groups in one column.
  final bool homeColumn;

  const TechnicalDetailsPage({
    super.key,
    required this.groups,
    this.onBack,
    this.intro,
    this.homeColumn = false,
  });

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: const Key("technical_details_page"),
    child: homeColumn
        ? TitledColumnPage(
            title: context.tr("share.tech.title"),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              _TechnicalDetails(groups: groups, intro: intro, oneColumn: true),
            ],
          )
        : SheetPages.maybeOf(context) != null
        ? SheetPage.scroll(
            title: SheetTitle(context.tr("share.tech.title")),
            exits: SheetExits(onBack: onBack),
            padding: const EdgeInsets.fromLTRB(
              YiviSpace.x16,
              0,
              YiviSpace.x16,
              YiviSpace.x24,
            ),
            child: _TechnicalDetails(groups: groups, intro: intro),
          )
        : SessionScaffold(
            appBarTitle: "share.tech.title",
            scrollsUnderBars: true,
            leading: const YiviBackButton(key: Key("technical_details_back")),
            body: Builder(
              builder: (context) {
                final insets = MediaQuery.paddingOf(context);
                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    YiviSpace.x16 + insets.left,
                    YiviSpace.x8 + insets.top,
                    YiviSpace.x16 + insets.right,
                    YiviSpace.x24 + insets.bottom,
                  ),
                  child: _TechnicalDetails(groups: groups, intro: intro),
                );
              },
            ),
          ),
  );
}

/// What both forms show: a line saying what this is, the groups (in two
/// columns on a phone held sideways), and a button that copies them.
class _TechnicalDetails extends StatelessWidget {
  final List<TechGroup> groups;
  final String? intro;

  /// The groups under each other also on a phone held sideways.
  final bool oneColumn;

  const _TechnicalDetails({
    required this.groups,
    this.intro,
    this.oneColumn = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    List<Widget> group(TechGroup g) => [
      SectionHeader(g.title),
      SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // As the values of a card: no line between them.
            for (final r in g.rows)
              FactRow(label: r.label, value: r.value, selectable: true),
          ],
        ),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x8),
          child: Text(
            intro ?? context.tr("share.tech.intro"),
            style: palette.paragraphSmall.copyWith(
              height: 20 / 14,
              color: palette.secondaryText,
            ),
          ),
        ),
        if (!oneColumn && useSheetColumns(context))
          // A phone held sideways: the groups in two columns.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: YiviSpace.x16,
            children: [
              for (final side in [0, 1])
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (n, g) in groups.indexed)
                        if (n % 2 == side) ...group(g),
                    ],
                  ),
                ),
            ],
          )
        else
          for (final g in groups) ...group(g),
        const SizedBox(height: YiviSpace.x16),
        Center(
          child: PillButton(
            key: const Key("technical_details_copy"),
            label: context.tr("share.tech.copy"),
            style: PillStyle.outlined,
            expand: false,
            size: PillSize.regular,
            leading: Icon(Icons.copy_rounded, size: 18, color: palette.heading),
            onPressed: () {
              Clipboard.setData(
                ClipboardData(text: technicalDetailsText(groups)),
              );
              showAppToast(context, context.tr("share.tech.copied"));
            },
          ),
        ),
      ],
    );
  }
}

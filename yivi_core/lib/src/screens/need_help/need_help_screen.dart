// "Hulp nodig?": the one way into support.
//
//   1. What are you running into? The user picks a problem, or the one the
//      app already knows about when they came from an activity or an error.
//   2. The answer: what to do, in a few steps. Solved?
//   3. Only when it is not: who helps further. The problem decides who that
//      is: the organisation that issued or asked for the data, or Yivi
//      support. Yivi only answers for the app and the data it issues itself.
//
// Each step is a page of its own. Beside the rail (a tablet, a phone held
// sideways) the first sits in the More tab's detail pane and each next step
// comes in as the next column (ColumnStack).

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";

import "../../providers/irma_repository_provider.dart";
import "../../routing/route_paths.dart";
import "../../sentry/sentry.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/after_frame.dart";
import "../../util/i18n.dart";
import "../../widgets/bars/compact_bar.dart";
import "../../widgets/buttons/pill_buttons.dart";
import "../../widgets/input/search_input.dart";
import "../../widgets/layout/column_stack.dart";
import "../../widgets/surfaces/icon_square.dart";
import "../../widgets/surfaces/inset_group.dart";
import "../../widgets/surfaces/list_row.dart";
import "../../widgets/surfaces/party_avatar.dart";
import "../../widgets/surfaces/surface_card.dart";
import "../../widgets/text/page_heading.dart";
import "../more/widgets/more_subpage.dart";
import "help_problem.dart";
import "need_help_providers.dart";
import "support_party.dart";
import "yivi_support_mail.dart";

part "need_help_answer.dart";
part "need_help_contact.dart";
part "need_help_layout.dart";
part "need_help_steps.dart";

// ─── 1. What are you running into? ────────────────────────────────────────

class NeedHelpScreen extends StatelessWidget {
  final HelpContext? helpContext;

  /// In the More tab's detail pane: no app bar, the title on the page.
  final bool embedded;

  const NeedHelpScreen({super.key, this.helpContext, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    final known = helpContext;

    NeedHelpStep stepOf(
      HelpProblem problem, {
      SupportParty? organisation,
      String? errorCode,
    }) => NeedHelpStep(
      problem: problem,
      organisation: organisation,
      errorCode: errorCode,
      // An error report stays with the request, whichever problem the
      // user picks: if it ends at Yivi, the report helps.
      errorReport: known?.errorReport,
      onItsOwn: known != null,
    );
    void open(
      HelpProblem problem, {
      SupportParty? organisation,
      String? errorCode,
    }) => _openAnswer(
      context,
      stepOf(problem, organisation: organisation, errorCode: errorCode),
    );
    // Its answer open beside this page.
    bool isOpen(HelpProblem problem) {
      final step = stepOf(problem);
      return _stepOpen(context, _answerStep(step), step);
    }

    // The page keeps 24 between its parts; with 8 above each header the
    // sections are 32 apart, as in More, and so is the first one from the
    // title.
    const headerTop = YiviSpace.x8;

    return _NeedHelpPage(
      key: const Key("need_help_start"),
      embedded: embedded,
      title: context.tr("need_help.start.title"),
      children: [
        if (known != null)
          InsetGroup(
            header: context.tr(known.sectionKey),
            headerTop: headerTop,
            dividerIndent: ListRow.iconRowIndent,
            children: [
              _HelpRow(
                key: const Key("need_help_context_option"),
                icon: known.problem.icon,
                tone: known.problem.tone,
                title: _tr(context, known.labelKey, org: known.organisation),
                subtitle: known.subtitle,
                onTap: () => open(
                  known.problem,
                  organisation: known.organisation,
                  errorCode: known.errorCode,
                ),
              ),
            ],
          ),
        for (final (headerKey, problems) in HelpProblems.groups)
          InsetGroup(
            header: context.tr(headerKey),
            headerTop: headerTop,
            dividerIndent: ListRow.iconRowIndent,
            children: [
              for (final problem in problems)
                _HelpRow(
                  key: Key("need_help_problem_${problem.id}"),
                  icon: problem.icon,
                  tone: problem.tone,
                  title: _tr(context, problem.titleKey),
                  subtitle: problem.hasSubtitle
                      ? _tr(context, problem.subtitleKey)
                      : null,
                  selected: isOpen(problem),
                  onTap: () => open(problem),
                ),
            ],
          ),
        // Without a header: the same 32 above it.
        Padding(
          padding: const EdgeInsets.only(top: headerTop),
          child: InsetGroup(
            children: [
              _HelpRow(
                key: const Key("need_help_problem_other"),
                icon: HelpProblems.other.icon,
                tone: HelpProblems.other.tone,
                title: _tr(context, HelpProblems.other.titleKey),
                selected: isOpen(HelpProblems.other),
                onTap: () => open(HelpProblems.other),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

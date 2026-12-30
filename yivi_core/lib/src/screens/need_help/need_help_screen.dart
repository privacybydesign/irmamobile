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
import "../more/widgets/more_subpage.dart";
import "help_problem.dart";
import "need_help_providers.dart";
import "support_party.dart";
import "yivi_support_mail.dart";

/// Opens "Hulp nodig?" on top of what is open. With [helpContext], what the
/// app already knows is the first option.
///
/// From a column beside the rail (an activity's details) it is the next
/// column, and its steps the ones after.
Future<void> openNeedHelp(BuildContext context, {HelpContext? helpContext}) {
  final stack = ColumnStack.maybeOf(context);
  if (stack == null) {
    return context.push<void>(RoutePaths.needHelp, extra: helpContext);
  }
  final level = stack.level + 1;
  stack.open(
    source: ("need_help", helpContext?.organisation?.name),
    builder: (_) => _HelpFlow(
      level: level,
      child: NeedHelpScreen(helpContext: helpContext, embedded: true),
    ),
  );
  return Future.value();
}

/// A help flow opened as a column beside something else: the column of
/// its first page ([level]), so closing the flow closes from there on.
class _HelpFlow extends InheritedWidget {
  final int level;

  const _HelpFlow({required this.level, required super.child});

  static _HelpFlow? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_HelpFlow>();

  @override
  bool updateShouldNotify(_HelpFlow old) => old.level != level;
}

/// The steps after the first. Each name is the last part of its route's
/// path, under [RoutePaths.needHelp].
enum NeedHelpStepKind { answer, contact, search }

/// What a step after the first knows: the problem, and what came with it.
class NeedHelpStep {
  final HelpProblem problem;
  final SupportParty? organisation;
  final String? errorCode;
  final HelpErrorReport? errorReport;

  /// Overrides the problem's route, after the user answered "about what?".
  final HelpRoute? route;

  /// Opened with what the app knew (from an activity or an error): the
  /// steps stay pages of their own, also beside the rail, as the first.
  final bool onItsOwn;

  const NeedHelpStep({
    required this.problem,
    this.organisation,
    this.errorCode,
    this.errorReport,
    this.route,
    this.onItsOwn = false,
  });

  NeedHelpStep copyWith({SupportParty? organisation, HelpRoute? route}) =>
      NeedHelpStep(
        problem: problem,
        organisation: organisation ?? this.organisation,
        errorCode: errorCode,
        errorReport: errorReport,
        route: route ?? this.route,
        onItsOwn: onItsOwn,
      );

  /// Who helps further: the problem's route, or the user's answer. Yivi's
  /// own data and requests: the organisation's support is Yivi's.
  HelpRoute get effectiveRoute {
    final r = route ?? problem.route;
    if (r == HelpRoute.organisation && (organisation?.isYivi ?? false)) {
      return HelpRoute.yivi;
    }
    return r;
  }
}

/// The step [step]: beside the one before it in the More tab's columns,
/// else pushed on its route.
void _push(BuildContext context, NeedHelpStepKind step, NeedHelpStep extra) {
  final stack = ColumnStack.maybeOf(context);
  if (stack == null) {
    context.push<void>("${RoutePaths.needHelp}/${step.name}", extra: extra);
    return;
  }
  final flow = _HelpFlow.of(context);
  stack.open(
    source: needHelpStepSource(step, extra),
    builder: (_) => flow == null
        ? needHelpStepPage(step, extra)
        : _HelpFlow(level: flow.level, child: needHelpStepPage(step, extra)),
  );
}

/// What opens [step] about [extra] beside the step before: its row, tinted
/// while it is open.
Object needHelpStepSource(NeedHelpStepKind step, NeedHelpStep extra) =>
    (step, extra.problem.id, extra.route, extra.organisation?.name);

/// Whether the step [step] about [extra] is open beside this one.
bool _stepOpen(
  BuildContext context,
  NeedHelpStepKind step,
  NeedHelpStep extra,
) =>
    ColumnStack.maybeOf(context)?.isOpen(needHelpStepSource(step, extra)) ??
    false;

/// The page of the step [step].
Widget needHelpStepPage(NeedHelpStepKind step, NeedHelpStep extra) =>
    switch (step) {
      NeedHelpStepKind.answer => NeedHelpAnswerScreen(step: extra),
      NeedHelpStepKind.search => NeedHelpOrganisationSearchScreen(step: extra),
      NeedHelpStepKind.contact => NeedHelpContactScreen(step: extra),
    };

NeedHelpStepKind _answerStep(NeedHelpStep step) =>
    step.problem.hasAnswer ? NeedHelpStepKind.answer : NeedHelpStepKind.contact;

void _openAnswer(BuildContext context, NeedHelpStep step) =>
    _push(context, _answerStep(step), step);

void _openContact(BuildContext context, NeedHelpStep step) =>
    _push(context, NeedHelpStepKind.contact, step);

/// Closes the whole flow, back to where it was opened: every step on top,
/// and its first page unless that sits in the More tab's pane.
void _closeNeedHelp(BuildContext context) {
  // Beside the rail: back to the first step, in the More tab's pane.
  if (ColumnStack.maybeOf(context) case final stack?) {
    // Opened beside something else: back to that.
    final flow = _HelpFlow.of(context);
    return flow == null ? stack.closeAll() : stack.closeFrom(flow.level);
  }
  final router = GoRouter.of(context);
  // The top match: a pushed step is a match of its own on top of the
  // location it was pushed from.
  bool inFlow() =>
      router
          .routerDelegate
          .currentConfiguration
          .matches
          .lastOrNull
          ?.matchedLocation
          .startsWith(RoutePaths.needHelp) ??
      false;
  while (router.canPop() && inFlow()) {
    router.pop();
  }
}

String _orgName(BuildContext context, SupportParty? org) =>
    org?.name ?? context.tr("need_help.the_organisation");

String _tr(
  BuildContext context,
  String key, {
  SupportParty? org,
  Map<String, String> params = const {},
}) => context.tr(key, {"org": _orgName(context, org), ...params});

/// The square of Need help: on the More page, and where a page offers it.
const needHelpIcon = Icons.support_outlined;
Color needHelpFill(YiviPalette palette) => palette.squareAmber;

Future<void> _openExternally(BuildContext context, Uri uri) async {
  try {
    await browserOf(context).openExternally(uri.toString());
  } catch (e, stacktrace) {
    reportError(e, stacktrace);
  }
}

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

// ─── 2. The answer ────────────────────────────────────────────────────────

class NeedHelpAnswerScreen extends StatelessWidget {
  final NeedHelpStep step;

  const NeedHelpAnswerScreen({super.key, required this.step});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final problem = step.problem;
    final tone = problem.tone.fill(palette);
    String tr(String key) => _tr(context, key, org: step.organisation);

    // On the title, which the bar takes over once it has scrolled under.
    final titleKey = GlobalObjectKey(problem);
    return _NeedHelpPage(
      key: const Key("need_help_answer"),
      ownTitle: tr(problem.titleKey),
      ownTitleKey: titleKey,
      children: [
        // The problem's square, its title and the answer in a line, in line
        // with the page's other titles.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconSquare(
                icon: problem.icon,
                fill: tone,
                ink: Colors.white,
                size: 60,
                iconSize: 34,
                radius: 14,
              ),
              const SizedBox(height: 14),
              Semantics(
                header: true,
                container: true,
                child: Text(
                  tr(problem.titleKey),
                  key: titleKey,
                  style: palette.titleStep,
                ),
              ),
              if (problem.hasLead)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    tr(problem.leadKey),
                    style: palette.paragraphSnug.copyWith(
                      color: palette.secondaryText,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (problem.steps > 0)
          SurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < problem.steps; i++) ...[
                  if (i > 0) Divider(height: 1, color: palette.divider),
                  _AnswerStep(
                    number: i + 1,
                    text: tr(problem.stepKey(i)),
                    tone: tone,
                  ),
                ],
              ],
            ),
          ),
        if (problem.link case final link?)
          InsetGroup(
            children: [
              ListRow(
                key: const Key("need_help_answer_link"),
                title: tr(problem.linkKey),
                link: true,
                trailing: RowTrailing.none,
                trailingWidget: Icon(
                  Icons.open_in_new_rounded,
                  size: 20,
                  color: palette.link,
                ),
                onTap: () => _openExternally(context, Uri.parse(link)),
              ),
            ],
          ),
        // With 8 above its header, 32 under the steps (the page keeps 24).
        InsetGroup(
          header: context.tr("need_help.answer.question"),
          headerTop: YiviSpace.x8,
          dividerIndent: ListRow.iconRowIndent,
          children: [
            _HelpRow(
              key: const Key("need_help_solved_button"),
              icon: Icons.check_rounded,
              tone: HelpTone.green,
              title: context.tr("need_help.answer.solved"),
              trailing: RowTrailing.none,
              onTap: () => _closeNeedHelp(context),
            ),
            _HelpRow(
              key: const Key("need_help_not_solved_button"),
              icon: Icons.chat_bubble_outline_rounded,
              tone: HelpTone.rose,
              title: context.tr("need_help.answer.not_solved"),
              selected: _stepOpen(context, NeedHelpStepKind.contact, step),
              onTap: () => _openContact(context, step),
            ),
          ],
        ),
      ],
    );
  }
}

/// A step of an answer: its number in a circle of the problem's colour,
/// and the text, with the names on screen (between asterisks) in bold.
class _AnswerStep extends StatelessWidget {
  final int number;
  final String text;
  final Color tone;

  const _AnswerStep({
    required this.number,
    required this.text,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final style = palette.lead;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
            child: Text(
              "$number",
              style: palette
                  .display(13, weight: FontWeight.w700)
                  .copyWith(color: Colors.white, height: 1),
            ),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  for (final (i, part) in text.split("*").indexed)
                    if (part.isNotEmpty)
                      TextSpan(
                        text: part,
                        style: i.isOdd
                            ? const TextStyle(fontWeight: FontWeight.w700)
                            : null,
                      ),
                ],
              ),
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── 3. Who helps you further ─────────────────────────────────────────────

class NeedHelpContactScreen extends StatelessWidget {
  final NeedHelpStep step;

  const NeedHelpContactScreen({super.key, required this.step});

  @override
  Widget build(BuildContext context) => switch (step.effectiveRoute) {
    HelpRoute.ask => _ContactAsk(step),
    HelpRoute.yivi => _ContactYivi(step),
    HelpRoute.organisation =>
      step.organisation == null
          ? _ContactChooseOrganisation(step)
          : _ContactOrganisation(step),
  };
}

class _ContactAsk extends StatelessWidget {
  final NeedHelpStep step;

  const _ContactAsk(this.step);

  @override
  Widget build(BuildContext context) {
    // A fresh question: the organisation is the one the user picks next.
    NeedHelpStep next(HelpRoute route) => NeedHelpStep(
      problem: step.problem,
      errorReport: step.errorReport,
      route: route,
      onItsOwn: step.onItsOwn,
    );
    void go(HelpRoute route) => _openContact(context, next(route));
    bool isOpen(HelpRoute route) =>
        _stepOpen(context, NeedHelpStepKind.contact, next(route));

    final problem = step.problem;
    return _NeedHelpPage(
      key: const Key("need_help_ask"),
      title: _tr(context, problem.askKey("title")),
      children: [
        InsetGroup(
          dividerIndent: ListRow.iconRowIndent,
          children: [
            _HelpRow(
              key: const Key("need_help_ask_organisation"),
              icon: Icons.account_balance_outlined,
              tone: HelpTone.blue,
              title: _tr(context, problem.askKey("organisation")),
              subtitle: _tr(context, problem.askKey("organisation_subtitle")),
              selected: isOpen(HelpRoute.organisation),
              onTap: () => go(HelpRoute.organisation),
            ),
            _HelpRow(
              key: const Key("need_help_ask_app"),
              icon: Icons.phone_iphone_rounded,
              // The app itself: the brand's colour.
              tone: HelpTone.rose,
              title: _tr(context, problem.askKey("app")),
              subtitle: _tr(context, problem.askKey("app_subtitle")),
              selected: isOpen(HelpRoute.yivi),
              onTap: () => go(HelpRoute.yivi),
            ),
          ],
        ),
      ],
    );
  }
}

class _ContactChooseOrganisation extends ConsumerWidget {
  final NeedHelpStep step;

  const _ContactChooseOrganisation(this.step);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(recentOrganisationsProvider);
    void select(SupportParty org) =>
        _openContact(context, step.copyWith(organisation: org));

    return _NeedHelpPage(
      key: const Key("need_help_choose_organisation"),
      title: context.tr("need_help.organisation.choose_title"),
      children: [
        _Paragraph(_tr(context, step.problem.chooseOrganisationKey)),
        if (recent.isNotEmpty)
          InsetGroup(
            header: context.tr("need_help.organisation.recent"),
            dividerIndent: ListRow.iconRowIndent,
            children: [
              for (final r in recent)
                _HelpRow(
                  leading: _OrganisationAvatar(r.organisation),
                  title: r.organisation.name,
                  subtitle: r.unfinished
                      ? context.tr("need_help.organisation.unfinished")
                      : null,
                  selected: _stepOpen(
                    context,
                    NeedHelpStepKind.contact,
                    step.copyWith(organisation: r.organisation),
                  ),
                  onTap: () => select(r.organisation),
                ),
            ],
          ),
        InsetGroup(
          dividerIndent: ListRow.iconRowIndent,
          children: [
            _HelpRow(
              key: const Key("need_help_search_organisation"),
              icon: Icons.search_rounded,
              tone: HelpTone.grey,
              title: context.tr(
                recent.isEmpty
                    ? "need_help.organisation.search"
                    : "need_help.organisation.search_other",
              ),
              selected: _stepOpen(context, NeedHelpStepKind.search, step),
              onTap: () => _push(context, NeedHelpStepKind.search, step),
            ),
          ],
        ),
        _YiviFallback(step),
      ],
    );
  }
}

/// Search through every organisation in the schemes, for one the user has
/// no recent session with.
class NeedHelpOrganisationSearchScreen extends ConsumerStatefulWidget {
  final NeedHelpStep step;

  const NeedHelpOrganisationSearchScreen({super.key, required this.step});

  @override
  ConsumerState<NeedHelpOrganisationSearchScreen> createState() =>
      _NeedHelpOrganisationSearchScreenState();
}

class _NeedHelpOrganisationSearchScreenState
    extends ConsumerState<NeedHelpOrganisationSearchScreen> {
  final _focusNode = FocusNode();
  var _query = "";

  @override
  void initState() {
    super.initState();
    afterFrame(_focusNode.requestFocus);
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  List<SupportParty> _matches(List<SupportParty> all) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return all;
    return [
      for (final org in all)
        if (org.name.toLowerCase().contains(query) ||
            (org.website?.host.contains(query) ?? false))
          org,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final directory = ref.watch(supportDirectoryProvider).value;
    final all = directory == null
        ? const <SupportParty>[]
        : SupportParty.directoryOf(directory, context.lang);
    final matches = _matches(all);

    return _NeedHelpPage(
      key: const Key("need_help_search"),
      children: [
        SearchInput(
          fieldKey: const Key("need_help_search_field"),
          hintKey: "need_help.organisation.search",
          focusNode: _focusNode,
          onChanged: (query) => setState(() => _query = query),
        ),
        if (matches.isNotEmpty)
          InsetGroup(
            dividerIndent: ListRow.iconRowIndent,
            children: [
              for (final org in matches)
                _HelpRow(
                  leading: _OrganisationAvatar(org),
                  title: org.name,
                  selected: _stepOpen(
                    context,
                    NeedHelpStepKind.contact,
                    widget.step.copyWith(organisation: org),
                  ),
                  onTap: () => _openContact(
                    context,
                    widget.step.copyWith(organisation: org),
                  ),
                ),
            ],
          ),
        _Paragraph(context.tr("need_help.organisation.search_none")),
      ],
    );
  }
}

class _ContactOrganisation extends ConsumerWidget {
  final NeedHelpStep step;

  const _ContactOrganisation(this.step);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = YiviPalette.of(context);
    // Where it offers support comes from the schemes, which "Hulp nodig?"
    // asks for here: the steps before only knew the party.
    final directory = ref.watch(supportDirectoryProvider).value;
    final given = step.organisation!;
    final org = directory == null
        ? given
        : SupportParty.resolve(given.party, directory) ?? given;
    String tr(String key, [Map<String, String> params = const {}]) =>
        _tr(context, key, org: org, params: params);

    final website = org.website;
    final email = org.email;

    return _NeedHelpPage(
      key: const Key("need_help_organisation"),
      title: tr("need_help.organisation.title"),
      children: [
        if (step.problem.hasHandover) _Paragraph(tr(step.problem.handoverKey)),
        SurfaceCard(
          padding: const EdgeInsets.all(YiviSpace.x16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: YiviSpace.x16,
            children: [
              Row(
                spacing: YiviSpace.x12,
                children: [
                  _OrganisationAvatar(org, size: 48),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(org.name, style: palette.display(16)),
                        // Only an e-mail address: a web address can be one
                        // guessed from a hostname, which says little.
                        if (email case final contact?)
                          Text(
                            contact,
                            style: palette.rowSubtitle.copyWith(
                              color: palette.secondaryText,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (step.errorCode case final code?)
                _Paragraph(
                  tr("need_help.organisation.quote_error_code", {"code": code}),
                ),
              if (email != null)
                PrimaryPillButton(
                  key: const Key("need_help_mail_organisation_button"),
                  label: tr("need_help.organisation.send_email"),
                  onPressed: () => mailOrganisation(
                    context,
                    email: email,
                    topic: tr(step.problem.titleKey),
                    errorCode: step.errorCode,
                  ),
                )
              else if (website != null)
                PrimaryPillButton(
                  key: const Key("need_help_open_website_button"),
                  label: tr("need_help.organisation.open_website"),
                  onPressed: () => _openExternally(context, website),
                )
              else
                _Paragraph(tr("need_help.organisation.no_contact")),
              if (website != null && email != null)
                Center(
                  child: TextLink(
                    key: const Key("need_help_open_website_link"),
                    label: tr("need_help.organisation.or_website"),
                    onPressed: () => _openExternally(context, website),
                  ),
                ),
            ],
          ),
        ),
        // An address the organisation gave is the one way forward. With no
        // address, or only a website guessed from a hostname, the user is
        // not left stuck.
        if (email == null && (website == null || org.websiteGuessed))
          _YiviFallback(step),
      ],
    );
  }
}

/// For when it is the app after all, while no organisation to contact has
/// been found.
class _YiviFallback extends StatelessWidget {
  final NeedHelpStep step;

  const _YiviFallback(this.step);

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Divider(height: 1, color: palette.divider),
        const SizedBox(height: YiviSpace.x16),
        _Paragraph(context.tr("need_help.organisation.app_not_working")),
        TextLink(
          key: const Key("need_help_yivi_fallback_link"),
          label: context.tr("need_help.yivi.mail_button"),
          onPressed: () => mailYiviSupport(
            context,
            topic: _tr(context, step.problem.titleKey, org: step.organisation),
            errorReport: step.errorReport,
          ),
        ),
      ],
    );
  }
}

class _ContactYivi extends StatelessWidget {
  final NeedHelpStep step;

  const _ContactYivi(this.step);

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final org = step.organisation;
    final problem = step.problem;
    final topic = _tr(context, problem.titleKey, org: org);

    Widget included(IconData icon, String text) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: YiviSpace.x12,
      children: [
        Icon(icon, size: 20, color: palette.secondaryText),
        Expanded(child: _Paragraph(text)),
      ],
    );

    return _NeedHelpPage(
      key: const Key("need_help_yivi"),
      title: context.tr("need_help.yivi.title"),
      children: [
        _Paragraph(
          problem.hasHandover && problem.route == HelpRoute.yivi
              ? _tr(context, problem.handoverKey, org: org)
              : context.tr("need_help.yivi.body"),
        ),
        SurfaceCard(
          padding: const EdgeInsets.all(YiviSpace.x16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: YiviSpace.x12,
            children: [
              Semantics(
                header: true,
                container: true,
                child: Text(
                  context.tr("need_help.yivi.included"),
                  style: palette.sectionHeader,
                ),
              ),
              included(
                Icons.label_outline_rounded,
                context.tr("need_help.yivi.included_topic", {"topic": topic}),
              ),
              included(
                Icons.phone_iphone_rounded,
                context.tr("need_help.yivi.included_device"),
              ),
              if (step.errorReport != null)
                included(
                  Icons.description_outlined,
                  context.tr("need_help.yivi.included_report"),
                ),
              const SizedBox(height: YiviSpace.x4),
              PrimaryPillButton(
                key: const Key("need_help_mail_yivi_button"),
                label: context.tr("need_help.yivi.mail_button"),
                onPressed: () => mailYiviSupport(
                  context,
                  topic: topic,
                  errorReport: step.errorReport,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Shared layout ────────────────────────────────────────────────────────

/// A step of the flow: "Hulp nodig?" in the bar, the step's question or
/// title on the page, then its parts 24 apart.
class _NeedHelpPage extends StatefulWidget {
  final bool embedded;
  final String? title;

  /// For a page that draws its own title among [children]: that title, for
  /// the bar, and the key on it.
  final String? ownTitle;
  final GlobalKey? ownTitleKey;

  final List<Widget> children;

  const _NeedHelpPage({
    super.key,
    this.embedded = false,
    this.title,
    this.ownTitle,
    this.ownTitleKey,
    required this.children,
  });

  @override
  State<_NeedHelpPage> createState() => _NeedHelpPageState();
}

class _NeedHelpPageState extends State<_NeedHelpPage> with HeaderUnderBarState {
  final _titleKey = GlobalKey(debugLabel: "need_help_title");

  /// The page's title: once it has scrolled under the bar, the bar shows
  /// it, so the page keeps saying what it is about.
  @override
  GlobalKey get headerKey => widget.ownTitleKey ?? _titleKey;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    // The title can move (rotation, text size): check after this layout.
    afterFrame(checkHeader);
    return watchHeader(
      child: MoreSubpage(
        embedded: widget.embedded,
        titleKey: "need_help.bar_title",
        // Each step has its own title on the page.
        barTitle: false,
        barTitleText: widget.title ?? widget.ownTitle,
        barTitleShown: headerUnder,
        // Also a short page moves under the finger, as every page.
        physics: const AlwaysScrollableScrollPhysics(),
        // The whole page scrolls, not only the part with content.
        fillHeight: true,
        top: YiviSpace.x8,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: YiviSpace.x24,
            children: [
              if (widget.title case final title?)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x4),
                  child: Semantics(
                    header: true,
                    container: true,
                    child: Text(
                      title,
                      key: _titleKey,
                      style: palette.titleStep,
                    ),
                  ),
                ),
              ...widget.children,
            ],
          ),
        ],
      ),
    );
  }
}

class _Paragraph extends StatelessWidget {
  final String text;

  const _Paragraph(this.text);

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x4),
      child: Text(
        text,
        style: palette.paragraph.copyWith(color: palette.secondaryText),
      ),
    );
  }
}

/// A row that opens the next step: an icon square or an organisation's
/// logo, the title, and a subtitle under it.
class _HelpRow extends StatelessWidget {
  final Widget? leading;
  final IconData? icon;

  /// The colour of [icon]'s square, the icon white in it.
  final HelpTone tone;
  final String title;
  final String? subtitle;
  final RowTrailing trailing;
  final VoidCallback onTap;

  /// What it opens is open beside this page: the row is tinted.
  final bool selected;

  const _HelpRow({
    super.key,
    this.leading,
    this.icon,
    this.tone = HelpTone.grey,
    required this.title,
    this.subtitle,
    this.trailing = RowTrailing.chevron,
    this.selected = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return ListRow(
      title: title,
      subtitle: subtitle,
      subtitleMaxLines: 99,
      trailing: trailing,
      leading:
          leading ??
          (icon == null
              ? null
              : IconSquare.row(icon: icon!, fill: tone.fill(palette))),
      selected: selected,
      onTap: onTap,
    );
  }
}

class _OrganisationAvatar extends StatelessWidget {
  final SupportParty organisation;
  final double size;

  const _OrganisationAvatar(this.organisation, {this.size = 36});

  @override
  Widget build(BuildContext context) {
    final party = organisation.party;
    return PartyAvatar(
      name: party.name,
      size: size,
      image: party.image,
      imagePath: party.image == null ? party.imagePath : null,
    );
  }
}

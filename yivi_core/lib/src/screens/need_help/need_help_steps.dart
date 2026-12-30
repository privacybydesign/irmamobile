part of "need_help_screen.dart";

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

import "package:material_ui/material_ui.dart";

import "../../sentry/sentry.dart";
import "../../theme/yivi_palette.dart";
import "support_party.dart";

/// Who helps when the answer was not enough. [ask] lets the user say.
enum HelpRoute { organisation, yivi, ask }

/// The colour of a help entry's square, by the kind of problem: an
/// organisation blue, waiting amber, adding data green, wrong data purple,
/// the PIN teal, the phone grey, errors red, anything else rose.
enum HelpTone {
  blue,
  amber,
  green,
  purple,
  teal,
  grey,
  red,
  rose;

  Color fill(YiviPalette palette) => switch (this) {
    blue => palette.squareBlue,
    amber => palette.squareAmber,
    green => palette.squareGreen,
    purple => palette.squarePurple,
    teal => palette.squareTeal,
    grey => palette.squareGrey,
    red => palette.squareDanger,
    rose => palette.squareRose,
  };
}

/// A problem with its short answer. All texts live under
/// `need_help.problems.<id>` and may use `{org}`: the organisation's name,
/// or "the organisation" when the app doesn't know which one.
class HelpProblem {
  final String id;
  final IconData icon;

  /// Its square's colour, with [icon] in white.
  final HelpTone tone;
  final HelpRoute route;
  final int steps;
  final bool hasSubtitle;
  final bool hasLead;
  final bool hasNote;

  /// Shown above the contact options, to say why this party helps.
  final bool hasHandover;

  /// With [HelpRoute.ask]: the problem asks who helps in its own words,
  /// under `need_help.problems.<id>.ask`, instead of the general question.
  final bool hasAsk;

  /// A page where the user can solve it, linked from the answer. Its label
  /// is `need_help.problems.<id>.link`.
  final String? link;

  const HelpProblem({
    required this.id,
    required this.icon,
    required this.tone,
    required this.route,
    this.steps = 0,
    this.hasSubtitle = false,
    this.hasLead = true,
    this.hasNote = false,
    this.hasHandover = false,
    this.hasAsk = false,
    this.link,
  });

  /// Whether there is a short answer to try before contact.
  bool get hasAnswer => hasLead || steps > 0;

  String get _base => "need_help.problems.$id";
  String get titleKey => "$_base.title";
  String get subtitleKey => "$_base.subtitle";
  String get leadKey => "$_base.lead";
  String stepKey(int index) => "$_base.step_${index + 1}";
  String get noteKey => "$_base.note";
  String get handoverKey => "$_base.handover";
  String get linkKey => "$_base.link";

  /// A key of the "who helps?" question: the problem's own or the general.
  String askKey(String key) =>
      hasAsk ? "$_base.ask.$key" : "need_help.ask.$key";

  String get chooseOrganisationKey =>
      hasAsk ? "$_base.ask.choose_body" : "need_help.organisation.choose_body";
}

abstract final class HelpProblems {
  static const arrange = HelpProblem(
    id: "arrange",
    icon: Icons.account_balance_outlined,
    tone: HelpTone.blue,
    route: HelpRoute.organisation,
    steps: 4,
    hasSubtitle: true,
    hasNote: true,
    hasHandover: true,
  );

  static const outcome = HelpProblem(
    id: "outcome",
    icon: Icons.hourglass_empty_rounded,
    tone: HelpTone.amber,
    route: HelpRoute.organisation,
    steps: 2,
    hasSubtitle: true,
    hasNote: true,
    hasHandover: true,
  );

  /// Mostly data Yivi issues itself, but other organisations issue data
  /// too: the user says where they get it.
  static const addData = HelpProblem(
    id: "add_data",
    icon: Icons.add_circle_outline_rounded,
    tone: HelpTone.green,
    route: HelpRoute.ask,
    steps: 3,
    hasSubtitle: true,
    hasNote: true,
    hasAsk: true,
  );

  static const dataWrong = HelpProblem(
    id: "data_wrong",
    icon: Icons.checklist_rounded,
    tone: HelpTone.purple,
    route: HelpRoute.yivi,
    steps: 3,
    hasSubtitle: true,
    hasHandover: true,
  );

  static const pin = HelpProblem(
    id: "pin",
    icon: Icons.lock_outline_rounded,
    tone: HelpTone.teal,
    route: HelpRoute.yivi,
    steps: 3,
  );

  static const phone = HelpProblem(
    id: "phone",
    icon: Icons.phone_iphone_rounded,
    tone: HelpTone.grey,
    route: HelpRoute.yivi,
    steps: 3,
    // Where a lost phone's app is blocked.
    link: "https://my.yivi.app",
  );

  static const appBroken = HelpProblem(
    id: "app_broken",
    icon: Icons.error_outline_rounded,
    tone: HelpTone.red,
    route: HelpRoute.yivi,
    steps: 3,
    hasNote: true,
  );

  static const other = HelpProblem(
    id: "other",
    icon: Icons.chat_bubble_outline_rounded,
    tone: HelpTone.rose,
    route: HelpRoute.ask,
    hasLead: false,
  );

  /// Data an organisation issued: only that organisation can change it.
  static const dataFromOrganisation = HelpProblem(
    id: "data_from_organisation",
    icon: Icons.checklist_rounded,
    tone: HelpTone.purple,
    route: HelpRoute.organisation,
    steps: 2,
    hasHandover: true,
  );

  static const errorYivi = HelpProblem(
    id: "error_yivi",
    icon: Icons.error_outline_rounded,
    tone: HelpTone.red,
    route: HelpRoute.yivi,
    steps: 2,
    hasHandover: true,
  );

  static const errorOrganisation = HelpProblem(
    id: "error_organisation",
    icon: Icons.error_outline_rounded,
    tone: HelpTone.red,
    route: HelpRoute.organisation,
    steps: 2,
    hasHandover: true,
  );

  static const errorUnknown = HelpProblem(
    id: "error_unknown",
    icon: Icons.error_outline_rounded,
    tone: HelpTone.red,
    route: HelpRoute.yivi,
    steps: 3,
    hasHandover: true,
  );

  static const errorExpired = HelpProblem(
    id: "error_expired",
    icon: Icons.timer_off_outlined,
    tone: HelpTone.amber,
    route: HelpRoute.yivi,
    steps: 2,
    hasHandover: true,
  );

  /// The start screen's groups, each with a section header key.
  static const groups = [
    ("need_help.start.group_organisation", [arrange, outcome]),
    ("need_help.start.group_data", [addData, dataWrong]),
    ("need_help.start.group_app", [pin, phone, appBroken]),
  ];
}

/// The error behind a help request. The user can send it to Yivi from the
/// error screen, and it goes along when the request ends at Yivi support.
class HelpErrorReport {
  final String details;

  /// Whether the error may also go to Sentry. Matches the error screen's
  /// own reporting rules.
  final bool reportable;

  bool _sent = false;

  HelpErrorReport({required this.details, required this.reportable});

  /// Whether [send] reported the error already.
  bool get sent => _sent;

  /// Reports the error to Sentry at the user's request, once: the error
  /// screen and the mail to Yivi support both offer it for the same error.
  void send() {
    if (!reportable || _sent) return;
    _sent = true;
    reportError(details, null, userInitiated: true);
  }
}

/// What the app already knows when "Hulp nodig?" opens from an activity or
/// an error. It becomes the first option on the start screen.
class HelpContext {
  final String sectionKey;
  final String labelKey;

  /// Already translated, e.g. a date.
  final String? subtitle;
  final HelpProblem problem;
  final SupportParty? organisation;

  /// For errors that go to an organisation: the code to quote.
  final String? errorCode;
  final HelpErrorReport? errorReport;

  const HelpContext({
    required this.sectionKey,
    required this.labelKey,
    this.subtitle,
    required this.problem,
    this.organisation,
    this.errorCode,
    this.errorReport,
  });

  HelpContext withOrganisation(SupportParty organisation) => HelpContext(
    sectionKey: sectionKey,
    labelKey: labelKey,
    subtitle: subtitle,
    problem: problem,
    organisation: organisation,
    errorCode: errorCode,
    errorReport: errorReport,
  );
}

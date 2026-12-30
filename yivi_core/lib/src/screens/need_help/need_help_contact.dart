part of "need_help_screen.dart";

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

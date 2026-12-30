part of "need_help_screen.dart";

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
              PageHeading(tr(problem.titleKey), textKey: titleKey),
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

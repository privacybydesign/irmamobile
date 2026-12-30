part of "need_help_screen.dart";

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
                  child: PageHeading(title, textKey: _titleKey),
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

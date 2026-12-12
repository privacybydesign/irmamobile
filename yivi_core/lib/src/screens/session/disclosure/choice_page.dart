import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/bars/compact_bar.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/layout/fill_scroll_view.dart";
import "../layout/session_layout.dart";
import "../layout/session_scaffold.dart";
import "flow_bar.dart";

/// The button at the bottom of a choice page (2.1): "Kies" applies what is
/// picked, "Klaar" where several are ticked or nothing can be picked.
@immutable
class ChoiceButton {
  final Key key;
  final String label;
  final VoidCallback onTap;

  const ChoiceButton({
    required this.key,
    required this.label,
    required this.onTap,
  });
}

/// The frame of "Welk kaartje deel je?" and "Welke combinatie deel je?": a
/// page of its own over "Kies wat je deelt", as that page is over the
/// overview. A back arrow and no close button; the title is the page's
/// heading and shows small and centred in the bar once it has scrolled
/// under it; [button] at the bottom, always. Held sideways and on a tablet
/// the title, the lead and the button are in the panel at the left, the
/// choice at the right.
class ChoicePageFrame extends StatefulWidget {
  /// The title, a translation key.
  final String titleKey;
  final String? lead;

  /// Under the lead ("telt voor twee vragen").
  final Widget? note;
  final List<Widget> children;
  final ChoiceButton button;

  /// The back arrow: back to "Kies wat je deelt" without applying.
  final VoidCallback onBack;

  const ChoicePageFrame({
    super.key,
    required this.titleKey,
    this.lead,
    this.note,
    required this.children,
    required this.button,
    required this.onBack,
  });

  @override
  State<ChoicePageFrame> createState() => _ChoicePageFrameState();
}

class _ChoicePageFrameState extends State<ChoicePageFrame> {
  final _titleKey = GlobalKey(debugLabel: "choice_title");
  final _titleUnder = ValueNotifier(false);

  @override
  void dispose() {
    _titleUnder.dispose();
    super.dispose();
  }

  void _checkTitle() {
    if (!mounted) return;
    _titleUnder.value = headerUnderBar(context, _titleKey) ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final lead = widget.lead;
    final note = widget.note;
    final titleBlock = <Widget>[
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x4),
        child: Semantics(
          header: true,
          child: Text(
            context.tr(widget.titleKey),
            key: _titleKey,
            style: palette.titleStep,
          ),
        ),
      ),
      if (lead != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            YiviSpace.x4,
            YiviSpace.x8,
            YiviSpace.x4,
            0,
          ),
          child: Text(
            lead,
            style: palette.paragraph.copyWith(
              height: 21 / 15,
              color: palette.text,
            ),
          ),
        ),
      if (note != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            YiviSpace.x4,
            YiviSpace.x8,
            YiviSpace.x4,
            0,
          ),
          child: note,
        ),
    ];
    final b = widget.button;
    final button = KeyedSubtree(
      key: b.key,
      child: PrimaryPillButton(label: b.label, onPressed: b.onTap),
    );
    final back = YiviBackButton(
      key: const Key("choice_back"),
      onTap: widget.onBack,
    );

    if (SessionLayout.of(context).split) {
      return SessionScaffold(
        wide: true,
        scrollsUnderBars: true,
        cornerClose: true,
        leading: back,
        body: SidewaysLayout(
          panel: SessionPanel(
            key: const Key("choice_panel"),
            top: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: titleBlock,
            ),
            action: FlowBar.slot(context, content: button, panel: true),
          ),
          content: SessionPanelContent(
            key: const Key("choice_page"),
            children: widget.children,
          ),
        ),
      );
    }
    return SessionScaffold(
      appBarTitle: widget.titleKey,
      barTitleVisibility: _titleUnder,
      scrollsUnderBars: true,
      leading: back,
      bottomNavigationBar: FlowBar.slot(context, content: button),
      body: Builder(
        builder: (context) {
          final insets = BarInsets.of(context);
          return NotificationListener<ScrollNotification>(
            onNotification: (_) {
              _checkTitle();
              return false;
            },
            child: FillScrollView(
              key: const Key("choice_page"),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                YiviSpace.pageSide + insets.left,
                YiviSpace.pageSide + insets.top,
                YiviSpace.pageSide + insets.right,
                YiviSpace.pageSide + insets.bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...titleBlock,
                  const SizedBox(height: YiviSpace.x16),
                  ...widget.children,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

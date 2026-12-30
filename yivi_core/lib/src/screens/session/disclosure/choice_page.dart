import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/session_state.dart";
import "../../../providers/disclosure_selection_provider.dart";
import "../../../providers/last_shared_provider.dart";
import "../../../providers/session_state_provider.dart";
import "../../../providers/wallet_cards_provider.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/bars/compact_bar.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/layout/fill_scroll_view.dart";
import "../layout/session_layout.dart";
import "../layout/session_scaffold.dart";
import "../models/disclosure_plan_view.dart";
import "flow_bar.dart";

/// What a choice page reads of its request: choice [choice] of session
/// [sessionId], with what is picked and the cards in the app. Null while
/// the session or the choice is not there.
({
  DisclosurePlan plan,
  DisclosureChoice choice,
  DisclosureSelection selection,
  SharesOf sharesOf,
  List<Credential> wallet,
  String requestor,
  bool signing,
})?
choiceContextOf(WidgetRef ref, int sessionId, int choice) {
  final session = ref.watch(sessionStateProvider(sessionId)).value;
  final plan = session?.disclosurePlan;
  if (session == null || plan == null || choice >= plan.choices.length) {
    return null;
  }
  return (
    selection: ref.watch(disclosureSelectionProvider(sessionId)),
    sharesOf: ref.watch(sharesOfProvider(sessionId)),
    wallet: ref.watch(walletCardsProvider),
    requestor: session.requestor.name,
    signing: session.type == SessionType.signature,
    plan: plan,
    choice: plan.choices[choice],
  );
}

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
/// overview; and of "Kies wat je deelt" itself. A back arrow and no close
/// button; the title is the page's heading and shows small and centred in
/// the bar once it has scrolled under it; [button] at the bottom, always.
/// Held sideways and on a tablet the title, the lead and the button are in
/// the panel at the left, the choice at the right; in the flow, whose left
/// column is held ([FlowBar.held]), the page is the right column only, laid
/// out as upright with its title under its back arrow, and the button is
/// the held column's.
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

  /// The keys of the back arrow, the panel (held sideways, outside the
  /// flow) and the content, for the tests.
  final Key backKey;
  final Key panelKey;
  final Key contentKey;

  /// Upright, between the title block and [children].
  final double gapAfterTitle;

  /// Held sideways, [children] start without their leading gaps: the
  /// panel's column starts at its top.
  final bool trimPanelGap;

  const ChoicePageFrame({
    super.key,
    required this.titleKey,
    this.lead,
    this.note,
    required this.children,
    required this.button,
    required this.onBack,
    this.backKey = const Key("choice_back"),
    this.panelKey = const Key("choice_panel"),
    this.contentKey = const Key("choice_page"),
    this.gapAfterTitle = YiviSpace.x16,
    this.trimPanelGap = false,
  });

  @override
  State<ChoicePageFrame> createState() => _ChoicePageFrameState();
}

class _ChoicePageFrameState extends State<ChoicePageFrame>
    with HeaderUnderBarState {
  @override
  final headerKey = GlobalKey(debugLabel: "choice_title");

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    // A tablet's one column: the title in the middle, as who asks is on
    // the overview, and the page in the middle of the height.
    final centred = useSessionColumn(context);
    final align = centred ? TextAlign.center : TextAlign.start;
    final lead = widget.lead;
    final note = widget.note;
    final titleBlock = <Widget>[
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x4),
        child: Semantics(
          header: true,
          container: true,
          child: Text(
            context.tr(widget.titleKey),
            key: headerKey,
            textAlign: align,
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
            textAlign: align,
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
          child: centred ? Center(child: note) : note,
        ),
    ];
    final b = widget.button;
    final button = KeyedSubtree(
      key: b.key,
      child: PrimaryPillButton(label: b.label, onPressed: b.onTap),
    );
    final back = YiviBackButton(key: widget.backKey, onTap: widget.onBack);

    if (useRequestSplit(context) && !FlowBar.held(context)) {
      return SessionScaffold(
        wide: true,
        scrollsUnderBars: true,
        cornerClose: true,
        leading: back,
        body: SidewaysLayout(
          panel: SessionPanel(
            key: widget.panelKey,
            top: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: titleBlock,
            ),
            action: FlowBar.slot(context, content: button, panel: true),
          ),
          content: SessionPanelContent(
            key: widget.contentKey,
            children: widget.trimPanelGap
                ? widget.children.skipWhile((w) => w is SizedBox).toList()
                : widget.children,
          ),
        ),
      );
    }
    if (centred) {
      // A tablet: one white card, as the overview is.
      return SessionScaffold(
        scrollsUnderBars: true,
        wide: true,
        leading: back,
        body: KeyedSubtree(
          key: widget.contentKey,
          child: SessionCard(
            button: FlowBar.slot(context, content: button),
            children: [
              ...titleBlock,
              if (widget.gapAfterTitle > 0)
                SizedBox(height: widget.gapAfterTitle),
              ...widget.children,
            ],
          ),
        ),
      );
    }
    return SessionScaffold(
      appBarTitle: widget.titleKey,
      barTitleVisibility: headerUnder,
      scrollsUnderBars: true,
      leading: back,
      bottomNavigationBar: FlowBar.slot(context, content: button),
      body: Builder(
        builder: (context) {
          final insets = MediaQuery.paddingOf(context);
          return watchHeader(
            child: FillScrollView(
              key: widget.contentKey,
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
                  if (widget.gapAfterTitle > 0)
                    SizedBox(height: widget.gapAfterTitle),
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

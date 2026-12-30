import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/session_state.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../../util/pushed_routes.dart";
import "../../../widgets/bars/compact_bar.dart";
import "../../../widgets/layout/fill_scroll_view.dart";
import "../layout/session_layout.dart";
import "../layout/session_scaffold.dart";
import "../models/technical_details.dart";
import "../requestor/party_hero.dart";
import "../requestor/requestor_card.dart";
import "../requestor/requestor_trust_page.dart";
import "disclosure_keys.dart";
import "flow_bar.dart";

/// Opens the page of the party asking in [session], its logo flying from
/// the header: [cards] are the cards shared, for its technical details;
/// "Niet delen" there calls [onClose]. With the flow's left column held
/// ([FlowBar.held]) it is a page of the right column, on the flow's own
/// navigator, beside who asks: no logo to fly.
void openPartyPage(
  BuildContext context,
  SessionState session, {
  required List<SelectableCredentialInstance> cards,
  required VoidCallback onClose,
  PushedRoutes? routes,
}) {
  final held = FlowBar.held(context);
  pushRequestorTrustPage(
    context: context,
    requestor: session.requestor,
    logoHeroTag: held ? null : requestorLogoHeroTag(session.requestor),
    onDontShare: onClose,
    technicalDetails: technicalDetailsOf(session, cards, context.tr),
    routes: held ? null : routes,
    column: held,
  );
}

/// The frame of the add step and the overview: who asks at the top
/// ([header], a [PartyHero]), the party in the bar once that has scrolled
/// under it ([scrolledPast]), [content] under it and [bar] at the bottom,
/// over the red wash when nobody vouches for the party ([unknown]). Held
/// sideways and on a tablet the header and [bar] are in the panel at the
/// left, [content] scrolls at the right; in the flow that panel is held
/// ([FlowBar.held]) and this page is the right column only.
class PartyPageFrame extends StatelessWidget {
  final SessionState session;
  final VoidCallback onDismiss;
  final bool unknown;
  final Widget header;

  /// The button(s) at the bottom: in the panel when split
  /// ([FlowBar.slot] with `panel`).
  final Widget bar;
  final List<Widget> content;

  /// The key of the content's column (split) or scroll view (upright).
  final Key contentKey;
  final ScrollController? controller;
  final ValueListenable<bool> scrolledPast;

  /// Checks [scrolledPast] at each scroll of the upright page
  /// ([HeaderUnderBarState.watchHeader]).
  final Widget Function({required Widget child, bool ownScrollOnly})
  watchHeader;

  /// Wraps the content's scroll view, given the room under it (a
  /// [MoreCue]).
  final Widget Function(double bottom, Widget child)? wrapScroll;

  const PartyPageFrame({
    super.key,
    required this.session,
    required this.onDismiss,
    required this.unknown,
    required this.header,
    required this.bar,
    required this.content,
    required this.contentKey,
    required this.scrolledPast,
    required this.watchHeader,
    this.controller,
    this.wrapScroll,
  });

  @override
  Widget build(BuildContext context) {
    final wrapScroll = this.wrapScroll;
    if (FlowBar.held(context)) {
      // The right column: the close button in its bar, the content under
      // it. Who asks and the button go to the held left column; the wash
      // is behind both, so the page has no colour of its own.
      return SessionScaffold(
        onDismiss: onDismiss,
        scrollsUnderBars: true,
        transparent: true,
        edgeColor: unknown ? YiviPalette.of(context).errorSurface : null,
        body: Builder(
          builder: (context) {
            final insets = MediaQuery.paddingOf(context);
            final scroll = FillScrollView(
              key: contentKey,
              scrollKey: DisclosureKeys.scrollView,
              controller: controller,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                YiviSpace.pageSide,
                insets.top + YiviSpace.x4,
                YiviSpace.pageSide,
                SessionPanelContent.endRoom + insets.bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...content,
                  // They take no room.
                  FlowBar.panelTop(context, top: header, unknown: unknown),
                  bar,
                ],
              ),
            );
            return wrapScroll == null
                ? scroll
                : wrapScroll(insets.bottom, scroll);
          },
        ),
      );
    }
    if (useRequestSplit(context)) {
      final panelContent = SessionPanelContent(
        key: contentKey,
        scrollKey: DisclosureKeys.scrollView,
        controller: controller,
        children: content,
      );
      return SessionScaffold(
        barTitle: PartyBarTitle(requestor: session.requestor),
        onDismiss: onDismiss,
        wide: true,
        scrollsUnderBars: true,
        cornerClose: true,
        body: TrustWash(
          on: unknown,
          washKey: DisclosureKeys.trustWash,
          height: TrustWash.sidewaysHeight,
          fill: true,
          child: SidewaysLayout(
            panel: SessionPanel(
              key: DisclosureKeys.panel,
              top: header,
              action: bar,
            ),
            content: wrapScroll == null
                ? panelContent
                : Builder(
                    builder: (context) => wrapScroll(
                      MediaQuery.paddingOf(context).bottom,
                      panelContent,
                    ),
                  ),
          ),
        ),
      );
    }

    if (useSessionColumn(context)) {
      // A tablet: one white card in the middle of the page, the button in
      // it; the wash over the whole width behind it.
      return SessionScaffold(
        onDismiss: onDismiss,
        scrollsUnderBars: true,
        wide: true,
        edgeColor: unknown ? YiviPalette.of(context).errorSurface : null,
        body: TrustWash(
          on: unknown,
          washKey: DisclosureKeys.trustWash,
          fill: true,
          child: KeyedSubtree(
            key: contentKey,
            child: SessionCard(
              scrollKey: DisclosureKeys.scrollView,
              controller: controller,
              wrapScroll: wrapScroll == null
                  ? null
                  : (scroll) => wrapScroll(0, scroll),
              button: bar,
              children: [
                header,
                const SizedBox(height: PartyHero.gapBelow),
                ...content,
              ],
            ),
          ),
        ),
      );
    }

    return SessionScaffold(
      barTitle: PartyBarTitle(requestor: session.requestor),
      onDismiss: onDismiss,
      scrollsUnderBars: true,
      bottomNavigationBar: bar,
      edgeColor: unknown ? YiviPalette.of(context).errorSurface : null,
      barTitleVisibility: scrolledPast,
      body: TrustWash(
        on: unknown,
        washKey: DisclosureKeys.trustWash,
        fill: true,
        child: Builder(
          builder: (context) {
            final insets = MediaQuery.paddingOf(context);
            final scroll = watchHeader(
              child: FillScrollView(
                key: contentKey,
                scrollKey: DisclosureKeys.scrollView,
                controller: controller,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  YiviSpace.pageSide + insets.left,
                  PartyHero.top(insets),
                  YiviSpace.pageSide + insets.right,
                  YiviSpace.pageSide + insets.bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    header,
                    const SizedBox(height: PartyHero.gapBelow),
                    ...content,
                  ],
                ),
              ),
            );
            return wrapScroll == null
                ? scroll
                : wrapScroll(insets.bottom, scroll);
          },
        ),
      ),
    );
  }
}

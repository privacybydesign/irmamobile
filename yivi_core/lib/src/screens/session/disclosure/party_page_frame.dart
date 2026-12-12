import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/session_state.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../../util/pushed_routes.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/bars/compact_bar.dart";
import "../../../widgets/layout/fill_scroll_view.dart";
import "../layout/session_layout.dart";
import "../layout/session_scaffold.dart";
import "../models/technical_details.dart";
import "../requestor/party_hero.dart";
import "../requestor/requestor_card.dart";
import "../requestor/requestor_trust_page.dart";
import "disclosure_keys.dart";

/// Opens the page of the party asking in [session], its logo flying from
/// the header: [cards] are the cards shared, for its technical details;
/// "Niet delen" there calls [onClose].
void openPartyPage(
  BuildContext context,
  SessionState session, {
  required List<SelectableCredentialInstance> cards,
  required VoidCallback onClose,
  PushedRoutes? routes,
}) => pushRequestorTrustPage(
  context: context,
  requestor: session.requestor,
  logoHeroTag: requestorLogoHeroTag(session.requestor),
  onDontShare: onClose,
  technicalDetails: technicalDetailsOf(session, cards, context.tr),
  routes: routes,
);

/// The frame of the add step and the overview: who asks at the top
/// ([header], a [PartyHero]), the party in the bar once that has scrolled
/// under it ([scrolledPast]), [content] under it and [bar] at the bottom,
/// over the red wash when nobody vouches for the party ([unknown]). Held
/// sideways and on a tablet the header and [bar] are in the panel at the
/// left, [content] scrolls at the right.
class PartyPageFrame extends StatelessWidget {
  final SessionState session;
  final VoidCallback? onDismiss;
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
    if (SessionLayout.of(context).split) {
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
            final insets = BarInsets.of(context);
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
                    // 18 under the line's room to touch, as drawn.
                    const SizedBox(height: 18),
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

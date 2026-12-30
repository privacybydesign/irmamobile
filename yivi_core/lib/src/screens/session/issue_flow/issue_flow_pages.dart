import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/credential_store.dart";
import "../../../models/session_state.dart";
import "../../../providers/credential_store_provider.dart";
import "../../../providers/email_linking_provider.dart";
import "../../../providers/session_flow_provider.dart";
import "../../../providers/session_state_provider.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/after_frame.dart";
import "../../../util/i18n.dart";
import "../../../widgets/bars/action_bar.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/credential_card/attribute_groups/attribute_value_formatting.dart";
import "../../../widgets/credential_card/card_art/card_art_support.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/credential_card/credential_type_thumbnail.dart";
import "../../../widgets/credential_card/received_check.dart";
import "../../../widgets/feedback/spinner.dart";
import "../../../widgets/sheet/sheet.dart";
import "../../../widgets/sheet/sheet_actions.dart";
import "../../../widgets/sheet/sheet_layout.dart";
import "../../../widgets/surfaces/icon_square.dart";
import "../../../widgets/surfaces/inset_group.dart";
import "../../../widgets/surfaces/surface_card.dart";
import "../../../widgets/text/page_heading.dart";
import "../../../widgets/text/section_header.dart";
import "../../add_data/add_data_details_content.dart";
import "../../add_data/details_info.dart";
import "../../embedded_issuance_flows/documents/document_sheet_step.dart";
import "../../embedded_issuance_flows/widgets/contact_sheet_step.dart";
import "../disclosure/disclosure_keys.dart";
import "../disclosure/disclosure_words.dart";
import "../issuance/issuance_offer_content.dart";
import "../issuance/issuance_permission.dart";
import "../issuance/issue_website_step.dart";
import "../issuance/openid4vci_preauth_txcode_screen.dart";
import "../issuance/sheet_card_title.dart";
import "../layout/more_cue.dart";
import "../models/disclosure_plan_view.dart";
import "../models/issuance_view_model.dart";
import "../models/session_view.dart";
import "../models/technical_details.dart";
import "../requestor/requestor_trust_page.dart";
import "../requestor/technical_details_page.dart";
import "../result/done_flight.dart";
import "../result/issuance_success_screen.dart";
import "../result/issued_flight.dart";
import "../session_pin_entry_screen.dart";
import "issue_flow_controller.dart";
import "issue_sheet.dart";

part "issue_details_page.dart";
part "issue_session_pages.dart";
part "issue_success_page.dart";

/// The pages of [flow], one or two per step of its stack, bottom first, to
/// follow the sheet's own pages in its [SheetPages]; none while on the
/// sheet's root page. Called while the sheet builds: what the pages show
/// is read here, so a page sliding out stays as it was.
List<Widget> issueFlowPages(IssueSheetFlow flow) {
  final s = flow.now;
  final ref = flow.ref;
  final adding = s.adding;
  final nested = s.sessionId;
  if (adding == null && !(s.standalone && s.hasSession)) return const [];
  final offer = s.lastOffer;
  final offered = offer?.offeredCredentials;
  final issuer = offered == null || offered.isEmpty
      ? null
      : offered.first.issuer;

  // Where the card stands in a way of several ("Kaartje 1 van 2"), for the
  // bar of the step that proves it when the details are left out.
  final set = !s.skipDetails || adding == null
      ? null
      : flow.host.cardOfSet?.call(adding);
  final setLine = set == null ? null : cardOfSetText(flow.context, set);

  // The step that proves the card is the sheet's first page.
  final first = s.skipDetails && s.openedOnCard;

  List<Widget> pagesOf(IssueStep step) => switch (step) {
    // Left out: the step that proves the card is the first page.
    DetailsStep() when s.skipDetails => const [],
    DetailsStep(:final d) => [
      KeyedSubtree(
        key: ValueKey(("add", d.credentialId)),
        child: _IssueDetailsPage(
          flow: flow,
          d: d,
          cardOfSet: flow.host.cardOfSet?.call(d),
          faq: _faqFor(ref, d.credentialId),
          openedOnCard: s.openedOnCard,
        ),
      ),
    ],
    // The issuer's page, from the details' issuer card.
    DetailsIssuerStep() => [
      KeyedSubtree(
        key: ValueKey(("details_issuer", adding!.credentialId)),
        child: RequestorTrustPage(
          key: const Key("details_issuer_page"),
          requestor: adding.issuer,
          issuer: true,
          logoHeroTag: flow.keys.issuerLogo("details"),
          onBack: flow.back,
        ),
      ),
    ],
    // "Wat kan ik ermee" or "Hoe werkt het", from its row on the details.
    DetailsInfoStep(:final kind) => [
      KeyedSubtree(
        key: ValueKey(("details_info", adding!.credentialId, kind)),
        child: _IssueDetailsInfoPage(
          flow: flow,
          d: adding,
          kind: kind,
          faq: _faqFor(ref, adding.credentialId),
        ),
      ),
    ],
    // Step 2 for a card from a website: where you go, and the way there.
    WebsiteStep(:final opened) => [
      KeyedSubtree(
        key: ValueKey(("web", adding!.credentialId)),
        child: IssueWebsiteStep(
          title: adding.name,
          host: hostOf(adding.issueURL) ?? adding.issuer.name,
          issuer: adding.issuer.name,
          opened: opened,
          setLine: setLine,
          first: first,
          onOpen: () => flow.openWebsite(adding),
          onBack: flow.leaveWebsite,
          onOther: flow.host.hasOtherChoices ? flow.chooseOther : null,
        ),
      ),
    ],
    ContactStep(flow: final contact) => [
      KeyedSubtree(
        key: ValueKey(("prove", contact)),
        child: ContactSheetStep(
          flow: contact,
          setLine: setLine,
          first: first,
          onBack: flow.controller.leaveContact,
        ),
      ),
      // Once the code is sent, its page slides in over the address.
      if (ContactSheetStep.atCode(ref, contact))
        KeyedSubtree(
          key: ValueKey(("code", contact)),
          child: ContactSheetStep(
            flow: contact,
            code: true,
            onBack: flow.controller.leaveContact,
          ),
        ),
    ],
    DocumentStepPage(:final type) => [
      KeyedSubtree(
        key: ValueKey(("document", type)),
        // A sheet page itself: its bar stays while the document's screens
        // change below it.
        child: DocumentSheetStep(
          type: type,
          setLine: setLine,
          first: first,
          onBack: flow.controller.leaveDocument,
        ),
      ),
    ],
    IssueSessionStep(:final sessionId) => _sessionPages(flow, sessionId),
    // The issuer's details, from the trust label on the question (back
    // returns to the question), and their technical details over them.
    OfferIssuerStep(technical: false) when issuer != null => [
      KeyedSubtree(
        key: ValueKey(("issuer", nested)),
        child: RequestorTrustPage(
          key: const Key("issuer_trust_page"),
          requestor: issuer,
          issuer: true,
          logoHeroTag: flow.keys.issuerLogo("issuance"),
          onBack: flow.back,
          onTechnicalDetails: () => flow.controller.openIssuer(technical: true),
        ),
      ),
    ],
    OfferIssuerStep(technical: true) when issuer != null => [
      KeyedSubtree(
        key: ValueKey(("issuer_tech", nested)),
        child: TechnicalDetailsPage(
          key: const Key("issuer_technical_details"),
          groups: issuanceTechnicalDetailsOf(offer!, offered!, flow.context.tr),
          onBack: flow.back,
        ),
      ),
    ],
    OfferIssuerStep() => const [],
    // The PIN while irmago asks for it; it stays under "Success" once
    // shown, so "Success" comes in over it.
    PinStep(:final sessionId) => [
      KeyedSubtree(
        key: ValueKey(("pin", sessionId)),
        child: _IssuePinPage(
          sessionId: sessionId,
          onCancel: flow.controller.dismissSession,
        ),
      ),
    ],
    // "Success", a page of its own, coming in forward over the offer (or
    // the PIN).
    SuccessStep(:final cards) => [
      KeyedSubtree(
        key: ValueKey(("done", nested)),
        child: _IssueSuccessPage(flow: flow, cards: cards),
      ),
    ],
  };

  return [for (final step in s.stack) ...pagesOf(step)];
}

Faq? _faqFor(WidgetRef ref, String credentialId) => storeItemOf(
  ref.watch(groupedCredentialStoreProvider).value,
  credentialId,
)?.faq;

/// The pages of the issuance [sessionId]: while a transaction code is
/// asked and checked, its page; once the code was right, the offer slides
/// in over it as a page of its own, as between any two pages of the sheet
/// (Continue, still turning, crossing over to the offer's Add). Once the
/// offer is in place the code's page goes: the code is used, back from the
/// offer does not lead to it. Otherwise the issuance as one page
/// ([_issuancePage]).
List<Widget> _sessionPages(IssueSheetFlow flow, int sessionId) {
  final s = flow.now;
  final view = flow.ref.watch(sessionFlowProvider(sessionId));
  // The first page keeps its key from the wait to the code, as before; the
  // offer after a code is a new page over it.
  final first = ValueKey(("issue", sessionId));
  Widget codePage(SessionTxCode step, {bool covered = false}) => KeyedSubtree(
    key: first,
    child: SheetButtonsFade(
      fade: covered,
      child: _GoneOnceCovered(
        covered: covered,
        onGone: flow.controller.txCodeCovered,
        child: _IssueOpenIdPage(
          flow: flow,
          step: step,
          sessionId: sessionId,
          opened: false,
        ),
      ),
    ),
  );
  Widget offerPage(Key key) =>
      KeyedSubtree(key: key, child: _issuancePage(flow, sessionId));
  if (_openIdStepOf(view) case final SessionTxCode live) {
    return [codePage(live)];
  }
  final code = s.txCode;
  if (code == null) return [offerPage(first)];
  // Still being checked: the code's page stays as it was.
  if (s.lastOffer == null) return [codePage(code)];
  final offer = ValueKey(("offer", sessionId));
  if (s.txCodeGone) return [offerPage(offer)];
  return [codePage(code, covered: true), offerPage(offer)];
}

/// Tells [onGone] once the page over this one has come in all the way
/// ([covered]): its route's secondary animation has completed.
class _GoneOnceCovered extends StatefulWidget {
  final bool covered;
  final VoidCallback onGone;
  final Widget child;

  const _GoneOnceCovered({
    required this.covered,
    required this.onGone,
    required this.child,
  });

  @override
  State<_GoneOnceCovered> createState() => _GoneOnceCoveredState();
}

class _GoneOnceCoveredState extends State<_GoneOnceCovered> {
  Animation<double>? _over;
  bool _told = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final over = ModalRoute.of(context)?.secondaryAnimation;
    if (over == _over) return;
    _over?.removeStatusListener(_status);
    _over = over?..addStatusListener(_status);
    _check();
  }

  @override
  void didUpdateWidget(_GoneOnceCovered old) {
    super.didUpdateWidget(old);
    _check();
  }

  @override
  void dispose() {
    _over?.removeStatusListener(_status);
    super.dispose();
  }

  void _status(AnimationStatus _) => _check();

  void _check() {
    if (_told || !widget.covered) return;
    if (!(_over?.isCompleted ?? true)) return;
    _told = true;
    // Not while the sheet builds: the flow changes the pages.
    afterFrame(() {
      if (mounted) widget.onGone();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Step 3: the issuance that came back (the offer, or OpenID4VCI's own
/// step before it), then "Success".
Widget _issuancePage(IssueSheetFlow flow, int sessionId) {
  final ref = flow.ref;
  final view = ref.watch(sessionFlowProvider(sessionId));
  if (_openIdStepOf(view) case final step?) {
    return _IssueOpenIdPage(
      flow: flow,
      step: step,
      sessionId: sessionId,
      opened: flow.now.authOpened.contains(sessionId),
    );
  }
  return _IssueOfferPage(
    flow: flow,
    sessionId: sessionId,
    view: view,
    awaiting: ref.watch(sessionAwaitingInteractionProvider(sessionId)),
    state: flow.now,
  );
}

/// OpenID4VCI's own step before the offer in [view], if it is one: a
/// transaction code, the issuer's website for the authorization code, or
/// the wait while a pre-authorized code without a transaction code is
/// granted. While a tap waits for Go's answer the step stays.
SessionView? _openIdStepOf(SessionView? view) {
  final step = switch (view) {
    SessionWaiting(:final state?) => sessionViewOf(state, awaiting: false),
    _ => view,
  };
  return switch (step) {
    SessionTxCode() || SessionAuthCode() => step,
    SessionWaiting(:final state?)
        when state.status == SessionStatus.requestPreAuthorizedCode =>
      step,
    _ => null,
  };
}

/// The card [d] in an add sheet's bar.
Widget _cardTitle(CredentialDescriptor d) => SheetCardTitle(
  key: ValueKey(("sheet_card_title", d.credentialId)),
  picture: CredentialTypeThumbnail(
    descriptor: d,
    width: SheetCardTitle.pictureWidth,
  ),
  name: d.name,
);

/// A page still waiting for the issuance's next state.
Widget _loading() => Padding(
  padding: const EdgeInsets.symmetric(vertical: 80),
  child: Center(child: Spinner()),
);

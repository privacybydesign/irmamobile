import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/credential_store.dart";
import "../../../models/session_state.dart";
import "../../../providers/credential_store_provider.dart";
import "../../../providers/session_flow_provider.dart";
import "../../../providers/session_state_provider.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/after_frame.dart";
import "../../../util/i18n.dart";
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
import "../../../widgets/text/section_header.dart";
import "../../add_data/add_data_details_content.dart";
import "../../add_data/details_info.dart";
import "../../add_data/secure_app.dart";
import "../../embedded_issuance_flows/documents/document_sheet_step.dart";
import "../../embedded_issuance_flows/widgets/contact_sheet_step.dart";
import "../disclosure/disclosure_words.dart";
import "../disclosure/more_cue.dart";
import "../issuance/issuance_offer_content.dart";
import "../issuance/issuance_permission.dart";
import "../issuance/issue_website_step.dart";
import "../issuance/openid4vci_preauth_txcode_screen.dart";
import "../issuance/sheet_card_title.dart";
import "../models/disclosure_plan_view.dart";
import "../models/issuance_view_model.dart";
import "../models/session_view.dart";
import "../models/technical_details.dart";
import "../requestor/requestor_trust_page.dart";
import "../requestor/technical_details_page.dart";
import "../result/issuance_success_screen.dart";
import "../result/issued_flight.dart";
import "../session_pin_entry_screen.dart";
import "issue_flow_controller.dart";
import "issue_sheet.dart";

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

  List<Widget> pagesOf(IssueStep step) => switch (step) {
    DetailsStep(:final d) => [
      KeyedSubtree(
        key: ValueKey(("add", d.credentialId)),
        child: IssueDetailsPage(
          flow: flow,
          d: d,
          cardOfSet: flow.host.cardOfSet?.call(d),
          faq: _faqFor(ref, d.credentialId),
          direct: s.direct,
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
        child: IssueDetailsInfoPage(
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
          onBack: flow.controller.leaveDocument,
        ),
      ),
    ],
    IssueSessionStep(:final sessionId) => _sessionPages(flow, sessionId),
    // The issuer's details, from the trust label on the question (back
    // returns to the question), and their technical details over them.
    IssuerStep(technical: false) when issuer != null => [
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
    IssuerStep(technical: true) when issuer != null => [
      KeyedSubtree(
        key: ValueKey(("issuer_tech", nested)),
        child: TechnicalDetailsPage(
          key: const Key("issuer_technical_details"),
          groups: issuanceTechnicalDetailsOf(offer!, offered!, flow.context.tr),
          onBack: flow.back,
        ),
      ),
    ],
    IssuerStep() => const [],
    // The PIN while irmago asks for it; it stays under "Success" once
    // shown, so "Success" comes in over it.
    PinStep(:final sessionId) => [
      KeyedSubtree(
        key: ValueKey(("pin", sessionId)),
        child: IssuePinPage(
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
        child: IssueSuccessPage(flow: flow, cards: cards),
      ),
    ],
  };

  return [for (final step in s.stack) ...pagesOf(step)];
}

Faq? _faqFor(WidgetRef ref, String credentialId) {
  final store = ref.watch(groupedCredentialStoreProvider).value;
  for (final group in store ?? const <CredentialStoreCategory>[]) {
    for (final item in group.items) {
      if (item.credential.credentialId == credentialId) return item.faq;
    }
  }
  return null;
}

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
        child: IssueOpenIdPage(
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
    return IssueOpenIdPage(
      flow: flow,
      step: step,
      sessionId: sessionId,
      opened: flow.now.authOpened.contains(sessionId),
    );
  }
  return IssueOfferPage(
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

/// Step 1: what the card is, as on the add-data page. It stays under the
/// pages of step 2, which go back to it.
class IssueDetailsPage extends StatelessWidget {
  final IssueSheetFlow flow;
  final CredentialDescriptor d;
  final Faq? faq;

  /// Where this card stands in a way of several ("Kaartje 1 van 2"), shown
  /// at the top; null for a card on its own.
  final CardOfSet? cardOfSet;

  /// The sheet opened on these details: they are its first page, with its
  /// close button as the way out instead of back.
  final bool direct;

  const IssueDetailsPage({
    super.key,
    required this.flow,
    required this.d,
    required this.faq,
    required this.direct,
    this.cardOfSet,
  });

  @override
  Widget build(BuildContext context) {
    final keys = flow.keys;
    // One way on: dragging the sheet down and back are the way out.
    final action = SheetAction(
      key: const Key("sheet_go_button"),
      label: context.tr("data.add.details.get_button"),
      onTap: () => flow.add(d),
    );
    final howIntro = switch (flow.planOf(d).howIntroKey) {
      final key? => context.tr(key),
      null => null,
    };
    // Add data's e-mail card while nothing is linked: adding it also secures
    // the app (its "Success" offers that), and the page says so. Not when
    // it is added for a request: then that "Success" doesn't.
    final mayOffer = flow.host.request == null && isEmailCard(d.credentialId);
    Widget part(AddDataDetailsPart part) => AddDataDetailsContent(
      credential: d,
      securesApp: mayOffer,
      faq: faq,
      heroKey: keys.heroOf(d.credentialId),
      titleKey: keys.title("details_${d.credentialId}"),
      howIntro: howIntro,
      part: part,
      onIssuer: flow.controller.openDetailsIssuer,
      issuerLogoHeroTag: keys.issuerLogo("details"),
      onInfo: flow.controller.openDetailsInfo,
    );
    // "Add {name}" names the page; the card's name is its heading, and the
    // bar shows the title only once that has scrolled away.
    // The card in the bar once the title has scrolled under it.
    final title = SheetTitle(
      context.tr("data.add.details.title_add", {"name": d.name}),
      widget: _cardTitle(d),
      centred: true,
      reveal: SheetTitleReveal.under(keys.title("details_${d.credentialId}")),
    );
    // The sheet's first page has no back: its close button is the way out,
    // where back is on the pages after it. Otherwise left by back or by
    // dragging its header down.
    final exits = SheetExits(
      onBack: direct ? null : flow.leave,
      close: direct ? SheetClose.start : SheetClose.none,
    );
    // Inside a request, a claim it allows several values of: which.
    final requestor = flow.host.request?.requestor.name;
    final choices = [
      if (requestor != null)
        for (final a in d.attributes)
          if (allowedValues(a).length > 1) a,
    ];
    final oneOf = choices.isEmpty
        ? null
        : AllowedValuesSection(requestor: requestor!, attributes: choices);
    // A way of several cards: which one this is ("Kaartje 1 van 2").
    final set = cardOfSet;
    final setLine = set == null
        ? null
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x4),
            child: Text(
              context.tr("share.sheet.card_of_set", {
                "n": "${set.n}",
                "total": "${set.total}",
              }),
              key: const Key("add_details_card_of_set"),
              style: YiviPalette.of(context)
                  .body(14, weight: FontWeight.w600)
                  .copyWith(color: YiviPalette.of(context).secondaryText),
            ),
          );
    // A phone held sideways: the card, its name and the intro at the left,
    // what you get at the right; the way on is in the bar.
    if (useSheetColumns(context)) {
      return SheetPage.split(
        title: title,
        exits: exits,
        action: action,
        bottomInBar: true,
        child: SheetSplit(
          start: [
            if (setLine != null) ...[
              setLine,
              const SizedBox(height: YiviSpace.x12),
            ],
            part(AddDataDetailsPart.start),
          ],
          end: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: YiviSpace.x12,
            children: [part(AddDataDetailsPart.end), ?oneOf],
          ),
        ),
      );
    }
    return SheetPage.scroll(
      title: title,
      exits: exits,
      padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
      action: action,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: YiviSpace.x16,
        children: [?setLine, part(AddDataDetailsPart.all), ?oneOf],
      ),
    );
  }
}

/// A page behind step 1 ("Wat kan ik ermee", "Hoe werkt het"): its
/// heading and the store's words in white blocks; back to the details.
class IssueDetailsInfoPage extends StatelessWidget {
  final IssueSheetFlow flow;
  final CredentialDescriptor d;
  final DetailsInfoKind kind;
  final Faq? faq;

  const IssueDetailsInfoPage({
    super.key,
    required this.flow,
    required this.d,
    required this.kind,
    required this.faq,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final howIntro = switch (flow.planOf(d).howIntroKey) {
      final key? => context.tr(key),
      null => null,
    };
    final info = DetailsInfo.of(faq, howIntro: howIntro);
    final title = DetailsInfo.titleOf(context, kind);
    final heading = flow.keys.title("details_info_${d.credentialId}");
    return SheetPage.scroll(
      key: Key("details_info_page_${kind.name}"),
      // The card in the bar from the start.
      title: SheetTitle(title, widget: _cardTitle(d), centred: true),
      exits: SheetExits(onBack: flow.controller.closeDetailsInfo),
      padding: const EdgeInsets.fromLTRB(
        YiviSpace.x16,
        0,
        YiviSpace.x16,
        YiviSpace.x24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 18),
            child: Semantics(
              header: true,
              child: Text(
                title,
                key: heading,
                style: palette
                    .display(24, weight: FontWeight.w700)
                    .copyWith(height: 30 / 24, color: palette.text),
              ),
            ),
          ),
          DetailsInfoContent(info: info, kind: kind),
        ],
      ),
    );
  }
}

/// "{requestor} vraagt een van deze" (2.12): per claim the request allows
/// several values of, its name above the full list.
class AllowedValuesSection extends StatelessWidget {
  final String requestor;
  final List<Attribute> attributes;

  const AllowedValuesSection({
    super.key,
    required this.requestor,
    required this.attributes,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Column(
      key: const Key("add_details_one_of"),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 32 under the part above: its column keeps 16 (12 held sideways).
        SectionHeader(
          context.tr("share.addstep.asked_section", {"requestor": requestor}),
          top: YiviSpace.x16,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(YiviSpace.x16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: YiviSpace.x12,
              children: [
                for (final a in attributes)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.effectiveDisplayName,
                        style: attributeLabelStyle(context),
                      ),
                      Text(
                        joinOr(context, [
                          for (final v in allowedValues(a))
                            localizedAttributeText(context, v) ?? "",
                        ]),
                        style: attributeValueStyle(context, palette.text),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Step 3: "{kaartje} toevoegen", the issuance's offer, laid out as step 1
/// with the real values ([IssuanceOfferContent]). After "Add", and under
/// "Success" (sliding away as it comes in), the offer as it was: the
/// session has moved on by then.
class IssueOfferPage extends StatelessWidget {
  final IssueSheetFlow flow;
  final int sessionId;

  /// What the session shows now.
  final SessionView view;

  /// A tap waits for Go's answer.
  final bool awaiting;

  /// The flow as the page was built.
  final IssueFlowState state;

  const IssueOfferPage({
    super.key,
    required this.flow,
    required this.sessionId,
    required this.view,
    required this.awaiting,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final keys = flow.keys;
    final current = view is SessionOffer ? view.state : null;
    final offer =
        current ??
        (state.added != null || state.granted ? state.lastOffer : null);
    final cards = offer?.offeredCredentials ?? const <Credential>[];

    // Inside a request, a card whose value is not what the request needs
    // does not count: trying again comes first, adding it anyway second.
    // Nobody vouches for the issuer: adding is neutral, with "Issuer not
    // known to Yivi" above it.
    final offerState = issuanceOfferOf(
      cards,
      forRequest: flow.host.request,
      retryOnMismatch: true,
    );
    final sideways = useSheetColumns(context);
    // Where each card is in the fan: from there they fly into "Success"
    // (upright; sideways the pile is in the other column).
    final fanKeys = keys.fan(sessionId, cards.length);
    final grant = offer == null
        ? null
        : () {
            if (!sideways) IssuedFlight.capture(context, fanKeys);
            flow.controller.grant();
          };
    final risky = offerState.risky;
    // Under way from the tap on Add until "Success" covers the page: not
    // back to Add for a moment when Go's answer comes in.
    final busy = awaiting || state.granted;
    // "Success" comes in over this page: Add fades out and Success's button
    // in as the page slides over, as after the PIN, instead of taking the
    // place of Add at once.
    final covered = state.added != null;
    Widget fading(Widget page) => SheetButtonsFade(fade: covered, child: page);
    final action = switch (offerState.primary) {
      IssuancePrimary.addOther || IssuancePrimary.replaceOther => SheetAction(
        key: const Key("sheet_issue_add"),
        label: context.tr(
          offerState.primary == IssuancePrimary.replaceOther
              ? "share.offer.replace_anyway"
              : "share.offer.add_anyway",
        ),
        neutral: true,
        busy: busy,
        onTap: grant,
      ),
      IssuancePrimary.add || IssuancePrimary.addAnyway => SheetAction(
        key: const Key("sheet_issue_add"),
        label: issuanceAddLabel(context, cards.length),
        neutral: risky,
        // Under way once tapped, until "Success" comes in.
        busy: busy,
        onTap: grant,
      ),
    };
    final dontAdd = switch (offerState.link) {
      IssuanceLink.dontAdd => Center(
        child: TextLink(
          key: const Key("add_offer_dont_add"),
          label: context.tr("share.offer.dont_add"),
          onPressed: busy ? null : flow.close,
        ),
      ),
      null => null,
    };
    final align = sideways ? TextAlign.start : TextAlign.center;
    // Above the button: that the value differs from what was asked, or
    // that Yivi does not know the issuer; else nothing.
    final requestor = offerState.requestor?.name ?? "";
    final signing = flow.host.request?.type == SessionType.signature;
    final bottom = offerState.mismatched && offerState.link != null
        ? Text(
            context.tr(
              signing
                  ? "share.offer.other_value_sign"
                  : "share.offer.other_value",
              {"requestor": requestor},
            ),
            key: const Key("add_offer_warning"),
            textAlign: align,
            style: YiviPalette.of(context)
                .body(14, weight: FontWeight.w600)
                .copyWith(
                  height: 20 / 14,
                  color: YiviPalette.of(context).errorText,
                ),
          )
        : risky
        ? IssuanceUnknownIssuer(textAlign: align)
        : null;
    final ready = offer != null && cards.isNotEmpty;
    // The cards fan out as the offer is first shown, not when its page
    // comes back from under another.
    final arrive = ready && keys.firstFan(sessionId);
    Widget part(AddDataDetailsPart part) => IssuanceOfferContent(
      offer: offerState,
      part: part,
      titleKey: keys.title("issuance_$sessionId"),
      onIssuer: flow.controller.openIssuer,
      after: dontAdd,
      fanKeys: fanKeys,
      arrive: arrive,
    );
    final loading = _loading();
    // The title is the page's heading. Once it has scrolled under the bar,
    // the card is in the bar: its picture and name, or with several the
    // first's picture and how many.
    final first = cards.firstOrNull;
    final title = SheetTitle(
      context.tr("issuance.title"),
      widget: first == null
          ? null
          : SheetCardTitle(
              picture: CredentialCardArt(
                credential: first,
                width: SheetCardTitle.pictureWidth,
              ),
              name: cards.length > 1
                  ? context.tr("issuance.cards_count", {
                      "count": "${cards.length}",
                    })
                  : first.name,
            ),
      centred: true,
      reveal: SheetTitleReveal.under(keys.title("issuance_$sessionId")),
    );
    // Back declines this issuance: on the details again, to try again.
    final exits = SheetExits(onBack: flow.back);
    if (sideways) {
      return fading(
        SheetPage.split(
          title: title,
          exits: exits,
          action: action,
          // The warning stays with the button.
          bottom: bottom,
          // A phone held sideways: the card, the title and where it comes
          // from at the left with the button under them; the values at the
          // right.
          child: SheetSplit(
            key: ready ? const Key("sheet_issuance") : null,
            start: [if (ready) part(AddDataDetailsPart.start)],
            end: ready ? part(AddDataDetailsPart.end) : loading,
          ),
        ),
      );
    }
    return fading(
      SheetPage.scroll(
        title: title,
        exits: exits,
        padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
        action: action,
        bottom: bottom,
        // Longer than the room above the button: how many values are still
        // below, in a pill just above the button's band.
        overScroll: (controller, child) =>
            MoreCue(controller: controller, bottom: 0, child: child),
        child: !ready
            ? loading
            : KeyedSubtree(
                key: const Key("sheet_issuance"),
                child: part(AddDataDetailsPart.all),
              ),
      ),
    );
  }
}

/// OpenID4VCI's transaction code or authorization-code step ([step]), as a
/// page; or the wait while a pre-authorized code is granted. Back declines
/// the issuance.
class IssueOpenIdPage extends ConsumerWidget {
  final IssueSheetFlow flow;
  final SessionView step;
  final int sessionId;

  /// The issuer's login page in the browser was opened.
  final bool opened;

  const IssueOpenIdPage({
    super.key,
    required this.flow,
    required this.step,
    required this.sessionId,
    required this.opened,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    switch (step) {
      case SessionTxCode(:final state, :final parameters):
        return OpenID4VCIPreAuthTxCodeScreen(
          inSheet: true,
          sessionId: sessionId,
          issuedCredentials: state.offeredCredentialTypes ?? const [],
          transactionCodeParameters: parameters,
          onSubmit: ref
              .read(sessionFlowProvider(sessionId).notifier)
              .grantPreAuthorizedCode,
          onDismiss: flow.controller.dismissSession,
        );
      case SessionAuthCode(:final state, :final url):
        // The issuer's login in the browser: the website page of adding a
        // card, as for a card from a website.
        return IssueWebsiteStep(
          key: const Key("sheet_openid4vci_authcode"),
          title: context.tr("issuance.authorization_code.pending.title"),
          host: hostOf(url) ?? state.requestor.name,
          issuer: state.requestor.name,
          opened: opened,
          onOpen: () => flow.controller.openAuthorization(sessionId, url),
          onBack: flow.controller.dismissSession,
        );
      default:
        // Granted at once (by the session's flow); the next state follows.
        return SheetPage.scroll(
          title: SheetTitle(context.tr("issuance.title")),
          // Left by dragging its header down: no close button.
          exits: SheetExits(
            onBack: flow.controller.dismissSession,
            close: SheetClose.none,
          ),
          child: _loading(),
        );
    }
  }
}

/// The PIN for the issuance in the sheet, as a page of the sheet: the PIN
/// pad without the logo, under the sheet's bar.
class IssuePinPage extends StatelessWidget {
  final int sessionId;
  final VoidCallback onCancel;

  const IssuePinPage({
    super.key,
    required this.sessionId,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    // The pad fills the page and scales itself to it; it does not scroll.
    // It keeps clear of the home indicator itself (YiviPinScreen), so the
    // link under the keypad sits as low as on the full-screen PIN.
    return SheetPage.fill(
      // No title in the bar, as the other pages of the flow: the pad says
      // what the PIN is for.
      title: SheetTitle(
        context.tr("issuance.title"),
        reveal: const SheetTitleReveal.never(),
      ),
      // Left by dragging its header down: no close button.
      exits: SheetExits(onBack: onCancel, close: SheetClose.none),
      padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
      child: SessionPinPage(
        key: const Key("sheet_pin"),
        sessionId: sessionId,
        inSheet: true,
        onCancel: onCancel,
      ),
    );
  }
}

/// "Success": the added [cards], with the host's words and its way on.
class IssueSuccessPage extends StatelessWidget {
  final IssueSheetFlow flow;
  final List<Credential> cards;

  const IssueSuccessPage({super.key, required this.flow, required this.cards});

  /// The added card's width on "Success".
  static const double _receivedWidth = 298;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final host = flow.host;
    final keys = flow.keys;
    final offer = cards.isEmpty ? null : host.successOffer?.call(cards);
    if (offer != null) {
      return _SuccessOfferPage(card: cards.first, offer: offer);
    }
    final action = host.successAction(cards);
    final link = host.successLink?.call(cards);
    final linkText = link == null
        ? null
        : TextLink(key: link.key, label: link.label, onPressed: link.onTap);
    final sideways = useSheetColumns(context);
    final linkButton = linkText == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: YiviSpace.x8),
            // Under the words they go with: centred upright, at the start
            // of the column sideways.
            child: sideways
                ? Align(
                    alignment: AlignmentDirectional.centerStart,
                    // Its words flush with the text above (the link pads
                    // its tap area by 8).
                    child: Transform.translate(
                      offset: Offset(
                        Directionality.of(context) == TextDirection.rtl
                            ? 8
                            : -8,
                        0,
                      ),
                      child: linkText,
                    ),
                  )
                : Center(child: linkText),
          );
    // "Success" is the page's heading; the bar names it only once that has
    // scrolled away. The way on is the way out.
    final received = Center(
      child: SizedBox(
        // The card at about four fifths of the page's width (the success
        // picture is the card minus 48 of room for its check).
        width: _receivedWidth + 48,
        child: IssuanceReceived(
          cards: cards,
          cardKeys: keys.added(cards),
          // Straight from the offer, upright: its cards fly into the pile.
          flyIn: !flow.now.pinShown && !sideways,
        ),
      ),
    );
    final heading = Semantics(
      header: true,
      child: Text(
        context.tr("issuance.success_feedback.header"),
        key: keys.title("done_${cards.map((c) => c.hash).join("+")}"),
        style: palette.titleStep.copyWith(color: palette.text),
      ),
    );
    final text = Text(
      host.successText(cards),
      key: const Key("sheet_added_text"),
      style: palette.body(16).copyWith(height: 24 / 16),
    );
    final title = SheetTitle(
      context.tr("issuance.success_feedback.header"),
      reveal: SheetTitleReveal.under(
        keys.title("done_${cards.map((c) => c.hash).join("+")}"),
      ),
    );
    // A phone held sideways: "Success", the words and the way on at the
    // left; the card with its check at the right.
    if (sideways) {
      return SheetPage.split(
        title: title,
        exits: SheetExits(close: SheetClose.none),
        action: action,
        child: SheetSplit(
          start: [heading, text, ?linkButton],
          end: Column(
            key: const Key("sheet_added_values"),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [if (cards.isNotEmpty) received],
          ),
        ),
      );
    }
    return SheetPage.scroll(
      title: title,
      exits: SheetExits(close: SheetClose.none),
      padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
      action: action,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: YiviSpace.x16,
        children: [
          if (cards.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 90), child: received),
          DefaultTextStyle.merge(
            textAlign: TextAlign.center,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: YiviSpace.x16,
              children: [
                Center(child: heading),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: YiviSpace.x24,
                  ),
                  child: text,
                ),
              ],
            ),
          ),
          ?linkButton,
        ],
      ),
    );
  }
}

/// "Success" that leads on ([IssueSheetHost.successOffer]): the added
/// [card] as one row at the top ("Address added"), then a shield, the
/// offer's title, its text and why. Its buttons: the quiet way out at the
/// left, the way on at the right, as on every step.
class _SuccessOfferPage extends StatelessWidget {
  final Credential card;
  final IssueSuccessOffer offer;

  const _SuccessOfferPage({required this.card, required this.offer});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final action = offer.action;
    final buttons = SheetActionRow(
      primaryKey: action.key,
      primaryLabel: action.label,
      onPrimary: action.enabled ? action.onTap : null,
      primaryLeading: action.busy ? const Spinner.onButton() : null,
      secondaryKey: offer.later.key,
      secondaryLabel: offer.later.label,
      onSecondary: offer.later.enabled ? offer.later.onTap : null,
    );
    return SheetPage.scroll(
      key: const Key("sheet_success_offer"),
      title: SheetTitle(context.tr("issuance.success_feedback.header")),
      exits: SheetExits(close: SheetClose.none),
      padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
      bottom: buttons,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: YiviSpace.x8),
          SurfaceCard(
            key: const Key("sheet_success_offer_added"),
            padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
            child: Row(
              spacing: YiviSpace.x16,
              children: [
                ExcludeSemantics(
                  child: SizedBox(
                    width: 98,
                    height: 66,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: 0,
                          top: 8,
                          child: Transform.rotate(
                            angle: -0.035,
                            child: CredentialCardArt(
                              credential: card,
                              width: 88,
                            ),
                          ),
                        ),
                        const Positioned(
                          right: 0,
                          top: 0,
                          child: ReceivedCheck(size: 26),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr("secure.added", {"name": card.name}),
                        style: palette
                            .body(16, weight: FontWeight.w600)
                            .copyWith(color: palette.successTextInk),
                      ),
                      Text(
                        context.tr("secure.added_text"),
                        style: palette.rowSubtitle.copyWith(
                          color: palette.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: YiviSpace.x32),
          Center(
            child: ExcludeSemantics(
              child: IconSquare(
                icon: Icons.shield_outlined,
                fill: palette.infoSurface,
                ink: palette.link,
                size: 84,
                iconSize: 42,
                radius: 42,
              ),
            ),
          ),
          const SizedBox(height: YiviSpace.x16),
          Semantics(
            header: true,
            child: Text(
              offer.title,
              key: const Key("sheet_success_offer_title"),
              textAlign: TextAlign.center,
              style: palette.titleStep.copyWith(color: palette.text),
            ),
          ),
          const SizedBox(height: YiviSpace.x8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x8),
            child: Text(
              offer.text,
              textAlign: TextAlign.center,
              style: palette.body(16).copyWith(height: 24 / 16),
            ),
          ),
          const SizedBox(height: YiviSpace.x24),
          InsetGroup(
            dividerIndent: 50,
            children: [
              for (final (icon, text) in offer.reasons)
                MergeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: YiviSpace.x16,
                      vertical: YiviSpace.x12,
                    ),
                    child: Row(
                      spacing: YiviSpace.x12,
                      children: [
                        Icon(icon, size: 22, color: palette.link),
                        Expanded(child: Text(text, style: palette.body(15))),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: YiviSpace.x16),
        ],
      ),
    );
  }
}

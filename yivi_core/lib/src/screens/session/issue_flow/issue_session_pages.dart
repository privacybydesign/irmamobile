part of "issue_flow_pages.dart";

/// Step 3: "{kaartje} toevoegen", the issuance's offer, laid out as step 1
/// with the real values ([IssuanceOfferContent]). After "Add", and under
/// "Success" (sliding away as it comes in), the offer as it was: the
/// session has moved on by then.
class _IssueOfferPage extends StatelessWidget {
  final IssueSheetFlow flow;
  final int sessionId;

  /// What the session shows now.
  final SessionView view;

  /// A tap waits for Go's answer.
  final bool awaiting;

  /// The flow as the page was built.
  final IssueFlowState state;

  const _IssueOfferPage({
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
            // The issuer's logo goes along to the PIN, if there is one.
            DoneFlight.capture(context, logoKey: keys.offerLogo(sessionId));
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
          key: DisclosureKeys.offerDontAdd,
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
        ? ButtonReason(
            context.tr(
              signing
                  ? "share.offer.other_value_sign"
                  : "share.offer.other_value",
              {"requestor": requestor},
            ),
            textKey: DisclosureKeys.offerWarning,
            textAlign: align,
            size: 14,
          )
        : risky
        ? IssuanceUnknownIssuer(textAlign: align)
        : null;
    final ready = offer != null && cards.isNotEmpty;
    // The cards fan out as the offer is first shown, not when its page
    // comes back from under another.
    final arrive = ready && keys.firstFan(sessionId);
    final headingKey = keys.title("issuance_$sessionId");
    Widget part(AddDataDetailsPart part) => IssuanceOfferContent(
      offer: offerState,
      part: part,
      titleKey: headingKey,
      onIssuer: flow.controller.openIssuer,
      after: dontAdd,
      fanKeys: fanKeys,
      logoKey: keys.offerLogo(sessionId),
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
      reveal: SheetTitleReveal.under(headingKey),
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
        padding: EdgeInsets.symmetric(
          horizontal: SheetMetrics.of(context).side,
        ),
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
class _IssueOpenIdPage extends ConsumerWidget {
  final IssueSheetFlow flow;
  final SessionView step;
  final int sessionId;

  /// The issuer's login page in the browser was opened.
  final bool opened;

  const _IssueOpenIdPage({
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
      case SessionAuthCode(:final state, :final url, :final host):
        // The issuer's login in the browser: the website page of adding a
        // card, as for a card from a website.
        return IssueWebsiteStep(
          key: const Key("sheet_openid4vci_authcode"),
          title: context.tr("issuance.authorization_code.pending.title"),
          host: host,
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
class _IssuePinPage extends StatelessWidget {
  final int sessionId;
  final VoidCallback onCancel;

  const _IssuePinPage({required this.sessionId, required this.onCancel});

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

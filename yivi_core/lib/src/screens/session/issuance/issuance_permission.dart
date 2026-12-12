import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/session_state.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/i18n.dart";
import "../../../util/pushed_routes.dart";
import "../../../widgets/bars/action_bar.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/bars/compact_bar.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/credential_card/card_art/card_art_support.dart";
import "../../../widgets/layout/centred_max_width.dart";
import "../../add_data/add_data_details_content.dart";
import "../disclosure/more_cue.dart";
import "../layout/session_layout.dart";
import "../layout/session_scaffold.dart";
import "../models/issuance_view_model.dart";
import "../models/technical_details.dart";
import "../requestor/requestor_card.dart";
import "../requestor/requestor_trust_page.dart";
import "issuance_offer_content.dart";

/// The button that adds an offer of [count] cards.
String issuanceAddLabel(BuildContext context, int count) => count > 1
    ? context.tr("share.offer.add_many", {"count": "$count"})
    : context.tr("share.offer.add");

/// "{kaartje} toevoegen" as a page of its own, for an issuance that does
/// not start in a sheet (an issuer's link or QR code): the same content as
/// the question in the Change sheet ([IssuanceOfferContent]), with the full
/// screen's own bar and close button, and one button at the bottom. The
/// line saying where the cards come from opens the issuer's details in a
/// sheet on top.
///
/// Several cards are added together (an issuance is all or nothing), so
/// the button says how many. Inside a request ([forRequest]), a note warns
/// before adding a card whose value that request cannot use. For an issuer
/// Yivi does not know the button is neutral, with "Issuer not known to
/// Yivi" above it.
class IssuancePermission extends StatefulWidget {
  final VoidCallback onDismiss;
  final VoidCallback onGivePermission;
  final List<Credential> issuedCredentials;

  /// The request waiting underneath this issuance, if any.
  final SessionState? forRequest;

  /// The issuance itself, for the technical details under the issuer's
  /// details; none without it (tests).
  final SessionState? session;

  const IssuancePermission({
    super.key,
    required this.onDismiss,
    required this.onGivePermission,
    this.forRequest,
    this.session,
    required this.issuedCredentials,
  });

  @override
  State<IssuancePermission> createState() => _IssuancePermissionState();
}

class _IssuancePermissionState extends State<IssuancePermission> {
  /// The title has scrolled under the bar: the bar then shows its title.
  final _barTitleVisible = ValueNotifier(false);
  final _titleKey = GlobalKey(debugLabel: "issuance_title");

  /// The values' scroll: the pill says how many are still below.
  final _scroll = ScrollController();

  List<Credential> get _cards => widget.issuedCredentials;

  /// The full screen keeps "Add" for a card that does not count: it has
  /// no step to go back to.
  IssuanceOfferState get _offer => issuanceOfferOf(
    widget.issuedCredentials,
    forRequest: widget.forRequest,
    retryOnMismatch: false,
  );

  /// The issuer's page, while it is open: it goes when the request ends.
  final _routes = PushedRoutes();

  @override
  void dispose() {
    _barTitleVisible.dispose();
    _scroll.dispose();
    _routes.dispose();
    super.dispose();
  }

  void _openIssuer(TrustedParty issuer) {
    final session = widget.session;
    pushRequestorTrustPage(
      context: context,
      requestor: issuer,
      issuer: true,
      logoHeroTag: requestorLogoHeroTag(issuer),
      technicalDetails: session == null
          ? null
          : issuanceTechnicalDetailsOf(session, _cards, context.tr),
      routes: _routes,
    );
  }

  @override
  Widget build(BuildContext context) {
    final offer = _offer;
    final issuer = offer.issuer;
    final risky = offer.risky;
    Widget part(AddDataDetailsPart part) => IssuanceOfferContent(
      offer: offer,
      part: part,
      titleKey: _titleKey,
      onIssuer: issuer == null ? null : () => _openIssuer(issuer),
      note: _IssuanceMismatchNote.maybe(offer),
      // The cards fan out as the page comes in.
      arrive: true,
    );
    final button = _button(risky: risky);

    // Held sideways, and on a tablet: the card, the title and where it
    // comes from at the left with the button at its foot; the values at
    // the right.
    if (SessionLayout.of(context).split) {
      return SessionScaffold(
        wide: true,
        scrollsUnderBars: true,
        cornerClose: true,
        onDismiss: widget.onDismiss,
        // The body's own context sees the bars.
        body: Builder(
          builder: (context) => SidewaysLayout(
            panel: SessionPanel(
              key: const Key("issuance_panel"),
              top: part(AddDataDetailsPart.start),
              above: risky
                  ? const IssuanceUnknownIssuer(textAlign: TextAlign.start)
                  : null,
              action: button,
            ),
            content: MoreCue(
              controller: _scroll,
              bottom: MediaQuery.paddingOf(context).bottom,
              child: SessionPanelContent(
                scrollKey: const Key("issuance_scroll_view"),
                controller: _scroll,
                children: [part(AddDataDetailsPart.end)],
              ),
            ),
          ),
        ),
      );
    }

    final bar = ActionBar(
      above: risky ? const IssuanceUnknownIssuer() : null,
      actions: [button],
    );

    return SessionScaffold(
      appBarTitle: "issuance.title",
      scrollsUnderBars: true,
      // Once the title goes under the bar, the bar's title.
      barTitleVisibility: _barTitleVisible,
      edgeShown: _barTitleVisible,
      bottomNavigationBar: bar,
      onDismiss: widget.onDismiss,
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.depth == 0) {
            _barTitleVisible.value =
                headerUnderBar(context, _titleKey) ?? false;
          }
          return false;
        },
        child: BarInsetsBuilder(
          builder: (context, insets) => MoreCue(
            controller: _scroll,
            // The top of the bar's band: the pill sits just above it.
            bottom: insets.bottom,
            child: SingleChildScrollView(
              key: const Key("issuance_scroll_view"),
              controller: _scroll,
              padding:
                  insets +
                  const EdgeInsets.fromLTRB(
                    YiviSpace.x16,
                    YiviSpace.x16,
                    YiviSpace.x16,
                    YiviSpace.x24,
                  ),
              child: CentredMaxWidth(
                maxWidth: readableColumnWidth,
                child: part(AddDataDetailsPart.all),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The way on: add, neutral when Yivi does not know the issuer. No
  /// Cancel: the close button at the top declines.
  Widget _button({required bool risky}) {
    final label = issuanceAddLabel(context, _cards.length);
    if (risky) {
      return PillButton(
        key: const Key("bottom_bar_primary"),
        label: label,
        style: PillStyle.neutral,
        size: PillSize.large,
        onPressed: widget.onGivePermission,
      );
    }
    return PrimaryPillButton(
      key: const Key("bottom_bar_primary"),
      label: label,
      onPressed: widget.onGivePermission,
    );
  }
}

/// "This card doesn't count for {requestor}": inside a request, when an
/// offered card won't do for it, what they ask next to what the card has.
class _IssuanceMismatchNote extends StatelessWidget {
  final IssuanceMismatch miss;
  final String requestor;

  const _IssuanceMismatchNote({
    super.key,
    required this.miss,
    required this.requestor,
  });

  /// The note of [offer], if a card does not count for its request.
  static Widget? maybe(IssuanceOfferState offer) {
    final miss = offer.note;
    final requestor = offer.requestor;
    if (miss == null || requestor == null) return null;
    return _IssuanceMismatchNote(
      key: const Key("issuance_mismatch"),
      miss: miss,
      requestor: requestor.name,
    );
  }

  @override
  Widget build(BuildContext context) => _MismatchBox(
    head: context.tr("share.offer.other_value", {"requestor": requestor}),
    asks: context.tr("share.offer.asks", {"requestor": requestor}),
    asked:
        "${miss.attributeName} ${localizedAttributeText(context, miss.required) ?? ""}",
    has: context.tr("share.offer.has"),
    got:
        "${miss.attributeName} ${localizedAttributeText(context, miss.offered) ?? "–"}",
  );
}

/// "This card doesn't count for {requestor}", with what they ask and what
/// the card has under it, the card's value in red.
class _MismatchBox extends StatelessWidget {
  final String head;
  final String asks;
  final String asked;
  final String has;
  final String got;

  const _MismatchBox({
    required this.head,
    required this.asks,
    required this.asked,
    required this.has,
    required this.got,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    Widget row(String label, String value, {bool bad = false}) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: YiviSpace.x12,
      children: [
        Expanded(
          child: Text(
            label,
            style: palette.paragraphSmall.copyWith(
              height: 20 / 14,
              color: palette.heading,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: palette
                .body(14, weight: FontWeight.w700)
                .copyWith(
                  height: 20 / 14,
                  color: bad ? palette.errorText : palette.text,
                ),
          ),
        ),
      ],
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(
        YiviSpace.x16,
        YiviSpace.x12,
        YiviSpace.x16,
        YiviSpace.x12,
      ),
      decoration: ShapeDecoration(
        color: palette.errorSurface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: YiviSpace.x8,
        children: [
          Text(
            head,
            style: palette
                .body(15, weight: FontWeight.w700)
                .copyWith(height: 21 / 15, color: palette.errorText),
          ),
          row(asks, asked),
          row(has, got, bad: true),
        ],
      ),
    );
  }
}

/// "Issuer not known to Yivi", in red above the button when Yivi does not
/// know who gives the cards.
class IssuanceUnknownIssuer extends StatelessWidget {
  final TextAlign textAlign;

  const IssuanceUnknownIssuer({super.key, this.textAlign = TextAlign.center});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Text(
      context.tr("issuance.unknown_issuer"),
      key: const Key("issuance_unknown_issuer"),
      textAlign: textAlign,
      style: palette
          .body(15, weight: FontWeight.w600)
          .copyWith(color: palette.errorText, height: 20 / 15),
    );
  }
}

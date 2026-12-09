import "package:collection/collection.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/log_entry.dart";
import "../../../providers/irma_repository_provider.dart";
import "../../../providers/search_query_provider.dart";
import "../../../providers/wallet_cards_provider.dart";
import "../../../theme/yivi_motion.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/after_frame.dart";
import "../../../util/date_formatter.dart";
import "../../../util/i18n.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/bars/compact_bar.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/credential_card/attribute_groups/attribute_group.dart";
import "../../../widgets/credential_card/attribute_groups/attribute_value_formatting.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/credential_card/card_attribute_list.dart";
import "../../../widgets/credential_card/delete_credential_confirmation_dialog.dart";
import "../../../widgets/credential_card/instance_hint.dart";
import "../../../widgets/credential_card/models/credential_card_status.dart";
import "../../../widgets/feedback/app_toast.dart";
import "../../../widgets/layout/centred_max_width.dart";
import "../../../widgets/layout/two_pane.dart";
import "../../../widgets/surfaces/card_notice.dart";
import "../../../widgets/surfaces/surface_card.dart";
import "../../../widgets/text/section_header.dart";
import "../../add_data/add_data_sheet.dart";
import "../../session/issuance/issuer_source_line.dart";
import "../../session/issuance/sheet_card_title.dart";
import "../../session/requestor/requestor_card.dart";
import "../../session/requestor/requestor_trust_page.dart";
import "../card_transition/card_transition.dart";
import "../card_transition/card_transition_layer.dart";
import "../card_transition/open_card.dart";
import "../wallet/wallet_detail_scaffold.dart";
import "card_activity_section.dart";

/// The widest the card and its details are: any wider, on a tablet or a
/// phone held sideways, and they would stretch. The card transition lands
/// the card at this width too.
const _maxWidth = OpenCardLayer.detailsMaxWidth;

/// Full-screen detail of one card (credential instance).
///
/// Part of that card's [transition]: over the home screen from the tap on,
/// moved with the card while it opens and closes ([OpenCardLayer]).
class CredentialDetailScreen extends ConsumerStatefulWidget {
  final String hash;

  /// The field (a claim path key) a search found the card by: it is lit and
  /// brought into view.
  final String? found;

  /// The card transition it is part of.
  final CardTransition transition;

  const CredentialDetailScreen({
    required this.hash,
    required this.transition,
    this.found,
  });

  @override
  ConsumerState<CredentialDetailScreen> createState() =>
      _CredentialDetailScreenState();
}

class _CredentialDetailScreenState
    extends ConsumerState<CredentialDetailScreen> {
  late String _hash = widget.hash;

  /// Whether the card has scrolled away under the top bar: then a small
  /// one, its name and issuer show in the bar ([CompactBar]).
  final _scrolledPast = ValueNotifier(false);
  GlobalKey get _headerKey => widget.transition.cardKey;

  @override
  void dispose() {
    _scrolledPast.dispose();
    super.dispose();
  }

  /// Measured after the frame: during the scroll notification the card
  /// still has the position of the previous frame.
  bool _onScroll(ScrollNotification n) {
    final metrics = n.metrics;
    afterFrame(() {
      if (!mounted) return;
      // Once half the card is under the bar. Scrolled so far that the list
      // no longer builds the card, it is far under it.
      final under =
          headerUnderBar(context, _headerKey, part: 0.5) ??
          metrics.pixels > metrics.minScrollExtent;
      _scrolledPast.value = under;
    });
    return false;
  }

  void _close() => closeCardDetails(context, widget.transition);

  /// Another card of the type, picked in the siblings row: it is shown, and
  /// closing takes it to its own place.
  void _switch(String hash) {
    setState(() => _hash = hash);
    final transition = widget.transition;
    final snapshot = cardSnapshot(
      context,
      origin: transition.origin,
      hash: hash,
    );
    if (snapshot != null) transition.switchCard(hash, snapshot);
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final card = _watchCard(context, ref, _hash);
    final credential = card?.credential;
    final hintText = card?.hintTexts[_hash];

    final transition = widget.transition;
    return WalletDetailScaffold(
      transition: transition,
      closeKey: const Key("credential_detail_done"),
      // The small card and its name, centred, as in the add data details.
      titleBuilder: credential == null
          ? null
          : (context, opacity) => CompactBarDropIn(
              shown: _scrolledPast,
              bar: (t) => Opacity(
                key: const Key("credential_compact_bar"),
                opacity: (opacity * t).clamp(0.0, 1.0),
                child: SheetCardTitle(
                  picture: CredentialCardArt(
                    credential: credential,
                    width: SheetCardTitle.pictureWidth,
                  ),
                  name: credential.name,
                ),
              ),
            ),
      builder: (context, physics) {
        if (credential == null) return const SizedBox.shrink();
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = _cardWidth(constraints.maxWidth - 32);
            return NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: ListView(
                controller: transition.detailsScroll,
                // Pulling down at the top dismisses the page.
                physics: physics,
                padding: EdgeInsets.fromLTRB(
                  YiviSpace.x16,
                  padding.top + YiviAppBar.contentTop,
                  YiviSpace.x16,
                  padding.bottom + 32,
                ),
                children: [
                  Center(
                    child: Semantics(
                      button: true,
                      label: context.tr("wallet.detail.back_to_cards"),
                      child: GestureDetector(
                        onTap: _close,
                        // Just drawn: the transition moves it.
                        child: CredentialCardArt(
                          key: _headerKey,
                          credential: credential,
                          width: width,
                          hintText: hintText,
                        ),
                      ),
                    ),
                  ),
                  CentredMaxWidth(
                    maxWidth: _maxWidth,
                    child: _Details(
                      credential: credential,
                      // Only on the card the search found, not on a sibling
                      // picked after.
                      found: _hash == widget.hash ? widget.found : null,
                      siblings: card!.siblings,
                      hintTexts: card.hintTexts,
                      onSwitch: _switch,
                      // Its place in the list is gone: no way back.
                      onDeleted: transition.dismiss,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// The detail view of one card inside the detail pane of the tablet layout:
/// the same content as [CredentialDetailScreen], without the route
/// transition and the Done button.
class CredentialDetailPane extends ConsumerWidget {
  final String hash;

  /// Called with another card of the same type, picked in the siblings row.
  final ValueChanged<String> onSwitch;

  /// Called when the card was deleted.
  final VoidCallback onDeleted;

  /// See [CredentialDetailScreen.found].
  final String? found;

  const CredentialDetailPane({
    super.key,
    required this.hash,
    required this.onSwitch,
    required this.onDeleted,
    this.found,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final card = _watchCard(context, ref, hash);
    if (card == null) return const SizedBox.shrink();
    final credential = card.credential;
    final hintText = card.hintTexts[hash]!;
    // Held sideways the pane is low: the card shows small, beside its name,
    // instead of big above the details.
    final compact = usePhoneLandscape(context);
    final details = _Details(
      credential: credential,
      found: found,
      showTitle: !compact,
      siblings: card.siblings,
      hintTexts: card.hintTexts,
      onSwitch: onSwitch,
      onDeleted: onDeleted,
    );
    final padding = paneContentPadding(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // The room inside the padding, which is wider at a side panel: a
        // card any wider would be squeezed to fit, out of proportion.
        final width = _cardWidth(constraints.maxWidth - padding.horizontal);
        return ListView(
          key: Key("credential_detail_pane_$hash"),
          padding: padding,
          children: [
            if (compact)
              _CompactHeader(credential: credential, hintText: hintText)
            else
              Center(
                child: CredentialCardArt(
                  credential: credential,
                  width: width,
                  hintText: hintText,
                ),
              ),
            CentredMaxWidth(maxWidth: _maxWidth, child: details),
          ],
        );
      },
    );
  }
}

/// The card [hash] in the wallet, the cards of its type (itself among them)
/// and their instance hints by hash; null when it is gone.
({
  Credential credential,
  List<Credential> siblings,
  Map<String, String> hintTexts,
})?
_watchCard(BuildContext context, WidgetRef ref, String hash) {
  final cards = ref.watch(walletCardsProvider);
  final credential = cards.firstWhereOrNull((c) => c.hash == hash);
  if (credential == null) return null;
  final hints = ref.watch(instanceHintsProvider);
  final siblings = cards
      .where((c) => c.credentialId == credential.credentialId)
      .toList();
  return (
    credential: credential,
    siblings: siblings,
    hintTexts: instanceHintTexts(context, siblings, hints),
  );
}

/// The card's width in [room], at most [_maxWidth].
double _cardWidth(double room) => room.clamp(0.0, _maxWidth);

/// The card's name and issuer, its name in [size]; [centred] under the
/// card, at the start beside it.
class _Title extends StatelessWidget {
  final Credential credential;
  final double size;
  final bool centred;

  const _Title({
    required this.credential,
    required this.size,
    this.centred = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final align = centred ? TextAlign.center : TextAlign.start;
    return Column(
      crossAxisAlignment: centred
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            credential.name,
            textAlign: align,
            style: palette.display(size, weight: FontWeight.w700),
          ),
        ),
        // Who issued it, as the question whether to add it says: the logo
        // with its trust badge and the name; a button to the issuer's page.
        // No hero: the issuer's card further down has the page's own.
        IssuerSourceLine.issuer(
          key: const Key("credential_detail_issuer_line"),
          issuer: credential.issuer,
          centred: centred,
          onTap: () => pushRequestorTrustPage(
            context: context,
            requestor: credential.issuer,
            issuer: true,
          ),
        ),
      ],
    );
  }
}

/// The top of the detail pane on a phone held sideways: the card, 112
/// wide, with its name and issuer beside it.
class _CompactHeader extends StatelessWidget {
  final Credential credential;
  final String hintText;

  const _CompactHeader({required this.credential, required this.hintText});

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key("credential_detail_compact_header"),
      spacing: YiviSpace.x16,
      children: [
        CredentialCardArt(
          credential: credential,
          width: 112,
          hintText: hintText,
        ),
        Expanded(child: _Title(credential: credential, size: 20)),
      ],
    );
  }
}

class _Details extends ConsumerWidget {
  final Credential credential;
  final List<Credential> siblings;
  final Map<String, String> hintTexts;
  final ValueChanged<String> onSwitch;
  final VoidCallback onDeleted;

  /// Whether the details start with the card's name and issuer (not when a
  /// compact header above them shows those).
  final bool showTitle;

  /// See [CredentialDetailScreen.found].
  final String? found;

  const _Details({
    required this.credential,
    this.found,
    this.showTitle = true,
    required this.siblings,
    required this.hintTexts,
    required this.onSwitch,
    required this.onDeleted,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = YiviPalette.of(context);
    final lang = context.lang;
    final status = CredentialCardStatus(
      expiryDateUnix: credential.expiryDate,
      revoked: credential.revoked,
      batchInstanceCountsRemaining: credential.batchInstanceCountsRemaining,
      credentialId: credential.credentialId,
      issueUrl: credential.issueUrl,
      deprecated: credential.deprecated,
    );
    final format = _formatLabel(credential);
    final source = _sourceLabel(context, credential);
    final issued = credential.issuanceDate == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(credential.issuanceDate! * 1000);
    final canReobtain = (credential.issueUrl ?? "").isNotEmpty;
    final notice = _notice(context, status, lang);
    final canDelete = credential.credentialInstanceIds.isNotEmpty;
    final foundLabel = credential.attributes
        .firstWhereOrNull((a) => claimPathKey(a.claimPath) == found)
        ?.effectiveDisplayName;
    // Only a found field marks the typed words: without one the details do
    // not rebuild per letter typed in the list's field.
    final foundQuery = foundLabel == null
        ? ""
        : ref.watch(dataSearchProvider.select((s) => s.query));
    final sharable =
        credential.credentialInstanceIds.keys.any(
          (f) => f != CredentialFormat.idemix,
        )
        ? status.instanceCount
        : null;

    Widget heading(
      String key, {
      Map<String, String>? params,
      double below = 6,
    }) => SectionHeader(context.tr(key, params), below: below);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTitle) ...[
          const SizedBox(height: YiviSpace.x24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x4),
            child: _Title(credential: credential, size: 24, centred: true),
          ),
        ],
        // What is wrong with the card, if anything: one notice, no chips.
        // The field a search found is lit in Details itself.
        if (notice != null) ...[const SizedBox(height: 20), notice],
        if (siblings.length > 1) ...[
          heading(
            "wallet.detail.siblings",
            params: {"count": "${siblings.length}"},
          ),
          SizedBox(
            height: 81 + 6 + 10 + 4 + 16,
            // Opens with the card shown in view (a card picked here opens a
            // new pane): in the middle when the row has to scroll.
            child: _SiblingScroll(
              index: siblings.indexWhere((s) => s.hash == credential.hash),
              count: siblings.length,
              builder: (controller) => ListView.separated(
                controller: controller,
                scrollDirection: Axis.horizontal,
                itemCount: siblings.length,
                separatorBuilder: (_, _) => const SizedBox(width: YiviSpace.x8),
                itemBuilder: (context, i) {
                  final s = siblings[i];
                  final selected = s.hash == credential.hash;
                  return Semantics(
                    button: true,
                    selected: selected,
                    label: "${s.name}, ${hintTexts[s.hash] ?? ""}",
                    excludeSemantics: true,
                    child: GestureDetector(
                      onTap: () => onSwitch(s.hash),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: ShapeDecoration(
                              // Follows the card's corners, 5 points out (the
                              // gap and the ring).
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    CredentialCardArt.radiusFor(128) +
                                    const BorderRadius.all(Radius.circular(5)),
                                side: BorderSide(
                                  width: 2,
                                  color: selected
                                      ? palette.primary
                                      : Colors.transparent,
                                ),
                              ),
                            ),
                            child: CredentialCardArt(
                              credential: s,
                              width: 128,
                              hintText: hintTexts[s.hash],
                            ),
                          ),
                          const SizedBox(height: YiviSpace.x4),
                          // Under the card itself, not its ring (3 apart and
                          // 2 wide).
                          Container(
                            width: 136,
                            padding: const EdgeInsets.only(left: 5),
                            child: Text(
                              hintTexts[s.hash] ?? "",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: palette.body(12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
        heading("wallet.detail.details"),
        SurfaceCard(
          clipBehavior: Clip.antiAlias,
          // The rows keep their own room above and below (an iOS grouped
          // list).
          padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
          child: _FoundField(
            found: foundLabel == null ? null : found,
            builder: (key) => CardAttributeList(
              credential.attributes,
              credentialId: credential.credentialId,
              namespaced: credential.isMdoc,
              showDividers: true,
              grouped: true,
              found: foundLabel == null ? null : found,
              foundQuery: foundQuery,
              foundKey: key,
            ),
          ),
        ),
        if (sharable != null) ...[
          heading("credential.sharable"),
          SurfaceCard(
            clipBehavior: Clip.antiAlias,
            padding: const EdgeInsets.all(YiviSpace.x16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: YiviSpace.x8,
              children: [
                Text(
                  context.tr("credential.sharable_count", {
                    "count": "$sharable",
                  }),
                  // As the values in the details above.
                  style: attributeValueStyle(
                    context,
                    AttributeColors.of(context).value,
                  ),
                ),
                Text(
                  context.tr("wallet.detail.sharable_explanation"),
                  style: palette
                      .body(12)
                      .copyWith(color: palette.secondaryText),
                ),
              ],
            ),
          ),
        ],
        // Its summary line right under it, as a subtitle; the section
        // keeps the usual gap itself when there is none.
        heading("wallet.detail.activity", below: 2),
        CardActivitySection(credential: credential),
        // Who issued it, as the share screen shows who asks: the logo with
        // its trust badge and who vouches for it; the card opens its page.
        heading("wallet.detail.issued_by"),
        RequestorCard.compact(
          key: const Key("credential_detail_issuer"),
          requestor: credential.issuer,
          // The logo grows into the issuer's page and back. Its tag is this
          // page's own: the details can be on screen twice in a route
          // (turning to the side pane).
          logoHeroTag: (requestorLogoHeroTag(credential.issuer), context),
          onInfo: () => pushRequestorTrustPage(
            context: context,
            requestor: credential.issuer,
            issuer: true,
            logoHeroTag: (requestorLogoHeroTag(credential.issuer), context),
          ),
        ),
        heading("wallet.detail.about"),
        SurfaceCard(
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
          child: Column(
            children: [
              _validityRow(context, status, lang),
              if (issued != null)
                _AboutRow(
                  label: context.tr("wallet.detail.added"),
                  value: printableDate(issued, lang),
                ),
              _AboutRow(
                key: const Key("credential_detail_format"),
                valueKey: const Key("credential_detail_format_value"),
                label: context.tr("wallet.detail.format"),
                value: format,
              ),
              _AboutRow(
                label: context.tr("wallet.detail.card_design"),
                value: source,
              ),
            ],
          ),
        ),
        const SizedBox(height: YiviSpace.x24),
        // A card with a notice gets it again from the notice.
        if (canReobtain && !credential.deprecated && notice == null)
          PillButton(
            key: const Key("credential_detail_reobtain"),
            style: PillStyle.neutral,
            label: context.tr("credential.options.reobtain"),
            onPressed: () => obtainAgain(context, card: credential),
          ),
        if (canDelete)
          Padding(
            padding: const EdgeInsets.only(top: YiviSpace.x8),
            child: PillButton(
              key: const Key("credential_detail_delete"),
              style: PillStyle.danger,
              leading: Icon(
                Icons.delete_outline,
                color: palette.danger,
                size: 20,
              ),
              label: context.tr("credential.options.delete"),
              onPressed: () => _confirmDelete(context, ref),
            ),
          ),
      ],
    );
  }

  /// The notice under the card's name when something is wrong with it, or
  /// null. Revoked, then expired, then used up, then expiring, then few
  /// shares left. It offers to get the card again when Yivi can; else it
  /// sends the user back to the issuer, or says the type is no longer issued.
  Widget? _notice(
    BuildContext context,
    CredentialCardStatus status,
    String lang,
  ) {
    final expiry = status.expiryDate?.dateTime;
    final timeState = status.timeExpireState;
    final sharesState = status.instanceExpireState;
    final (
      CardNoticeTone tone,
      IconData icon,
      String title,
      bool usable,
    ) = switch (()) {
      _ when status.revoked => (
        CardNoticeTone.danger,
        Icons.block_rounded,
        context.tr("credential.notice.revoked"),
        false,
      ),
      _ when timeState == ExpireState.expired && expiry != null => (
        CardNoticeTone.danger,
        Icons.schedule_rounded,
        context.tr("credential.notice.expired", {
          "date": printableDayMonth(expiry, lang),
        }),
        false,
      ),
      _ when sharesState == ExpireState.expired => (
        CardNoticeTone.danger,
        Icons.schedule_rounded,
        context.tr("credential.notice.used_up"),
        false,
      ),
      _ when timeState == ExpireState.almostExpired && expiry != null => (
        CardNoticeTone.warning,
        Icons.schedule_rounded,
        isToday(expiry)
            ? context.tr("credential.notice.expires_today")
            : context.tr("credential.notice.expires", {
                "date": printableDayMonth(expiry, lang),
              }),
        true,
      ),
      _ when sharesState == ExpireState.almostExpired => (
        CardNoticeTone.warning,
        Icons.schedule_rounded,
        context.tr("credential.notice.few_left", {
          "count": "${status.instanceCount}",
        }),
        true,
      ),
      _ => (CardNoticeTone.warning, Icons.schedule_rounded, "", true),
    };
    if (title.isEmpty) return null;

    final reobtain = status.showReobtain;
    final issuer = {"issuer": credential.issuer.name};
    return CardNotice(
      key: const Key("credential_detail_notice"),
      tone: tone,
      icon: icon,
      title: title,
      message: reobtain
          ? null
          : status.deprecated
          ? context.tr("credential.deprecated")
          : usable
          ? context.tr("credential.notice.not_obtainable_usable", issuer)
          : context.tr("credential.notice.not_obtainable_unusable", issuer),
      messageKey: status.deprecated
          ? const Key("credential_detail_deprecated")
          : null,
      actionLabel: reobtain ? context.tr("credential.options.reobtain") : null,
      actionIcon: Icons.refresh_rounded,
      actionKey: const Key("credential_detail_reobtain"),
      onAction: () => obtainAgain(context, card: credential),
    );
  }

  /// The first row of About this card: until when it is valid, since when
  /// it is expired, or that it is revoked. Never tinted: the notice says
  /// what is wrong.
  Widget _validityRow(
    BuildContext context,
    CredentialCardStatus status,
    String lang,
  ) {
    final expiry = status.expiryDate?.dateTime;
    final (String label, String value) = status.revoked
        ? (context.tr("wallet.detail.status"), context.tr("credential.revoked"))
        : status.timeExpireState == ExpireState.expired && expiry != null
        ? (
            context.tr("wallet.detail.expired_on_label"),
            printableDate(expiry, lang),
          )
        : (
            context.tr("credential.valid_until"),
            expiry == null
                ? context.tr("wallet.detail.no_end_date")
                : printableDate(expiry, lang),
          );
    return _AboutRow(
      key: const Key("credential_detail_validity"),
      valueKey: const Key("credential_detail_validity_value"),
      label: label,
      value: value,
      first: true,
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    // Shown on the Data tab, once this page has closed.
    final toast = appToastFor(context, overTabBar: true);
    final message = context.tr("credential.options.delete_success");
    final deleted = await confirmAndDeleteCredential(
      context,
      ref.read(irmaRepositoryProvider),
      credential.credentialInstanceIds,
    );
    if (!deleted) return;
    onDeleted();
    toast(message);
  }
}

String _formatLabel(Credential c) {
  final formats = c.credentialInstanceIds.keys.toSet();
  return [
    if (formats.contains(CredentialFormat.idemix)) "Yivi (idemix)",
    if (formats.contains(CredentialFormat.sdjwtvc)) "SD-JWT VC",
    if (formats.contains(CredentialFormat.sdjwtVcdm)) "SD-JWT VCDM",
    if (formats.contains(CredentialFormat.msoMdoc)) "mdoc",
  ].join(", ");
}

String _sourceLabel(BuildContext context, Credential c) {
  final display = c.display;
  final key = (display?.svgTemplates.isNotEmpty ?? false)
      ? "credential_card.source.issuer_design"
      : (display?.backgroundColor != null || display?.backgroundImage != null)
      ? "credential_card.source.issuer_colours"
      : "credential_card.source.yivi";
  return context.tr(key);
}

/// Brings the field a search found the card by into view: once its route
/// has opened (a card from the list or grid), or right away in the detail
/// pane and for a card from the stack, which opens in place on a route that
/// is already open. A field an attribute group shows has no row of its own,
/// so nothing scrolls then.
class _FoundField extends StatefulWidget {
  final String? found;
  final Widget Function(GlobalKey key) builder;

  const _FoundField({required this.found, required this.builder});

  @override
  State<_FoundField> createState() => _FoundFieldState();
}

class _FoundFieldState extends State<_FoundField> {
  final _key = GlobalKey();

  @override
  void initState() {
    super.initState();
    _revealAfterOpening();
  }

  @override
  void didUpdateWidget(_FoundField old) {
    super.didUpdateWidget(old);
    if (old.found != widget.found) _revealAfterOpening();
  }

  void _revealAfterOpening() {
    if (widget.found == null) return;
    afterFrame(() {
      if (!mounted) return;
      // Opened from a card (the card transition): once the card is in its
      // place and the details' bar is there, so what scrolls under it goes
      // under the bar, as when scrolling by hand.
      final transition = CardTransitionScope.maybeOf(context)?.current.value;
      if (transition != null && transition.phase == TransitionPhase.opening) {
        final phase = transition.phaseListenable;
        void open() {
          if (phase.value == TransitionPhase.opening) return;
          phase.removeListener(open);
          if (mounted && phase.value == TransitionPhase.open) _reveal();
        }

        phase.addListener(open);
        return;
      }
      final opening = ModalRoute.of(context)?.animation;
      if (opening == null || opening.isCompleted) return _reveal();
      void done(AnimationStatus status) {
        if (!status.isCompleted) return;
        opening.removeStatusListener(done);
        if (mounted) _reveal();
      }

      opening.addStatusListener(done);
    });
  }

  void _reveal() {
    final row = _key.currentContext;
    if (row == null) return;
    final still = MediaQuery.disableAnimationsOf(context);
    Scrollable.ensureVisible(
      row,
      alignment: 0.3,
      duration: still ? Duration.zero : YiviMotion.page,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) => widget.builder(_key);
}

/// A row of About this card: the label at the start in grey, the value at
/// the end in the text colour, with a divider above all but the first.
class _AboutRow extends StatelessWidget {
  final String label;
  final String value;
  final Key? valueKey;
  final bool first;

  const _AboutRow({
    super.key,
    required this.label,
    required this.value,
    this.valueKey,
    this.first = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: first ? null : Border(top: BorderSide(color: palette.divider)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: LayoutBuilder(
            builder: (context, constraints) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: YiviSpace.x16,
              children: [
                // At most half the row: the value keeps room at large text.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth / 2,
                  ),
                  child: Text(
                    label,
                    style: palette
                        .body(15)
                        .copyWith(
                          height: 21 / 15,
                          color: palette.secondaryText,
                        ),
                  ),
                ),
                Expanded(
                  child: Text(
                    value,
                    key: valueKey,
                    textAlign: TextAlign.end,
                    style: palette
                        .body(15, weight: FontWeight.w600)
                        .copyWith(height: 21 / 15, color: palette.text),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The horizontal row of the cards of a type, opening with the one at
/// [index] in view: scrolled so it is in the middle when the row is wider
/// than its room.
class _SiblingScroll extends StatefulWidget {
  final int index;
  final int count;
  final Widget Function(ScrollController controller) builder;

  const _SiblingScroll({
    required this.index,
    required this.count,
    required this.builder,
  });

  /// One card in the row: 128, its ring (3 apart, 2 wide) on both sides.
  static const double _item = 128 + 10;
  static const double _gap = 8;

  @override
  State<_SiblingScroll> createState() => _SiblingScrollState();
}

class _SiblingScrollState extends State<_SiblingScroll> {
  ScrollController? _controller;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _controller ??= ScrollController(
        initialScrollOffset: _offset(constraints.maxWidth),
      );
      return widget.builder(_controller!);
    },
  );

  double _offset(double width) {
    const item = _SiblingScroll._item, gap = _SiblingScroll._gap;
    final total = widget.count * item + (widget.count - 1) * gap;
    final i = widget.index;
    if (i < 0 || total <= width) return 0;
    final start = i * (item + gap);
    // Already in view from the start: leave the row where it begins.
    if (start + item <= width) return 0;
    return (start + item / 2 - width / 2).clamp(0.0, total - width);
  }
}

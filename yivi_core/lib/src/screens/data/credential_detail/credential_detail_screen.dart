import "package:collection/collection.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/log_entry.dart";
import "../../../providers/data_search_provider.dart";
import "../../../providers/irma_repository_provider.dart";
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
import "../../../widgets/credential_card/attribute_list/pinned_path.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/credential_card/card_attribute_list.dart";
import "../../../widgets/credential_card/delete_credential_confirmation_dialog.dart";
import "../../../widgets/credential_card/instance_hint.dart";
import "../../../widgets/credential_card/models/credential_card_status.dart";
import "../../../widgets/feedback/app_toast.dart";
import "../../../widgets/layout/centred_max_width.dart";
import "../../../widgets/layout/column_page.dart";
import "../../../widgets/layout/column_stack.dart";
import "../../../widgets/surfaces/card_notice.dart";
import "../../../widgets/surfaces/surface_card.dart";
import "../../../widgets/text/section_header.dart";
import "../../add_data/add_data_sheet.dart";
import "../../home/pane_handoffs.dart";
import "../../home/widgets/home_tab.dart";
import "../../session/issuance/sheet_card_title.dart";
import "../../session/requestor/requestor_card.dart";
import "../../session/requestor/requestor_trust_page.dart";
import "../card_transition/card_origin.dart";
import "../card_transition/card_transition.dart";
import "../card_transition/card_transition_layer.dart";
import "../card_transition/open_card.dart";
import "../wallet/wallet_detail_scaffold.dart";
import "card_activity_section.dart";
import "credential_about.dart";

/// The widest the card and its details are: any wider, on a tablet or a
/// phone held sideways, and they would stretch. The card transition lands
/// the card at this width too.
const _maxWidth = detailsColumnWidth;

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
    // A page pushed from here moves beside the card's pane when the phone
    // turns sideways.
    return SubpageOwner(
      tab: transition.origin == CardOrigin.notification
          ? HomeTab.notifications
          : HomeTab.data,
      owner: ValueKey(_hash),
      child: WalletDetailScaffold(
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
              final width = _cardWidth(
                constraints.maxWidth - 2 * YiviSpace.pageSide,
              );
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
                    padding.bottom + YiviSpace.sectionGap,
                  ),
                  children: [
                    Center(
                      child: Semantics(
                        button: true,
                        // Which card it is, then what a tap does.
                        label:
                            "${credential.name}, "
                            "${context.tr("wallet.detail.back_to_cards")}",
                        child: GestureDetector(
                          onTap: _close,
                          // Just drawn: the transition moves it.
                          child: CredentialCardArt(
                            key: _headerKey,
                            credential: credential,
                            width: width,
                            hintText: hintText,
                            // As on its card on the Data tab: what is wrong with it.
                            problem: cardProblemOf(context, credential),
                            // All of it, as tall as its template.
                            tall: TallCard.whole,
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
      ),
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
    // A tablet has more room: the name larger, the card further down.
    final tablet = isTabletWindow(context);
    final details = _Details(
      credential: credential,
      found: found,
      showTitle: !compact,
      titleSize: tablet ? 28 : 24,
      roomy: tablet,
      siblings: card.siblings,
      hintTexts: card.hintTexts,
      onSwitch: onSwitch,
      onDeleted: onDeleted,
    );
    // Its own bar: once the card has gone half under it, the small card and
    // its name, as on the details page of a phone held upright.
    return ColumnPage(
      headerPart: 0.5,
      compactTitle: SheetCardTitle(
        picture: CredentialCardArt(
          credential: credential,
          width: SheetCardTitle.pictureWidth,
        ),
        name: credential.name,
      ),
      builder: (context, padding, headerKey) => LayoutBuilder(
        builder: (context, constraints) {
          // The room inside the padding, which is wider at a side panel: a
          // card any wider would be squeezed to fit, out of proportion.
          final width = _cardWidth(constraints.maxWidth - padding.horizontal);
          return ListView(
            key: Key("credential_detail_pane_$hash"),
            padding: tablet ? padding.copyWith(top: padding.top + 14) : padding,
            children: [
              if (compact)
                _CompactHeader(
                  key: headerKey,
                  credential: credential,
                  hintText: hintText,
                )
              else
                Center(
                  child: CredentialCardArt(
                    key: headerKey,
                    credential: credential,
                    width: width,
                    hintText: hintText,
                    // As on its card on the Data tab: what is wrong with it.
                    problem: cardProblemOf(context, credential),
                    tall: TallCard.whole,
                  ),
                ),
              CentredMaxWidth(maxWidth: _maxWidth, child: details),
            ],
          );
        },
      ),
    );
  }
}

/// The card [hash] in the wallet, the cards of its type (itself among them)
/// and their instance hints by hash; null when it is gone.
typedef _Card = ({
  Credential credential,
  List<Credential> siblings,
  Map<String, String> hintTexts,
});

_Card? _watchCard(BuildContext context, WidgetRef ref, String hash) {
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

/// What opens the issuer's page beside the details: the issuer's row.
const _issuerSource = "issuer";

/// The card's width in [room], at most [_maxWidth].
double _cardWidth(double room) => room.clamp(0.0, _maxWidth);

/// The card's name in [size]; [centred] under the card, at the start
/// beside it.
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
          container: true,
          child: Text(
            credential.name,
            textAlign: align,
            style: palette.display(size, weight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

/// The top of the detail pane on a phone held sideways: the card, 112
/// wide, with its name beside it.
class _CompactHeader extends StatelessWidget {
  final Credential credential;
  final String hintText;

  const _CompactHeader({
    super.key,
    required this.credential,
    required this.hintText,
  });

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
          // As on its card on the Data tab: what is wrong with it.
          problem: cardProblemOf(context, credential),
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

  /// Whether the details start with the card's name (not when a compact
  /// header above them shows it).
  final bool showTitle;

  /// The name's size there: 24, on a tablet's pane 28.
  final double titleSize;

  /// A tablet's pane: more room around the values and a taller issuer row.
  final bool roomy;

  /// See [CredentialDetailScreen.found].
  final String? found;

  const _Details({
    required this.credential,
    this.found,
    this.showTitle = true,
    this.titleSize = 24,
    this.roomy = false,
    required this.siblings,
    required this.hintTexts,
    required this.onSwitch,
    required this.onDeleted,
  });

  // Each part its own stop for a screen reader: in a list, an item's loose
  // texts are otherwise read as one block.
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      Semantics(explicitChildNodes: true, child: _body(context, ref));

  Widget _body(BuildContext context, WidgetRef ref) {
    final palette = YiviPalette.of(context);
    final lang = context.lang;
    final status = CredentialCardStatus(
      expiryDateUnix: credential.expiryDate,
      expired: credential.expired,
      expiresSoon: credential.expiresSoon,
      revoked: credential.revoked,
      batchInstanceCountsRemaining: credential.batchInstanceCountsRemaining,
      issueUrl: credential.issueUrl,
      deprecated: credential.deprecated,
    );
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
      double top = YiviSpace.x32,
      double below = SectionHeader.defaultBelow,
    }) => SectionHeader(context.tr(key, params), top: top, below: below);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTitle) ...[
          const SizedBox(height: YiviSpace.x24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x4),
            child: _Title(
              credential: credential,
              size: titleSize,
              centred: true,
            ),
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
            height: _siblingRowHeight,
            // Opens with the card shown in view (a card picked here opens a
            // new pane): in the middle when the row has to scroll.
            child: _SiblingScroll(
              index: siblings.indexWhere((s) => s.hash == credential.hash),
              count: siblings.length,
              builder: (controller) => ListView.separated(
                controller: controller,
                scrollDirection: Axis.horizontal,
                itemCount: siblings.length,
                separatorBuilder: (_, _) => const SizedBox(width: _siblingGap),
                itemBuilder: (context, i) {
                  final s = siblings[i];
                  final selected = s.hash == credential.hash;
                  return Semantics(
                    button: true,
                    selected: selected,
                    label: "${s.name}, ${hintTexts[s.hash] ?? ""}",
                    excludeSemantics: true,
                    container: true,
                    onTap: () => onSwitch(s.hash),
                    child: GestureDetector(
                      onTap: () => onSwitch(s.hash),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(_siblingRingGap),
                            decoration: ShapeDecoration(
                              // Follows the card's corners, the gap and
                              // the ring further out.
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    CredentialCardArt.radiusFor(_siblingWidth) +
                                    const BorderRadius.all(
                                      Radius.circular(_siblingRing),
                                    ),
                                side: BorderSide(
                                  width: _siblingRingWidth,
                                  color: selected
                                      ? palette.primary
                                      : Colors.transparent,
                                ),
                              ),
                            ),
                            child: CredentialCardArt(
                              credential: s,
                              width: _siblingWidth,
                              hintText: hintTexts[s.hash],
                            ),
                          ),
                          const SizedBox(height: YiviSpace.x4),
                          // Under the card itself, not its ring.
                          Container(
                            width: _siblingHintWidth,
                            padding: const EdgeInsets.only(left: _siblingRing),
                            child: Text(
                              hintTexts[s.hash] ?? "",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: palette.caption,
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
        // Right under the title it belongs with the title, 20 below it as
        // a notice; after a notice or the siblings a section's usual gap.
        heading(
          "wallet.detail.details",
          top: showTitle && notice == null && siblings.length <= 1
              ? 20
              : YiviSpace.x32,
        ),
        PinnedPathFrame(
          child: SurfaceCard(
            clipBehavior: Clip.antiAlias,
            // The rows keep their own room above and below (an iOS grouped
            // list); on a tablet more of it.
            padding: EdgeInsets.symmetric(
              horizontal: roomy ? 20 : YiviSpace.x16,
            ),
            child: _FoundField(
              found: foundLabel == null ? null : found,
              builder: (key) {
                final list = CardAttributeList(
                  credential.attributes,
                  credentialId: credential.credentialId,
                  namespaced: credential.isMdoc,
                  found: foundLabel == null ? null : found,
                  foundQuery: foundQuery,
                  foundKey: key,
                );
                return roomy ? AttributeRowRoom(room: 15, child: list) : list;
              },
            ),
          ),
        ),
        // Who issued it: a card that opens the issuer's page, as quiet as
        // a row of the activity under it. The page's logo hero tag is this page's
        // own: the details can be on screen twice in a route (turning to
        // the side pane).
        heading("wallet.detail.issuer"),
        Builder(
          builder: (context) {
            final tag = (requestorLogoHeroTag(credential.issuer), context);
            return KeyedSubtree(
              key: const Key("credential_detail_issuer"),
              child: RequestorCard(
                requestor: credential.issuer,
                logoHeroTag: tag,
                // Open beside the details.
                selected:
                    ColumnStack.maybeOf(context)?.isOpen(_issuerSource) ??
                    false,
                minHeight: roomy ? 76 : 0,
                onInfo: () => openSubpage(
                  context,
                  source: _issuerSource,
                  column: (_) => RequestorTrustPage(
                    requestor: credential.issuer,
                    issuer: true,
                    homeColumn: true,
                  ),
                  push: (handoff) => pushRequestorTrustPage(
                    context: context,
                    requestor: credential.issuer,
                    issuer: true,
                    logoHeroTag: tag,
                    wrap: handoff,
                  ),
                ),
              ),
            );
          },
        ),
        // Its summary line right under it, as a subtitle; the section
        // keeps the usual gap itself when there is none.
        heading("wallet.detail.activity", below: 0),
        CardActivitySection(credential: credential),
        // About this card: its validity, how often it can still be shared,
        // and the way to the technical details, as one card.
        heading("wallet.detail.about"),
        CredentialAboutCard(
          key: const Key("credential_detail_about"),
          credential: credential,
          status: status,
          sharesLeft: sharable,
        ),
        const SizedBox(height: YiviSpace.x24),
        // Always here, the same for a card with a notice.
        if (canReobtain && !credential.deprecated)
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
  /// shares left. A revoked or expired card Yivi can get again has the button
  /// for it; a card Yivi cannot get again sends the user back to the issuer,
  /// or says the type is no longer issued.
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
      // With the button too, a card that no longer works says so. (Used
      // up, the title already does.)
      message: reobtain
          ? (status.revoked || timeState == ExpireState.expired
                ? context.tr("credential.notice.unusable")
                : null)
          : status.deprecated
          ? context.tr("credential.deprecated")
          : usable
          ? context.tr("credential.notice.not_obtainable_usable", issuer)
          : context.tr("credential.notice.not_obtainable_unusable", issuer),
      messageKey: status.deprecated
          ? const Key("credential_detail_deprecated")
          : null,
      // A card that no longer works is got again right here, next to what
      // is wrong; the button at the end of the details is there as well.
      actionLabel: reobtain && (status.revoked || status.isExpired)
          ? context.tr("credential.options.reobtain")
          : null,
      actionIcon: Icons.refresh_rounded,
      actionKey: const Key("credential_detail_notice_reobtain"),
      onAction: () => obtainAgain(context, card: credential),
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
      final transition = CardTransitionScope.currentOf(context);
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
    Scrollable.ensureVisible(
      row,
      alignment: 0.3,
      duration: YiviMotion.duration(context, YiviMotion.page),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) => widget.builder(_key);
}

/// The row of the cards of a type: how wide a card is, the ring around it
/// (the gap to the card, its line, and the two together), and the gap to
/// the next card.
const _siblingWidth = 128.0;
const _siblingRingGap = 3.0;
const _siblingRingWidth = 2.0;
const _siblingRing = _siblingRingGap + _siblingRingWidth;
const _siblingGap = YiviSpace.x8;

/// The width of the hint under a card, with its indent of [_siblingRing].
const _siblingHintWidth = 136.0;

/// The row's height: the card (81 at its width), its ring above and below,
/// the gap to the hint, the hint's line (16) and 6 to spare.
const _siblingRowHeight = 81 + 2 * _siblingRing + YiviSpace.x4 + 16 + 6;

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
    const item = _siblingWidth + 2 * _siblingRing, gap = _siblingGap;
    final total = widget.count * item + (widget.count - 1) * gap;
    final i = widget.index;
    if (i < 0 || total <= width) return 0;
    final start = i * (item + gap);
    // Already in view from the start: leave the row where it begins.
    if (start + item <= width) return 0;
    return (start + item / 2 - width / 2).clamp(0.0, total - width);
  }
}

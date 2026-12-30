import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../models/credential.dart";
import "../../models/credential_store.dart";
import "../../models/nfc_credentials.dart";
import "../../providers/credential_store_provider.dart";
import "../../providers/credentials_provider.dart";
import "../../providers/email_linking_provider.dart";
import "../../providers/nfc_availability_provider.dart";
import "../../providers/pane_selection_provider.dart";
import "../../providers/preferences_provider.dart";
import "../../providers/wallet_cards_provider.dart";
import "../../search/credentials_search.dart";
import "../../theme/yivi_corners.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../theme/yivi_tone.dart";
import "../../util/adaptive_layout.dart";
import "../../util/after_frame.dart";
import "../../util/i18n.dart";
import "../../widgets/feedback/announced.dart";
import "../../widgets/feedback/dialog.dart";
import "../../widgets/feedback/spinner.dart";
import "../../widgets/input/search_input.dart";
import "../../widgets/sheet/sheet.dart";
import "../../widgets/surfaces/inset_group.dart";
import "../activity/activity_query_labels.dart";
import "../data/wallet/issuance_flight.dart";
import "../home/widgets/home_tab_top.dart";
import "../session/issue_flow/issue_flow_controller.dart";
import "../session/issue_flow/issue_sheet.dart";
import "add_data_row.dart";
import "email_linking.dart";
import "secure_app.dart";

/// Opens Add data: a sheet over the Data tab with every type of card the
/// user can add, and the whole of adding one inside it ([AddDataSheet]).
/// With [addNew] it opens straight on the details of that type. Without
/// [flyToDataTab] (opened from elsewhere than the Data tab), "Done" only
/// closes it. With [linking], [addNew] is the keyshare scheme's e-mail
/// type and the address is linked to the keyshare server: the sheet opens
/// on the address step.
Future<void> showAddDataSheet(
  BuildContext context, {
  CredentialDescriptor? addNew,
  bool flyToDataTab = true,
  bool linking = false,
}) => showSheet<void>(
  context: context,
  builder: (_) => AddDataSheet(
    key: const Key("add_data_sheet"),
    addNew: addNew,
    flyToDataTab: flyToDataTab,
    linking: linking,
  ),
);

/// "Get again" for a card in the app: the Add data sheet, straight on the
/// details of its type. The type is looked up in the credential store, or
/// else described by the [card] itself. Only offered for a card with an
/// issue URL.
Future<void> obtainAgain(
  BuildContext context, {
  required Credential card,
}) async {
  final issueUrl = card.issueUrl;
  assert(issueUrl != null && issueUrl.isNotEmpty, "No issue URL to add from");
  // Listened to while waiting, so the store stays loaded until it is there.
  final subscription = ProviderScope.containerOf(
    context,
    listen: false,
  ).listen(groupedCredentialStoreProvider.future, (_, _) {});
  List<CredentialStoreCategory>? store;
  try {
    store = await subscription.read();
  } catch (_) {
    // Without the store, the card describes its type.
  } finally {
    subscription.close();
  }
  if (!context.mounted) return;
  CredentialDescriptor? descriptor;
  for (final group in store ?? const <CredentialStoreCategory>[]) {
    for (final item in group.items) {
      if (item.credential.credentialId == card.credentialId) {
        descriptor = item.credential;
      }
    }
  }
  descriptor ??= CredentialDescriptor(
    credentialId: card.credentialId,
    name: card.name,
    issuer: card.issuer,
    category: null,
    image: card.image,
    attributes: const [],
    issueURL: issueUrl,
    isSingleton: card.isSingleton,
  );
  return showAddDataSheet(context, addNew: descriptor, flyToDataTab: false);
}

/// Add data as a sheet. Its root page is the list of what can be added, by
/// category. Tapping a type adds it in
/// the sheet, with the same steps as adding a card during a request
/// ([IssueSheet]): its details, proving it, the issuance. "Success" then
/// offers "Add more", back to the list, and "Done", which closes the sheet.
class AddDataSheet extends ConsumerStatefulWidget {
  final CredentialDescriptor? addNew;

  /// "Done" flies the new card into the Data tab, which is under the sheet.
  final bool flyToDataTab;

  /// Links the e-mail address being added to the keyshare server (see
  /// [showAddDataSheet]).
  final bool linking;

  const AddDataSheet({
    super.key,
    this.addNew,
    this.flyToDataTab = true,
    this.linking = false,
  });

  @override
  ConsumerState<AddDataSheet> createState() => _AddDataSheetState();
}

class _AddDataSheetState extends ConsumerState<AddDataSheet> {
  late final _config = IssueFlowConfig(
    linking: widget.linking,
    start: widget.addNew,
    // Opened on a card (obtained again, or the e-mail address to link):
    // it is known what is added, so straight to the step that proves it.
    skipDetails: widget.addNew != null,
  );
  final _keys = IssueSheetKeys();

  /// Whether the app had data before this sheet: the first card added here
  /// ends on the offer to secure the app (once).
  late final bool _hadCards;

  /// The first-card offer was shown on "Success": noted once.
  var _offerNoted = false;

  @override
  void initState() {
    super.initState();
    _hadCards = ref.read(hasCredentialsProvider);
  }

  IssueFlowController get _flow =>
      ref.read(issueFlowProvider(_config).notifier);

  /// The cards of the finished issuance, on "Success".
  List<Credential> get _added =>
      ref.read(issueFlowProvider(_config)).added ?? const <Credential>[];

  /// The name of the card just added with "Add more", noted on the list.
  String? _justAdded;

  /// The list page, kept as one widget: the flow's changes (an issuance,
  /// the PIN, a website opened) rebuild this State, not the list.
  Widget? _listPage;
  String? _listPageFor;

  /// What is typed in the search. Kept here, not on the list page: a step
  /// further than the details drops the list page, and coming back to it
  /// the search is still there.
  final _search = TextEditingController();

  Widget get _list {
    if (_listPage == null || _listPageFor != _justAdded) {
      _listPageFor = _justAdded;
      _listPage = _AddDataListPage(
        justAdded: _justAdded,
        search: _search,
        onOpen: _open,
      );
    }
    return _listPage!;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Linking: the sheet goes and the disclosure that shares the address
  /// with MijnYivi comes up, as the issuance gave way to it before.
  bool _succeeded(List<Credential> cards) {
    if (!widget.linking) return false;
    final root = Navigator.of(context, rootNavigator: true).context;
    closeIssueSheet(context, ref, _config);
    shareEmailWithKeyshare(root);
    return true;
  }

  /// "Success" that leads on to securing the app, while linking is offered
  /// and nothing is linked yet: after an e-mail card, to use that address
  /// (no new code); after the first card added in the app, once. Not while
  /// linking already, and not for several cards at once.
  IssueSuccessOffer? _successOffer(List<Credential> cards) {
    final kind = secureOfferFor(
      cards: cards,
      linking: widget.linking,
      available: ref.read(emailLinkAvailableProvider),
      hadCards: _hadCards,
      // Shown on this "Success" already counts as not shown before.
      shownBefore: ref.read(secureOfferShownProvider) && !_offerNoted,
    );
    switch (kind) {
      case null:
        return null;
      case SecureOfferKind.emailCard:
        final card = cards.single;
        return emailCardOffer(
          context,
          card,
          onSecure: () => _secureWith(card),
          onNotNow: _done,
        );
      case SecureOfferKind.firstCard:
        if (!_offerNoted) {
          _offerNoted = true;
          ref.read(preferencesProvider).secureOfferShown.set(true);
        }
        return firstCardOffer(context, onSecure: _secure, onNotNow: _done);
    }
  }

  /// Secure your app after the first card: the sheet goes, and securing
  /// opens (an address to type, or one of the e-mail cards in the app).
  void _secure() {
    final root = Navigator.of(context, rootNavigator: true).context;
    closeIssueSheet(context, ref, _config);
    secureApp(root);
  }

  /// Secure your app with the e-mail card just added: the sheet goes and
  /// the disclosure that links that address comes up.
  void _secureWith(Credential card) {
    final root = Navigator.of(context, rootNavigator: true).context;
    closeIssueSheet(context, ref, _config);
    shareEmailWithKeyshare(root, prefer: card.hash);
  }

  IssueSuccessLink _successLink(List<Credential> cards) => (
    key: const Key("sheet_add_more"),
    label: context.tr("data.add.add_more"),
    onTap: _addMore,
  );

  /// "Add more": the card is in the app already; back to the list, which
  /// says so.
  void _addMore() {
    final cards = _added;
    setState(() {
      _justAdded = cards.length == 1 ? cards.single.name : null;
      _flow.showRoot();
    });
  }

  /// "Done": the sheet closes on the Data tab while the new card flies from
  /// "Success" into the first slot (on a tablet into the held list, and
  /// then opens in the details). A phone held sideways: the card opens in
  /// the pane instead.
  void _done() {
    final cards = _added;
    if (!widget.flyToDataTab) {
      // Opened over another page: the card is in the app, nothing flies.
    } else if (useHomePanes(context) && !isTabletWindow(context)) {
      final first = ref.read(walletCardsProvider).firstOrNull;
      if (first != null &&
          cards.any((c) => c.credentialId == first.credentialId)) {
        ref.read(selectedCardProvider.notifier).select(first.hash);
      }
    } else {
      IssuanceFlight.startFirstOf(
        context,
        received: cards,
        sources: _keys.added(cards),
        curtain: false,
      );
    }
    // On "Success" while the sheet goes.
    closeIssueSheet(context, ref, _config);
  }

  // ---------- the list ----------

  /// Explains that the credential cannot be loaded because the device has
  /// no NFC hardware.
  void _showNfcUnsupportedDialog() {
    showNoticeDialog(
      context,
      icon: const ToneDisc(icon: Icons.nfc_rounded, tone: YiviTone.warning),
      titleKey: "data.add.nfc_unsupported.title",
      messageKey: "data.add.nfc_unsupported.body",
    );
  }

  void _open(CredentialStoreItem item, {required bool nfcBlocked}) {
    if (nfcBlocked) {
      _showNfcUnsupportedDialog();
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _justAdded = null);
    _flow.open(item.credential);
  }

  @override
  Widget build(BuildContext context) {
    // The flow's changes build the sheet again, as its pages follow them.
    ref.watch(issueFlowProvider(_config));
    return IssueSheet(
      config: _config,
      keys: _keys,
      host: IssueSheetHost.standalone(
        context,
        onDone: _done,
        successLink: _successLink,
        successOffer: _successOffer,
        onSucceeded: _succeeded,
      ),
      rootKey: "list",
      root: _list,
    );
  }
}

/// The root page of Add data: what can be added, by category. Its own
/// widget, so the flow's changes don't rebuild it, and the rows are built as
/// they scroll into view.
class _AddDataListPage extends ConsumerStatefulWidget {
  /// The name of the card just added with "Add more", noted at the top.
  final String? justAdded;

  /// The search, owned by the sheet so it outlives this page.
  final TextEditingController search;
  final void Function(CredentialStoreItem item, {required bool nfcBlocked})
  onOpen;

  const _AddDataListPage({
    required this.justAdded,
    required this.search,
    required this.onOpen,
  });

  @override
  ConsumerState<_AddDataListPage> createState() => _AddDataListPageState();
}

/// The search: a field at the top of the list, as on the Data tab, that
/// scrolls away with it. A tap puts the field in the bar to type in; it goes
/// back once it is empty and left.
class _AddDataListPageState extends ConsumerState<_AddDataListPage> {
  TextEditingController get _search => widget.search;
  final _focus = FocusNode();

  /// The field is in the bar.
  late bool _inBar = _search.text.isNotEmpty;

  /// The gap under the list's field.
  static const _fieldGap = YiviSpace.x12;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_leaveBar);
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _toBar() {
    setState(() => _inBar = true);
    afterFrame(_focus.requestFocus);
  }

  /// Out of the bar once left empty.
  void _leaveBar() {
    if (!_focus.hasFocus && _search.text.trim().isEmpty && _inBar) {
      setState(() => _inBar = false);
    }
  }

  /// Whether [item] matches [query], already [normaliseForSearch]ed.
  static bool _matches(CredentialStoreItem item, String query) {
    if (query.isEmpty) return true;
    final credential = item.credential;
    return normaliseForSearch(credential.name).contains(query) ||
        normaliseForSearch(credential.issuer.name).contains(query);
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final storeItems = ref.watch(groupedCredentialStoreProvider);
    final owned = ref.watch(cardTypesInAppProvider);

    // Treat the device as NFC-capable while the check is loading or if it
    // fails: greying out a credential the user can actually obtain is worse
    // than showing it normally. Only a confirmed "no NFC chip" result greys
    // out the NFC-requiring credentials.
    final nfcAvailable = ref.watch(nfcAvailableProvider).value ?? true;

    String title(CredentialStoreCategory group) => switch (group.source) {
      CredentialStoreSource.staging => context.tr("data.add.staging"),
      CredentialStoreSource.demo => context.tr("data.add.demo"),
      _ => group.category,
    };

    final landscape = useSheetColumns(context);
    final securesApp = ref.watch(emailLinkAvailableProvider);
    Widget row(CredentialStoreItem item) {
      final blocked =
          !nfcAvailable && credentialRequiresNfc(item.credential.credentialId);
      return AddDataRow(
        item: item,
        nfcBlocked: blocked,
        owned: owned.contains(item.credential.credentialId),
        securesApp: securesApp && isEmailCard(item.credential.credentialId),
        onTap: () => widget.onOpen(item, nfcBlocked: blocked),
      );
    }

    final List<Widget> body = switch (storeItems) {
      AsyncLoading() => const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 80),
            child: Center(child: Spinner()),
          ),
        ),
      ],
      AsyncError(error: final error) => [
        _inset(
          SliverToBoxAdapter(
            child: Text(
              error.toString(),
              style: palette.paragraphSmall.copyWith(color: palette.danger),
            ),
          ),
        ),
      ],
      AsyncData(value: final value) => () {
        final query = normaliseForSearch(_search.text.trim());
        final groups = [
          for (final group in value)
            (group, group.items.where((i) => _matches(i, query)).toList()),
        ].where((g) => g.$2.isNotEmpty).toList();
        return [
          // Said to a screen reader as the results settle.
          SliverToBoxAdapter(
            key: const ValueKey("announced_results"),
            child: Announced(
              text: query.isEmpty
                  ? null
                  : groups.isEmpty
                  ? context.tr("data.add.no_results", {
                      "query": _search.text.trim(),
                    })
                  : activityResults(
                      context,
                      groups.fold(0, (n, g) => n + g.$2.length),
                    ),
            ),
          ),
          if (groups.isEmpty)
            _inset(
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: YiviSpace.x24),
                  child: Text(
                    context.tr("data.add.no_results", {
                      "query": _search.text.trim(),
                    }),
                    key: const Key("add_data_no_results"),
                    textAlign: TextAlign.center,
                    style: palette.rowTitle.copyWith(color: palette.heading),
                  ),
                ),
              ),
            ),
          // A phone held sideways: each type a card of its own, two side by
          // side, under the category's name.
          if (landscape)
            for (final (n, (group, items)) in groups.indexed)
              _inset(
                SliverMainAxisGroup(
                  slivers: [
                    // The first close under the search field; the others 32
                    // under the grid before (12 and its last row's 8).
                    if (title(group).isNotEmpty)
                      SliverToBoxAdapter(
                        child: InsetGroupHeader(
                          title(group),
                          top: n == 0 ? YiviSpace.x4 : YiviSpace.x12,
                        ),
                      ),
                    SliverPadding(
                      padding: const EdgeInsets.only(bottom: YiviSpace.x12),
                      sliver: SliverList.builder(
                        itemCount: (items.length + 1) ~/ 2,
                        itemBuilder: (context, r) => Padding(
                          padding: const EdgeInsets.only(bottom: YiviSpace.x8),
                          child: IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: YiviSpace.x8,
                              children: [
                                for (final i in [2 * r, 2 * r + 1])
                                  Expanded(
                                    child: i < items.length
                                        ? InsetGroupTile(child: row(items[i]))
                                        : const SizedBox.shrink(),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              )
          else
            for (final (n, (group, items)) in groups.indexed)
              SliverInsetGroup(
                // A credential without a category (irmago marshals it
                // `omitempty`) gets no header.
                header: title(group).isEmpty ? null : title(group),
                // The first 24 under the search field (with its gap), as
                // the Activity tab's first day under its field; the others
                // 32 under the list before.
                headerTop: n == 0 && !_inBar && widget.justAdded == null
                    ? YiviSpace.x24 - _fieldGap
                    : YiviSpace.x32,
                fullWidth: true,
                dividerIndent: AddDataRow.dividerIndent,
                itemCount: items.length,
                itemBuilder: (context, i) => row(items[i]),
              ),
        ];
      }(),
    };

    final justAdded = widget.justAdded;
    return SheetPage.scroll(
      title: SheetTitle(
        context.tr("data.add.title"),
        widget: _inBar
            ? SearchInput(
                fieldKey: const Key("add_data_search_bar"),
                hintKey: "data.add.search",
                controller: _search,
                focusNode: _focus,
                height: SearchInput.barHeight,
                onChanged: (_) => setState(() {}),
              )
            : null,
      ),
      // The close button at the top right on a phone held upright, as in
      // other sheets; on a tablet and a phone held sideways at the top left,
      // where the pages after this one keep the top right for the way on.
      exits: SheetExits(
        close: useFormSheet(context) || usePhoneLandscape(context)
            ? SheetClose.start
            : SheetClose.end,
      ),
      // The list's bands run from edge to edge; the rest keeps 16 from it
      // ([_inset]).
      slivers: [
        // In the bar while searching, as the Data tab's: then not here.
        if (!_inBar)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              SheetMetrics.of(context).side,
              0,
              SheetMetrics.of(context).side,
              _fieldGap,
            ),
            sliver: SliverToBoxAdapter(
              child: HomeTabSearchField(
                key: const Key("add_data_search"),
                hint: context.tr("data.add.search"),
                onTap: _toBar,
              ),
            ),
          ),
        if (justAdded != null)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              SheetMetrics.of(context).side,
              0,
              SheetMetrics.of(context).side,
              YiviSpace.x16,
            ),
            sliver: SliverToBoxAdapter(
              child: Semantics(
                liveRegion: true,
                child: Container(
                  key: const Key("add_data_added_note"),
                  padding: const EdgeInsets.symmetric(
                    horizontal: YiviSpace.x16,
                    vertical: YiviSpace.x12,
                  ),
                  decoration: ShapeDecoration(
                    color: palette.successSurface,
                    shape: const RoundedRectangleBorder(
                      borderRadius: YiviCorners.cardRadius,
                    ),
                  ),
                  child: Row(
                    spacing: YiviSpace.x8,
                    children: [
                      Icon(
                        Icons.check_rounded,
                        size: 18,
                        color: palette.successInk,
                      ),
                      Expanded(
                        child: Text(
                          context.tr("data.add.added_more", {
                            "name": justAdded,
                          }),
                          style: palette
                              .body(14, weight: FontWeight.w600)
                              .copyWith(color: palette.successPillInk),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ...body,
      ],
    );
  }

  /// [sliver] 16 from the sides, as all but the list's bands.
  Widget _inset(Widget sliver) => SliverPadding(
    padding: EdgeInsets.symmetric(horizontal: SheetMetrics.of(context).side),
    sliver: sliver,
  );
}

import "package:collection/collection.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart" hide Notification;

import "../../models/notification.dart";
import "../../providers/credential_store_provider.dart";
import "../../providers/irma_repository_provider.dart";
import "../../providers/pane_selection_provider.dart";
import "../../providers/wallet_cards_provider.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/adaptive_layout.dart";
import "../../util/i18n.dart";
import "../../widgets/bars/title_scroll_edge.dart";
import "../../widgets/feedback/app_toast.dart";
import "../../widgets/feedback/spinner.dart";
import "../../widgets/layout/tab_layout.dart";
import "../../widgets/layout/two_pane.dart";
import "../../widgets/surfaces/row_highlight.dart";
import "../../widgets/text/translated_text.dart";
import "../add_data/add_data_sheet.dart";
import "../data/card_transition/card_origin.dart";
import "../data/card_transition/card_transition_layer.dart";
import "../data/card_transition/open_card.dart";
import "../data/credential_detail/credential_detail_screen.dart";
import "../home/widgets/empty_pictures.dart";
import "../home/widgets/empty_tab.dart";
import "../home/widgets/home_tab.dart";
import "notifications_provider.dart";
import "widgets/no_notifications.dart";
import "widgets/notification_card.dart";
import "widgets/yivi_dismissible.dart";

class NotificationsTab extends ConsumerStatefulWidget {
  @override
  ConsumerState<NotificationsTab> createState() => _NotificationsTabState();
}

class _NotificationsTabState extends ConsumerState<NotificationsTab> {
  /// The notifications read since the tab was opened: they stay under
  /// "New" until it is left.
  final _readHere = <String>{};

  void _onNotificationTap(
    Notification notification,
    BuildContext pictureContext,
  ) {
    if (!notification.read) _readHere.add(notification.id);
    ref.read(notificationsProvider.notifier).markRead(notification.id);

    // The card itself when it is still in the wallet, else another card of
    // its type, else Add data on the type.
    final cards = ref.read(walletCardsProvider);
    final card =
        cards.firstWhereOrNull((c) => c.hash == notification.credentialHash) ??
        cards.firstWhereOrNull(
          (c) => c.credentialId == notification.credentialTypeId,
        );
    if (card != null && useHomePanes(context)) {
      ref.read(selectedNotificationCardProvider.notifier).select(card.hash);
      ref.read(selectedNotificationProvider.notifier).select(notification.id);
      return;
    }
    if (card != null) {
      openCard(pictureContext, card, origin: CardOrigin.notification);
      return;
    }
    _addAgain(notification.credentialTypeId);
  }

  /// No card of the type is left: Add data, on the type, when the store
  /// still offers it; else a toast says so.
  Future<void> _addAgain(String credentialTypeId) async {
    final toast = appToastFor(context, overTabBar: true);
    // Listened to while waiting, so the store stays loaded until it is there.
    final subscription = ref.listenManual(
      groupedCredentialStoreProvider,
      (_, _) {},
    );
    List<CredentialStoreCategory> store = const [];
    try {
      store = await ref.read(groupedCredentialStoreProvider.future);
    } catch (_) {
      // Without the store there is nothing to add it from.
    } finally {
      subscription.close();
    }
    if (!mounted) return;
    final descriptor = store
        .expand((group) => group.items)
        .map((item) => item.credential)
        .firstWhereOrNull((c) => c.credentialId == credentialTypeId);
    if (descriptor == null) {
      toast(context.tr("notifications.card_gone"));
      return;
    }
    showAddDataSheet(context, addNew: descriptor, flyToDataTab: false);
  }

  /// The card the detail pane shows: the picked one, or that of the newest
  /// notification about a card in the wallet.
  String? _paneHash(List<Notification> notifications) {
    final cards = ref.watch(walletCardsProvider);
    bool inWallet(String? hash) => cards.any((c) => c.hash == hash);
    final selected = ref.watch(selectedNotificationCardProvider);
    return inWallet(selected)
        ? selected
        : notifications.map((n) => n.credentialHash).firstWhereOrNull(inWallet);
  }

  /// The notification whose card the detail pane shows: the one picked,
  /// else the first about that card.
  String? _paneNotificationId(List<Notification> notifications, String? hash) {
    if (hash == null) return null;
    bool about(Notification n) => n.credentialHash == hash;
    final picked = ref.watch(selectedNotificationProvider);
    final match =
        notifications.firstWhereOrNull((n) => n.id == picked && about(n)) ??
        notifications.firstWhereOrNull(about);
    return match?.id;
  }

  /// The tablet layout: the notifications next to the card the picked one
  /// is about (that of the newest notification until the user picks one).
  Widget _withDetailPane(Widget list, String? hash) {
    final palette = YiviPalette.of(context);
    final selection = ref.read(selectedNotificationCardProvider.notifier);
    return TwoPane(
      list: list,
      detail: hash == null
          ? null
          : CredentialDetailPane(
              key: ValueKey(hash),
              hash: hash,
              onSwitch: selection.select,
              onDeleted: () => selection.select(null),
            ),
      placeholder: Center(
        child: Icon(
          Icons.notifications_none_rounded,
          size: 64,
          color: palette.faint,
        ),
      ),
    );
  }

  /// The notifications under "New" and "Earlier", each a white band of
  /// rows from edge to edge. What was read during this visit stays under
  /// "New" until the tab is left, so a row does not jump away under the
  /// finger (or under the card that flies back to it).
  List<Widget> _sections(List<Notification> notifications, String? openId) {
    final palette = YiviPalette.of(context);
    bool isNew(Notification n) => !n.read || _readHere.contains(n.id);
    final bandEdge = palette.isDark
        ? BorderSide.none
        : BorderSide(color: palette.divider);
    return [
      for (final (titleKey, rows) in [
        ("notifications.new", notifications.where(isNew).toList()),
        ("notifications.earlier", notifications.whereNot(isNew).toList()),
      ])
        if (rows.isNotEmpty) ...[
          Padding(
            // On a tablet, with more room, 32 above.
            padding: EdgeInsets.fromLTRB(
              YiviSpace.x16,
              isTabletWindow(context) ? YiviSpace.x32 : YiviSpace.x16,
              YiviSpace.x16,
              10,
            ),
            child: Semantics(
              header: true,
              container: true,
              child: TranslatedText(
                titleKey,
                maxLines: 1,
                style: palette.display(18).copyWith(height: 24 / 18),
              ),
            ),
          ),
          RowHighlightGroup(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: palette.surface,
                border: Border(top: bandEdge, bottom: bandEdge),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, notification) in rows.indexed)
                    RowHighlightSlot(
                      index: i,
                      child: YiviDismissible(
                        key: Key(notification.id),
                        onDismissed: () => _onNotificationDismiss(notification),
                        child: NotificationCard(
                          notification: notification,
                          selected: notification.id == openId,
                          divider: i < rows.length - 1,
                          onTap: (pictureContext) =>
                              _onNotificationTap(notification, pictureContext),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
    ];
  }

  void _onNotificationDismiss(Notification notification) {
    ref.read(notificationsProvider.notifier).dismiss(notification.id);
  }

  /// A pull to refresh: irmago looks at the cards again and sends the list
  /// when it changed.
  void _onRefresh() {
    ref.read(irmaRepositoryProvider).appResumed();
  }

  /// The notifications, or the empty tab without them, refreshed by a
  /// pull.
  Widget _list(List<Notification> notifications, String? openId) {
    final palette = YiviPalette.of(context);
    final padding = MediaQuery.paddingOf(context);
    // Without notifications no title either, as the empty Data and
    // Activity tabs.
    return RefreshIndicator(
      edgeOffset: padding.top,
      onRefresh: () => Future.sync(_onRefresh),
      child: notifications.isEmpty
          // It scrolls, so a pull still refreshes.
          ? const EmptyTab(
              picture: EmptyPictureKind.notifications,
              words: NoNotifications(),
              alwaysScrolls: true,
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: tabPagePadding(context).copyWith(left: 0, right: 0),
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: YiviSpace.x16),
                  child: TabLargeTitle("notifications.title"),
                ),
                ..._sections(notifications, openId),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    YiviSpace.x16,
                    10,
                    YiviSpace.x16,
                    0,
                  ),
                  child: TranslatedText(
                    "notifications.swipe_hint",
                    style: palette.rowSubtitle.copyWith(
                      color: palette.secondaryText,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  /// Around a card opening from a notification the list fades.
  Widget _followingCards(Widget child) => CardTransitionFollow(
    opacity: (t) => t.othersOpacity,
    fadeTo: YiviPalette.of(context).background,
    touchable: true,
    child: child,
  );

  /// The state, or null while it loads.
  NotificationsLoaded? _loaded() => switch (ref.watch(notificationsProvider)) {
    NotificationsLoading() => null,
    final NotificationsLoaded loaded => loaded,
  };

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    ref.listen(homeTabProvider, (_, tab) {
      if (tab != HomeTab.notifications && _readHere.isNotEmpty) {
        setState(_readHere.clear);
      }
    });
    final title = context.tr("notifications.title");

    if (useHomePanes(context)) {
      return Scaffold(
        backgroundColor: palette.background,
        body: Builder(
          builder: (context) {
            final state = _loaded();
            if (state == null) {
              return TitleScrollEdge(
                title: title,
                largeTitleBottom: tabTitleBottom,
                child: Center(child: Spinner()),
              );
            }
            final notifications = state.notifications;
            // Nothing yet: no panes, the narrow bar over the empty tab
            // beside the rail.
            if (notifications.isEmpty) {
              return ColumnBarEdge(
                bar: ColumnTitleBar(title: title),
                child: _list(notifications, null),
              );
            }
            final paneHash = _paneHash(notifications);
            final openId = _paneNotificationId(notifications, paneHash);
            // The small title over the list only, not over the pane.
            return _withDetailPane(
              TitleScrollEdge(
                title: title,
                largeTitleBottom: tabTitleBottom,
                child: _followingCards(_list(notifications, openId)),
              ),
              paneHash,
            );
          },
        ),
      );
    }
    return Scaffold(
      backgroundColor: palette.background,
      body: TitleScrollEdge(
        title: title,
        largeTitleBottom: tabTitleBottom,
        child: _followingCards(
          Builder(
            builder: (context) {
              final state = _loaded();
              if (state == null) {
                return Center(child: Spinner());
              }
              return _list(state.notifications, null);
            },
          ),
        ),
      ),
    );
  }
}

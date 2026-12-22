import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../data/irma_repository.dart";
import "../../models/notification.dart";
import "../../providers/irma_repository_provider.dart";

/// The notifications the Notifications tab shows. irmago keeps them and
/// sends the whole list when it changes.
final notificationsProvider =
    NotifierProvider<NotificationsNotifier, NotificationsState>(
      NotificationsNotifier.new,
    );

sealed class NotificationsState {
  const NotificationsState();
}

/// irmago has not sent the list yet.
final class NotificationsLoading extends NotificationsState {
  const NotificationsLoading();
}

final class NotificationsLoaded extends NotificationsState {
  /// The notifications to show, newest first: the dismissed ones are left
  /// out.
  final List<Notification> notifications;

  NotificationsLoaded(List<Notification> notifications)
    : notifications = List.unmodifiable(notifications);

  /// How many notifications are not read yet.
  int get unreadCount => notifications.where((n) => !n.read).length;

  bool get hasUnread => notifications.any((n) => !n.read);
}

/// Shows the list irmago sends, and tells irmago what the user read or
/// dismissed.
///
/// Marking read and dismissing change the list on screen at once, so the
/// swipe and the unread dot do not wait for the answer; the list irmago
/// sends next takes its place.
class NotificationsNotifier extends Notifier<NotificationsState> {
  late IrmaRepository _repo;

  @override
  NotificationsState build() {
    _repo = ref.watch(irmaRepositoryProvider);
    final subscription = _repo.getNotifications().listen(
      (notifications) => state = NotificationsLoaded(notifications),
    );
    ref.onDispose(subscription.cancel);
    return const NotificationsLoading();
  }

  void markRead(String id) => _markRead((n) => n.id == id);

  void markAllRead() => _markRead((_) => true);

  void _markRead(bool Function(Notification n) which) {
    final loaded = state;
    if (loaded is! NotificationsLoaded) return;
    final ids = [
      for (final n in loaded.notifications)
        if (!n.read && which(n)) n.id,
    ];
    if (ids.isEmpty) return;
    state = NotificationsLoaded([
      for (final n in loaded.notifications) ids.contains(n.id) ? n.asRead() : n,
    ]);
    _repo.markNotificationsRead(ids);
  }

  void dismiss(String id) {
    final loaded = state;
    if (loaded is! NotificationsLoaded) return;
    if (!loaded.notifications.any((n) => n.id == id)) return;
    state = NotificationsLoaded([
      for (final n in loaded.notifications)
        if (n.id != id) n,
    ]);
    _repo.dismissNotification(id);
  }
}

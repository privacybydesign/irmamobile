import "package:flutter_riverpod/flutter_riverpod.dart";

import "irma_repository_provider.dart";

/// Whether the app is locked, so widgets `ref.watch` it.
///
/// Follows `AppLock.lockedNow`, not the `locked` stream: a stream hands a
/// value on later, and in that time a frame can be drawn. A lock on the way
/// back from the background has to be in the first frame after it, or what
/// was open shows before the lock screen does.
///
/// Locked from the start, as the lock itself is.
final appLockedProvider = NotifierProvider<AppLockedNotifier, bool>(
  AppLockedNotifier.new,
);

class AppLockedNotifier extends Notifier<bool> {
  @override
  bool build() {
    final lock = ref.watch(irmaRepositoryProvider).appLock;
    void follow() => state = lock.isLocked;
    lock.lockedNow.addListener(follow);
    ref.onDispose(() => lock.lockedNow.removeListener(follow));
    return lock.isLocked;
  }
}

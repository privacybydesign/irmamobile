import "package:flutter_riverpod/flutter_riverpod.dart";

/// Whether a PIN block until [until] is in force now, read from the clock
/// (no countdown).
bool pinBlockedAt(DateTime? until) =>
    until != null && DateTime.now().isBefore(until);

/// Time left until [until], once a second; zero when it is null or past.
/// For a PIN block: the lock screen's and a session's.
final pinCountdownProvider = StreamProvider.autoDispose
    .family<Duration, DateTime?>((ref, until) async* {
      if (until == null) {
        yield Duration.zero;
        return;
      }
      while (true) {
        final remaining = until.difference(DateTime.now());
        if (remaining.inSeconds <= 0) {
          yield Duration.zero;
          return;
        }
        yield remaining;
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    });

import "package:flutter_riverpod/flutter_riverpod.dart";

import "preferences_provider.dart";

/// A backend setup on a developer's machine, to test server changes that are
/// not deployed yet. Set in the debug menu with the host only; every service
/// has a fixed port on it.
class _LocalBackends {
  static const _emailIssuerPort = 8080;
  static const _myIrmaServerPort = 8081;

  final String host;

  const _LocalBackends(this.host);

  String get emailIssuer => "http://$host:$_emailIssuerPort";

  /// The keyshare e-mail link endpoint of myirmaserver (irmago#744).
  String get keyshareEmailLink => "http://$host:$_myIrmaServerPort/email/link";
}

/// Null unless a host is set in the debug menu.
final localBackendsProvider = Provider<_LocalBackends?>((ref) {
  final host = ref.watch(localBackendHostProvider).trim();
  return host.isEmpty ? null : _LocalBackends(host);
});

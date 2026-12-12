/// The paths of the app's top-level routes that are named in more than one
/// place: the router, its redirects, the navigation helpers and the gates
/// that look at where the app is.
abstract final class RoutePaths {
  static const loading = "/loading";
  static const enrollment = "/enrollment";
  static const home = "/home";
  static const resetPin = "/reset_pin";
  static const deviceLockRequired = "/device_lock_required";
  static const appIntegrityBlocked = "/app_integrity_blocked";
  static const rootedWarning = "/rooted_warning";
  static const updateRequired = "/update_required";
  static const error = "/error";
}

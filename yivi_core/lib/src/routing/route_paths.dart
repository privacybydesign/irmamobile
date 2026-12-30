/// The paths of the app's routes that are named in more than one place: the
/// router, its redirects, the navigation helpers and the gates that look at
/// where the app is. The router writes the routes under [home] with their
/// last part only.
abstract final class RoutePaths {
  static const loading = "/loading";
  static const enrollment = "/enrollment";
  static const home = "/home";
  static const activityDetails = "$home/activity_details";

  /// Every step's route starts with it, so the whole flow can be closed at
  /// once.
  static const needHelp = "$home/need_help";
  static const debug = "$home/debug";
  static const settings = "$home/settings";
  static const changeLanguage = "$settings/change_language";
  static const session = "/session";
  static const changePin = "/change_pin";
  static const resetPin = "/reset_pin";
  static const deviceLockRequired = "/device_lock_required";
  static const appIntegrityBlocked = "/app_integrity_blocked";
  static const rootedWarning = "/rooted_warning";
  static const nameChanged = "/name_changed";
  static const updateRequired = "/update_required";
  static const error = "/error";
}

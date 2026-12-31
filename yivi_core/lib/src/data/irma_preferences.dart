import "dart:convert";

import "package:streaming_shared_preferences/streaming_shared_preferences.dart";

class IrmaPreferences {
  final String mostRecentTermsUrlNl;
  final String mostRecentTermsUrlEn;

  IrmaPreferences(
    StreamingSharedPreferences preferences, {
    required this.mostRecentTermsUrlNl,
    required this.mostRecentTermsUrlEn,
  }) : _screenshotsEnabled = preferences.getBool(
         _screenshotsEnabledKey,
         defaultValue: false,
       ),
       _acceptedTermsUrl = preferences.getString(
         _acceptedTermsUrlKey,
         defaultValue: "no-terms-accepted",
       ),
       // Please don't arbitrarily change this value, this could hinder the upgrade flow
       // For users before the pin size >5 was introduced.
       _longPin = preferences.getBool(_longPinKey, defaultValue: true),
       _pinVisible = preferences.getBool(_pinVisibleKey, defaultValue: false),
       _reportErrors = preferences.getBool(
         _reportErrorsKey,
         defaultValue: false,
       ),
       _showDisclosureDialog = preferences.getBool(
         _showDisclosureDialogKey,
         defaultValue: true,
       ),
       _acceptedRootedRisk = preferences.getBool(
         _acceptedRootedRiskKey,
         defaultValue: false,
       ),
       _acceptedEnvironmentRisk = preferences.getBool(
         _acceptedEnvironmentRiskKey,
         defaultValue: false,
       ),
       _biometricEnabled = preferences.getBool(
         _biometricEnabledKey,
         defaultValue: false,
       ),
       _biometricImmediate = preferences.getBool(
         _biometricImmediateKey,
         defaultValue: true,
       ),
       _biometricPromptDismissed = preferences.getBool(
         _biometricPromptDismissedKey,
         defaultValue: false,
       ),
       _completedDisclosurePermissionIntro = preferences.getBool(
         _completedDisclosurePermissionIntroKey,
         defaultValue: false,
       ),
       _preferredLanguageCode = preferences.getString(
         _preferredLanguageKey,
         defaultValue: "",
       ),
       _showNameChangedNotification = preferences.getBool(
         _showNameChangedNotificationKey,
         defaultValue: true,
       ),
       _lastSchemeUpdate = preferences.getInt(
         _lastSchemeUpdateKey,
         defaultValue: 0,
       ),
       _serializedNotifications = preferences.getString(
         _serializedNotificationsKey,
         defaultValue: "",
       ),
       _credentialOrder = preferences.getStringList(
         _credentialOrderKey,
         defaultValue: [],
       ),
       _reviewSuccessCount = preferences.getInt(
         _reviewSuccessCountKey,
         defaultValue: 0,
       ),
       _reviewTimesAsked = preferences.getInt(
         _reviewTimesAskedKey,
         defaultValue: 0,
       ),
       _reviewLastAskEpochMs = preferences.getInt(
         _reviewLastAskEpochMsKey,
         defaultValue: 0,
       ),
       _acceptedTermsAtEpochMs = preferences.getInt(
         _acceptedTermsAtEpochMsKey,
         defaultValue: 0,
       ),
       _emailRequest = preferences.getString(
         _emailRequestKey,
         defaultValue: "",
       ),
       _reviewDone = preferences.getBool(_reviewDoneKey, defaultValue: false) {
    // Remove unused IRMA -> Yivi name change notification key
    preferences.remove(_showNameChangeNotificationKey);
    // Remove old value for displaying the dev mode toggle
    preferences.remove(_developerModePrefVisibleKey);
    clearExpiredEmailRequest();
  }

  static Future<IrmaPreferences> fromInstance({
    required String mostRecentTermsUrlNl,
    required String mostRecentTermsUrlEn,
  }) async => IrmaPreferences(
    await StreamingSharedPreferences.instance,
    mostRecentTermsUrlNl: mostRecentTermsUrlNl,
    mostRecentTermsUrlEn: mostRecentTermsUrlEn,
  );

  // =============================================================================

  static const String _screenshotsEnabledKey = "preference.screenshots_enabled";
  final Preference<bool> _screenshotsEnabled;

  /// The address the user last asked an e-mail code for, as JSON.
  static const String _emailRequestKey = "preference.email_request";
  final Preference<String> _emailRequest;

  static const String _longPinKey = "preference.long_pin";
  final Preference<bool> _longPin;

  /// Whether entered PIN digits are revealed (the eye toggle on the PIN screen).
  static const String _pinVisibleKey = "preference.pin_visible";
  final Preference<bool> _pinVisible;

  static const String _reportErrorsKey = "preference.report_errors";
  final Preference<bool> _reportErrors;

  static const String _showDisclosureDialogKey =
      "preference.show_disclosure_dialog";
  final Preference<bool> _showDisclosureDialog;

  static const String _acceptedRootedRiskKey =
      "preference.accepted_rooted_risk";
  final Preference<bool> _acceptedRootedRisk;

  /// Kept apart from [_acceptedRootedRisk]: accepting the risk of a rooted or
  /// jailbroken device says nothing about an emulator, a cloned app or a
  /// hooking framework.
  static const String _acceptedEnvironmentRiskKey =
      "preference.accepted_environment_risk";
  final Preference<bool> _acceptedEnvironmentRisk;

  /// Whether the user opted in to biometric app-unlock. Default off (opt-in).
  static const String _biometricEnabledKey = "preference.biometric_enabled";
  final Preference<bool> _biometricEnabled;

  /// Whether the biometric scan fires automatically when the lock screen
  /// appears, instead of waiting for a button tap. Default on; only has an
  /// effect while [_biometricEnabled] is true.
  static const String _biometricImmediateKey = "preference.biometric_immediate";
  final Preference<bool> _biometricImmediate;

  /// Whether the one-time biometric opt-in prompt has been answered/dismissed,
  /// so it isn't shown again.
  static const String _biometricPromptDismissedKey =
      "preference.biometric_prompt_dismissed";
  final Preference<bool> _biometricPromptDismissed;

  /// Originates from the notification that  IRMA is ABOUT TO change to Yivi, only used for cleanup-purposes
  static const String _showNameChangeNotificationKey =
      "preference.show_name_change_notification";

  /// Old value that was used for displaying the dev mode toggle,
  /// now it's only used for cleanup-purposes
  static const String _developerModePrefVisibleKey =
      "preference.devmode_visible";

  static const String _completedDisclosurePermissionIntroKey =
      "preference.completed_disclosure_permission_intro";
  final Preference<bool> _completedDisclosurePermissionIntro;

  static const String _preferredLanguageKey =
      "preference.preferred_language_code";
  final Preference<String> _preferredLanguageCode;

  // Value that is used to display the notification that IRMA HAS changed to Yivi
  static const String _showNameChangedNotificationKey =
      "preference.show_name_changed_notification";
  final Preference<bool> _showNameChangedNotification;

  static const String _lastSchemeUpdateKey = "preference.last_schemeupdate";
  final Preference<int> _lastSchemeUpdate;

  // Used to store all notifications
  static const String _serializedNotificationsKey = "preference.notifications";
  final Preference<String> _serializedNotifications;

  static const String _acceptedTermsUrlKey = "preference.accepted_terms_url";
  final Preference<String> _acceptedTermsUrl;

  /// When the user accepted the terms in [_acceptedTermsUrl] (ms since epoch),
  /// or 0 when unknown: no terms accepted, or accepted before this was recorded.
  /// Together with the versioned URL this is the record of the consent.
  static const String _acceptedTermsAtEpochMsKey =
      "preference.accepted_terms_at_epoch_ms";
  final Preference<int> _acceptedTermsAtEpochMs;

  // Used to store the prefered order of credentials in the data tab
  static const String _credentialOrderKey = "preference.credential_order";
  // list of credential ids stored as json string
  final Preference<List<String>> _credentialOrder;

  // --- App-store review prompt (see privacybydesign/irmamobile#648) ---------
  // All wiped by clearAll(), so a logout/reset restarts the whole flow.

  /// Successful sessions counted so far (disclosure, issuance and signature).
  static const String _reviewSuccessCountKey =
      "preference.review_success_count";
  final Preference<int> _reviewSuccessCount;

  /// How many times the sentiment gate has been shown: 0, 1 or 2.
  static const String _reviewTimesAskedKey = "preference.review_times_asked";
  final Preference<int> _reviewTimesAsked;

  /// Wall-clock timestamp (ms since epoch) of the last ask, for the re-ask
  /// delay.
  static const String _reviewLastAskEpochMsKey =
      "preference.review_last_ask_epoch_ms";
  final Preference<int> _reviewLastAskEpochMs;

  /// Terminal flag: set once the user answered the gate (yes or not-really) or
  /// the second ask was reached. Never ask again once true.
  static const String _reviewDoneKey = "preference.review_done";
  final Preference<bool> _reviewDone;

  // =============================================================================

  Stream<bool> getScreenshotsEnabled() => _screenshotsEnabled;

  Future<bool> setScreenshotsEnabled(bool value) =>
      _screenshotsEnabled.setValue(value);

  Stream<bool> getLongPin() => _longPin;

  Future<bool> setLongPin(bool value) => _longPin.setValue(value);

  bool getPinVisible() => _pinVisible.getValue();

  Future<bool> setPinVisible(bool value) => _pinVisible.setValue(value);

  Stream<bool> getReportErrors() => _reportErrors;

  Future<bool> setReportErrors(bool value) => _reportErrors.setValue(value);

  Stream<bool> getShowDisclosureDialog() => _showDisclosureDialog;

  Future<bool> setShowDisclosureDialog(bool value) =>
      _showDisclosureDialog.setValue(value);

  Stream<bool> getAcceptedRootedRisk() => _acceptedRootedRisk;

  Future<bool> setAcceptedRootedRisk(bool value) =>
      _acceptedRootedRisk.setValue(value);

  Stream<bool> getAcceptedEnvironmentRisk() => _acceptedEnvironmentRisk;

  Future<bool> setAcceptedEnvironmentRisk(bool value) =>
      _acceptedEnvironmentRisk.setValue(value);

  Stream<bool> getBiometricEnabled() => _biometricEnabled;

  Future<bool> setBiometricEnabled(bool value) =>
      _biometricEnabled.setValue(value);

  Stream<bool> getBiometricImmediate() => _biometricImmediate;

  Future<bool> setBiometricImmediate(bool value) =>
      _biometricImmediate.setValue(value);

  Stream<bool> getBiometricPromptDismissed() => _biometricPromptDismissed;

  Future<bool> setBiometricPromptDismissed(bool value) =>
      _biometricPromptDismissed.setValue(value);

  Stream<bool> getCompletedDisclosurePermissionIntro() =>
      _completedDisclosurePermissionIntro;

  Future<bool> setCompletedDisclosurePermissionIntro(bool value) =>
      _completedDisclosurePermissionIntro.setValue(value);

  Stream<String> getPreferredLanguageCode() => _preferredLanguageCode;

  /// The current preferred-language override, read synchronously. Empty string
  /// means "follow the system language". Used to compute the effective app
  /// language at bridge startup, before any stream has emitted.
  String get preferredLanguageCode => _preferredLanguageCode.getValue();

  Future<bool> setPreferredLanguageCode(String value) =>
      _preferredLanguageCode.setValue(value);

  Stream<bool> getShowNameChangedNotification() => _showNameChangedNotification;

  Future<bool> setShowNameChangedNotification(bool value) =>
      _showNameChangedNotification.setValue(value);

  Stream<DateTime> getLastSchemeUpdate() => Stream.value(
    DateTime.fromMillisecondsSinceEpoch((_lastSchemeUpdate.getValue() * 1000)),
  );

  Future<bool> setLastSchemeUpdate(DateTime value) =>
      _lastSchemeUpdate.setValue((value.millisecondsSinceEpoch / 1000).round());

  Stream<String> getSerializedNotifications() => _serializedNotifications;

  Future<bool> setSerializedNotifications(String value) =>
      _serializedNotifications.setValue(value);

  Stream<bool> hasAcceptedLatestTerms() =>
      _acceptedTermsUrl.map((url) => url == mostRecentTermsUrlNl);

  Future<bool> markLatestTermsAsAccepted(bool accepted) async {
    await _acceptedTermsAtEpochMs.setValue(
      accepted ? DateTime.now().millisecondsSinceEpoch : 0,
    );
    return _acceptedTermsUrl.setValue(
      accepted ? mostRecentTermsUrlNl : "no-terms-accepted",
    );
  }

  /// The versioned terms URL the user accepted, or null when none was.
  String? get acceptedTermsUrl {
    final url = _acceptedTermsUrl.getValue();
    return url == "no-terms-accepted" ? null : url;
  }

  /// When the user accepted [acceptedTermsUrl], or null when that is unknown.
  DateTime? get acceptedTermsAt {
    final epochMs = _acceptedTermsAtEpochMs.getValue();
    return epochMs == 0 ? null : DateTime.fromMillisecondsSinceEpoch(epochMs);
  }

  List<String> getCredentialOrder() => _credentialOrder.getValue();

  Future<bool> setCredentialOrder(List<String> order) =>
      _credentialOrder.setValue(order);

  // --- Requested e-mail code -------------------------------------------------

  /// The address the user asked a code for in the last 24 hours and the issuer
  /// that sent it, or null when there is none.
  ({String email, String issuerUrl})? get emailRequest {
    final value = _emailRequest.getValue();
    if (value.isEmpty) return null;

    final json = jsonDecode(value) as Map<String, dynamic>;
    final requestedAt = DateTime.fromMillisecondsSinceEpoch(
      json["requested_at"] as int,
    );
    // abs(): a clock that was set back must not extend the 24 hours.
    if (DateTime.now().difference(requestedAt).abs() >=
        const Duration(hours: 24)) {
      return null;
    }
    return (
      email: json["email"] as String,
      issuerUrl: json["issuer_url"] as String,
    );
  }

  Future<bool> setEmailRequest({
    required String email,
    required String issuerUrl,
    DateTime? requestedAt,
  }) => _emailRequest.setValue(
    jsonEncode({
      "email": email,
      "issuer_url": issuerUrl,
      "requested_at": (requestedAt ?? DateTime.now()).millisecondsSinceEpoch,
    }),
  );

  Future<bool> clearEmailRequest() => _emailRequest.clear();

  void clearExpiredEmailRequest() {
    if (_emailRequest.getValue().isNotEmpty && emailRequest == null) {
      clearEmailRequest();
    }
  }

  // --- App-store review prompt ----------------------------------------------

  int getReviewSuccessCountNow() => _reviewSuccessCount.getValue();

  int getReviewTimesAskedNow() => _reviewTimesAsked.getValue();

  int getReviewLastAskEpochMsNow() => _reviewLastAskEpochMs.getValue();

  bool getReviewDoneNow() => _reviewDone.getValue();

  Future<bool> incrementReviewSuccessCount() =>
      _reviewSuccessCount.setValue(_reviewSuccessCount.getValue() + 1);

  Future<bool> setReviewDone(bool value) => _reviewDone.setValue(value);

  /// Records that the gate was just shown: bumps the ask count and stamps the
  /// time so the re-ask delay can be evaluated later.
  Future<void> recordReviewAsked({required int nowEpochMs}) async {
    await _reviewTimesAsked.setValue(_reviewTimesAsked.getValue() + 1);
    await _reviewLastAskEpochMs.setValue(nowEpochMs);
  }

  Future<void> clearAll() {
    // Reset all preferences to their default values
    // except showNameChangedNotification should be false now
    return StreamingSharedPreferences.instance.then((preferences) async {
      await preferences.clear();
      await _showNameChangedNotification.setValue(false);
    });
  }
}

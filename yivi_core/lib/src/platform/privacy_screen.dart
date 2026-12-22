import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_i18n/flutter_i18n.dart";

/// Keeps the text of the cover that iOS shows while the screen is recorded or
/// shared in the language the app is set to. The cover is drawn by native
/// code, which cannot reach the app's translations and would otherwise follow
/// the language of the system.
///
/// Belongs below the app's localizations, and sends the text again whenever
/// the language changes.
class CaptureCoverText extends StatefulWidget {
  final Widget child;

  const CaptureCoverText({super.key, required this.child});

  @override
  State<CaptureCoverText> createState() => _CaptureCoverTextState();
}

class _CaptureCoverTextState extends State<CaptureCoverText> {
  String? _sent;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Read to be called again when the language changes.
    Localizations.maybeLocaleOf(context);
    const key = "privacy_screen.capture_cover";
    final text = FlutterI18n.translate(context, key);
    // A translation that is missing comes back as its key.
    if (text == key || text == _sent) return;
    _sent = text;
    PrivacyScreen.setCaptureCoverText(text);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class PrivacyScreen {
  static final MethodChannel _channel = MethodChannel("privacy_screen");

  static Future<void> enablePrivacyScreen() async {
    await _channel.invokeMethod("enablePrivacyScreen");
  }

  static Future<void> disablePrivacyScreen() async {
    await _channel.invokeMethod("disablePrivacyScreen");
  }

  /// Sets the text of the cover shown while the screen is recorded or shared.
  /// Only iOS has such a cover: Android keeps the app out of a capture itself.
  static Future<void> setCaptureCoverText(String text) =>
      _invokeOnIos("setCaptureCoverText", text);

  /// Takes away the cover iOS holds over the app from the moment it goes to
  /// the background until it is back and has drawn itself again. Without the
  /// cover the last frame from before the background (and the system's
  /// picture of it) would show on the return, before the lock screen.
  ///
  /// Called once the first frames after the return are drawn; iOS takes the
  /// cover away as soon as one of them is on screen. Android has no such
  /// cover: its surface is new on every return, so there is no old frame to
  /// show.
  static Future<void> reveal() => _invokeOnIos("reveal");

  /// Sets the colour of the cover: the background of the lock screen, so the
  /// iOS cover turns into the lock screen without a visible change. Android
  /// has a cover of its own in that colour, over the app in the recents view.
  static Future<void> setCoverColor(Color color) async {
    try {
      await _channel.invokeMethod("setCoverColor", color.toARGB32());
    } on MissingPluginException {
      // No native side, as in a test: there is no cover.
    }
  }

  /// Calls [method], which only iOS has.
  static Future<void> _invokeOnIos(String method, [Object? argument]) async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      await _channel.invokeMethod(method, argument);
    } on MissingPluginException {
      // No native side, as in a test: there is no cover.
    }
  }

  /// Runs [action], a flow that puts system UI on top of the app: the iOS NFC
  /// reader sheet or the OS biometric prompt. Both resign the app active
  /// without backgrounding it, and the app stays resigned until they close,
  /// so the privacy screen would otherwise sit over the whole scan.
  ///
  /// By default the privacy screen is held back for [action] (the NFC read:
  /// its animation stays in view). With [plainBlur] it is replaced by a blur
  /// without the eye and the logo, until the app is active again (the
  /// biometric prompt). The prompt cannot have the blur held back: on
  /// iOS 27 the App Switcher then showed the live app once after it, see
  /// `plainCount` in PrivacyScreenPlugin.swift.
  ///
  /// Leaving the app during [action] still covers it, and the user's
  /// screenshot preference is untouched either way — unlike
  /// [disablePrivacyScreen], which switches the privacy screen off outright.
  ///
  /// Suspensions nest, and are always undone, including when [action] throws.
  /// They survive the app being backgrounded, because the system UI they cover
  /// does too: a biometric prompt started with `persistAcrossBackgrounding` is
  /// re-presented when the app becomes active again, with this call still
  /// pending. The price is that a suspension which never made it back holds
  /// the resign-active blur for the rest of the process. Only a debug hot
  /// restart gets there, since the native count is static and a killed isolate
  /// takes the process with it, and the cover that hides the app in the
  /// background is added whatever the count says, so it is never the one at
  /// stake.
  static Future<T> suspendDuring<T>(
    Future<T> Function() action, {
    bool plainBlur = false,
  }) async {
    await _channel.invokeMethod("suspendPrivacyScreen", plainBlur);
    try {
      return await action();
    } finally {
      await _channel.invokeMethod("resumePrivacyScreen", plainBlur);
    }
  }
}

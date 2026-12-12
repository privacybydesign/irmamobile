import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:flutter_face_api/flutter_face_api.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/yivi_core.dart";

/// Yivi brand palette, mirrored from `YiviThemeData` (yivi_core theme.dart) so
/// the Regula liveness UI matches the rest of the app. Read from the light
/// [YiviPalette] or kept as plain constants, because the Regula customization
/// is applied at SDK-init time, without a BuildContext.
class _Yivi {
  static final primary = YiviPalette.light.primary; // buttons/accents
  static const textDark = Color(0xFF484747); // neutralExtraDark (titles)
  static const textMuted = Color(0xFF757375); // neutralDark (subtitles/hints)
  static final stroke = YiviPalette.light.outline; // inactive stroke
  static final background = YiviPalette.light.surface;
  static const onPrimary = Color(0xFFFFFFFF); // text/icon on magenta
}

/// Regula Face SDK-backed [RegulaFaceService] used by the Play Store / App Store
/// build.
///
/// Runs liveness against the Face API web service (which holds the Regula
/// license), so no license file ships in the app. The client only performs the
/// liveness session; the resulting transaction id is handed to the issuer,
/// which does the 1:1 match against the document chip portrait.
///
/// The liveness UI is themed to match Yivi (see [_applyYiviTheme]) and its
/// behaviour is tuned via the constructor flags below.
class RegulaFaceServiceImpl implements RegulaFaceService {
  RegulaFaceServiceImpl({
    required this.serviceUrl,
    this.skipOnboarding = true,
    this.showCloseButton = false,
    this.livenessType = LivenessType.PASSIVE,
    FaceSDK? sdk,
  }) : _sdk = sdk ?? FaceSDK.instance;

  /// URL of the Regula Face API, announced by the passport issuer at the start
  /// of each document session (`faceVerificationConfigProvider`). It must be
  /// the same service that issuer uses for matching, so the liveness
  /// transaction id resolves on the backend — which is why it is never pinned
  /// at compile time: a staging session targets the staging Face API and a
  /// production session the production one.
  final String serviceUrl;

  /// When true, Regula's built-in "Time for a selfie" onboarding screen is
  /// skipped. Defaults to true: the app shows its own face check
  /// introduction (on the document stage) before this runs.
  final bool skipOnboarding;

  /// When true, the liveness UI shows a close (X) button so the user can abort
  /// the session. Defaults to false: the user has already confirmed on the Yivi
  /// intro screen, so the camera screen has no close button.
  final bool showCloseButton;

  /// Liveness processing type. Defaults to [LivenessType.PASSIVE] (the user
  /// just looks at the camera; no active head-turn/blink challenges).
  final LivenessType livenessType;

  final FaceSDK _sdk;

  bool _initialized = false;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    // Route liveness processing to the licensed Face API backend. No local
    // license needed with the web-service model. Assigned before the
    // isInitialized check on purpose: the SDK is a process-wide singleton, so
    // when a session switches environments (staging ↔ production issuer) a new
    // service instance re-points the already-initialized SDK here.
    // TODO(#665): verify on-device that the Regula SDK honours a serviceUrl
    // change after its first initialization.
    _sdk.serviceUrl = serviceUrl;
    if (!await _sdk.isInitialized()) {
      final (success, error) = await _sdk.initialize();
      if (!success) {
        throw StateError(
          "Regula Face SDK initialization failed: ${error?.message ?? 'unknown error'}",
        );
      }
    }
    _applyYiviTheme();
    _initialized = true;
  }

  @override
  Future<RegulaLivenessResult> captureLiveness({String? languageCode}) async {
    await initialize();
    _applyLocalisation(languageCode);
    final liveness = await _sdk.startLiveness(config: _livenessConfig());
    if (liveness.error != null) {
      throw StateError("Regula liveness failed: ${liveness.error!.message}");
    }
    return RegulaLivenessResult(
      isLive: liveness.liveness == LivenessStatus.PASSED,
      transactionId: liveness.transactionId,
    );
  }

  /// Points the SDK at the app's active language and overrides the remaining
  /// Regula screens (camera hints, retry, processing, success) with Yivi's
  /// formal wording. The onboarding is not covered here — it is replaced by the
  /// app's own face check introduction. Keys are Regula's own string keys,
  /// extracted from the FaceSDK resource bundle.
  void _applyLocalisation(String? languageCode) {
    final lang = languageCode ?? "en";
    _sdk.locale = lang;
    _sdk.localizationDictionary = _regulaLabels[lang] ?? _regulaLabels["en"];
  }

  static const Map<String, Map<String, String>> _regulaLabels = {
    "en": {
      "livenessProcessing.title.processing": "Verifying…",
      "livenessDone.status": "Success",
      "livenessRetry.title.tryAgain": "Verification failed",
      "livenessRetry.action.retry": "Try again",
      "hint.lookStraight": "Look straight into the camera",
      "hint.moveCloser": "Move closer",
      "hint.moveAway": "Move a bit further away",
      "hint.stayStill": "Hold still",
      "hint.turnHead": "Turn your head slightly",
    },
    "nl": {
      "livenessProcessing.title.processing": "Bezig met controleren…",
      "livenessDone.status": "Gelukt",
      "livenessRetry.title.tryAgain": "Controle mislukt",
      "livenessRetry.action.retry": "Opnieuw proberen",
      "hint.lookStraight": "Kijk recht in de camera",
      "hint.moveCloser": "Kom dichterbij",
      "hint.moveAway": "Ga iets verder weg",
      "hint.stayStill": "Houd je hoofd stil",
      "hint.turnHead": "Draai je hoofd een beetje",
    },
    "de": {
      "livenessProcessing.title.processing": "Wird geprüft…",
      "livenessDone.status": "Erfolgreich",
      "livenessRetry.title.tryAgain": "Prüfung fehlgeschlagen",
      "livenessRetry.action.retry": "Erneut versuchen",
      "hint.lookStraight": "Blicken Sie direkt in die Kamera",
      "hint.moveCloser": "Näher kommen",
      "hint.moveAway": "Etwas weiter weg",
      "hint.stayStill": "Halten Sie den Kopf still",
      "hint.turnHead": "Drehen Sie den Kopf leicht",
    },
    "fr": {
      "livenessProcessing.title.processing": "Vérification en cours…",
      "livenessDone.status": "Réussi",
      "livenessRetry.title.tryAgain": "Échec de la vérification",
      "livenessRetry.action.retry": "Réessayer",
      "hint.lookStraight": "Regardez droit dans la caméra",
      "hint.moveCloser": "Rapprochez-vous",
      "hint.moveAway": "Éloignez-vous un peu",
      "hint.stayStill": "Ne bougez pas la tête",
      "hint.turnHead": "Tournez légèrement la tête",
    },
  };

  LivenessConfig _livenessConfig() => LivenessConfig(
    // Hide Regula's logo/watermark: this is a Yivi flow.
    copyright: false,
    closeButtonEnabled: showCloseButton,
    // Hide the camera toolbar's torch/light toggle: it isn't needed for the
    // passive selfie and clutters the otherwise minimal Yivi camera screen.
    torchButtonEnabled: false,
    livenessType: livenessType,
    // Landscape as well as portrait, so that people who can only hold their
    // phone sideways can do the face check too.
    screenOrientation: const [
      ScreenOrientation.PORTRAIT,
      ScreenOrientation.LANDSCAPE,
    ],
    // Always skip Regula's success ("checkmark") screen: liveness passing only
    // means a live face was captured, not that it matches the document. The
    // actual match happens server-side during issuance, so a client-side
    // success screen would be misleading. Onboarding is skipped in favour of
    // the Yivi intro screen.
    skipStep: [
      LivenessSkipStep.SUCCESS_STEP,
      if (skipOnboarding) LivenessSkipStep.ONBOARDING_STEP,
    ],
  );

  /// Colours every Regula liveness screen (onboarding, camera, retry,
  /// processing, success) with the Yivi palette.
  void _applyYiviTheme() {
    _sdk.customization.colors = CustomizationColors()
      // Onboarding ("Time for a selfie") screen.
      ..onboardingScreenBackground = _Yivi.background
      ..onboardingScreenTitleLabelText = _Yivi.textDark
      ..onboardingScreenSubtitleLabelText = _Yivi.textMuted
      ..onboardingScreenMessageLabelsText = _Yivi.textDark
      ..onboardingScreenStartButtonBackground = _Yivi.primary
      ..onboardingScreenStartButtonTitle = _Yivi.onPrimary
      // Camera screen: face-frame stroke and hint labels.
      ..cameraScreenStrokeNormal = _Yivi.stroke
      ..cameraScreenStrokeActive = _Yivi.primary
      ..cameraScreenSectorTarget = _Yivi.stroke
      ..cameraScreenSectorActive = _Yivi.primary
      // Hint labels echo the intro tips: dark text on a light chip.
      ..cameraScreenFrontHintLabelBackground = _Yivi.background
      ..cameraScreenFrontHintLabelText = _Yivi.textDark
      ..cameraScreenBackHintLabelBackground = _Yivi.background
      ..cameraScreenBackHintLabelText = _Yivi.textDark
      ..cameraScreenLightToolbarTint = _Yivi.textDark
      ..cameraScreenDarkToolbarTint = _Yivi.onPrimary
      // Retry screen.
      ..retryScreenBackground = _Yivi.background
      ..retryScreenRetryButtonBackground = _Yivi.primary
      ..retryScreenRetryButtonTitle = _Yivi.onPrimary
      ..retryScreenTitleLabelText = _Yivi.textDark
      ..retryScreenSubtitleLabelText = _Yivi.textMuted
      ..retryScreenHintLabelsText = _Yivi.textDark
      // Processing + success screens.
      ..processingScreenBackground = _Yivi.background
      ..processingScreenProgress = _Yivi.primary
      ..processingScreenTitleLabel = _Yivi.textDark
      ..successScreenBackground = _Yivi.background;

    // Use the Yivi font (Open Sans) on the Regula screens so the text matches
    // the rest of the app. NOTE: the font must be registered with the native
    // platform (iOS UIAppFonts + bundled ttf; Android assets/res font) — the
    // Flutter-bundled font is not visible to Regula's native UI. If the name
    // does not resolve, Regula falls back to the system font.
    _sdk.customization.fonts = CustomizationFonts()
      ..cameraScreenHintLabel = _yiviFont(16)
      ..retryScreenTitleLabel = _yiviFont(20, bold: true)
      ..retryScreenSubtitleLabel = _yiviFont(16)
      ..retryScreenHintLabels = _yiviFont(14)
      ..retryScreenRetryButton = _yiviFont(16, bold: true)
      ..processingScreenLabel = _yiviFont(16);

    // The processing ("Verifying…") screen carries its own close (X) button
    // that LivenessConfig.closeButtonEnabled does NOT cover, letting the user
    // abort mid-verification. The SDK has no boolean to hide it, so blank its
    // icon with a 1x1 transparent image: the SDK renders no visible glyph and
    // shrinks the tap target to a single pixel, making the button effectively
    // un-tappable.
    _sdk.customization.images = CustomizationImages()
      ..processingScreenCloseButton = _transparentPixel();
  }

  /// A 1x1 fully transparent PNG, used to blank out Regula close buttons that
  /// the SDK exposes no boolean toggle for.
  ByteData _transparentPixel() {
    final bytes = base64Decode(
      "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4nGMAAQAABQABDQottAAAAABJRU5ErkJggg==",
    );
    return ByteData.view(bytes.buffer);
  }

  /// Open Sans in the platform-specific naming the native SDK expects.
  Font _yiviFont(int size, {bool bold = false}) {
    final name = Platform.isIOS
        ? (bold ? "OpenSans-SemiBold" : "OpenSans-Regular")
        : "Open Sans";
    return Font(
      name,
      size: size,
      style: bold ? FontStyle.BOLD : FontStyle.NORMAL,
    );
  }
}

import "dart:io";

import "package:material_ui/material_ui.dart";
import "package:url_launcher/url_launcher.dart";

import "../../theme/yivi_tone.dart";
import "../../util/i18n.dart";
import "../../widgets/bars/action_bar.dart";
import "../../widgets/feedback/status_body.dart";
import "../../widgets/feedback/status_screen.dart";

class RequiredUpdateScreen extends StatelessWidget {
  const RequiredUpdateScreen({super.key});

  /// The app in the stores.
  static const _playStoreUrl =
      "https://play.google.com/store/apps/details?id=org.irmacard.cardemu";
  static const _appStoreUrl = "https://apps.apple.com/app/id1294092994";

  @override
  Widget build(BuildContext context) {
    return StatusScreen(
      actions: ActionBar.single(
        label: context.tr("update.update_app"),
        onTap: () {
          final url = Platform.isAndroid
              ? _playStoreUrl
              : Platform.isIOS
              ? _appStoreUrl
              : throw Exception("Unsupported platform");
          launchUrl(
            Uri.parse(url),
            mode: LaunchMode.externalNonBrowserApplication,
          );
        },
      ),
      body: StatusBody(
        icon: Icons.download_rounded,
        tone: YiviTone.info,
        title: context.tr("update.title"),
        message: context.tr("update.explanation"),
      ),
    );
  }
}

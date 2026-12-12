import "package:flutter_svg/svg.dart";
import "package:material_ui/material_ui.dart";

import "../../../package_name.dart";
import "../../theme/yivi_palette.dart";
import "../../util/i18n.dart";
import "../../widgets/bars/action_bar.dart";
import "../../widgets/bars/app_bar.dart";
import "../../widgets/feedback/status_body.dart";
import "../../widgets/feedback/status_screen.dart";
import "../settings/settings_screen.dart";

/// Opens [ResetPinScreen] on [context]'s own navigator: from a PIN pad
/// that is not on the app's router (the lock screen, the scanner sheet).
Future<void> pushResetPin(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const ResetPinScreen()));

/// Forgot your PIN: the only way on is to delete everything and start
/// again.
class ResetPinScreen extends StatelessWidget {
  const ResetPinScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return StatusScreen(
      appBar: YiviAppBar(titleTranslationKey: "reset_pin.title"),
      actions: ActionBar(
        actions: [
          ActionBar.primary(
            label: context.tr("reset_pin.reset"),
            onTap: () => showConfirmDeleteDialog(context),
            danger: true,
          ),
          ActionBar.secondary(
            label: context.tr("ui.cancel"),
            onTap: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: StatusBody(
        discColor: YiviPalette.of(context).surface,
        picture: Padding(
          padding: const EdgeInsets.all(26),
          child: SvgPicture.asset(
            yiviAsset("reset/forgot_pin_illustration.svg"),
          ),
        ),
        title: context.tr("reset_pin.header"),
        message: context.tr("reset_pin.explanation"),
      ),
    );
  }
}

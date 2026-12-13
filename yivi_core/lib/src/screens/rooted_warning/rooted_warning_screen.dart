import "package:material_ui/material_ui.dart";

import "../../data/device_risk.dart";
import "../../theme/yivi_tone.dart";
import "../../util/i18n.dart";
import "../../widgets/bars/action_bar.dart";
import "../../widgets/feedback/status_body.dart";
import "../../widgets/feedback/status_screen.dart";

class RootedWarningScreen extends StatelessWidget {
  /// What the risk is: a rooted device, or an untrusted environment. The
  /// screen explains it in its own words.
  final DeviceRisk risk;

  final VoidCallback onAccept;

  const RootedWarningScreen({
    super.key,
    required this.risk,
    required this.onAccept,
  });

  @override
  Widget build(BuildContext context) {
    return StatusScreen(
      actions: ActionBar.single(
        key: const Key("warning_screen_accept_button"),
        label: context.tr("rooted_warning.accept_risk"),
        onTap: onAccept,
      ),
      body: StatusBody(
        icon: Icons.gpp_maybe_rounded,
        tone: YiviTone.warning,
        title: context.tr("rooted_warning.title"),
        message: context.tr(risk.explanationTranslationKey),
      ),
    );
  }
}

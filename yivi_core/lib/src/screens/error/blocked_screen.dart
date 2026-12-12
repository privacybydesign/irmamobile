import "package:material_ui/material_ui.dart";

import "../../models/clear_all_data_event.dart";
import "../../providers/irma_repository_provider.dart";
import "../../theme/yivi_tone.dart";
import "../../util/i18n.dart";
import "../../widgets/bars/action_bar.dart";
import "../../widgets/bars/app_bar.dart";
import "../../widgets/feedback/status_body.dart";
import "../../widgets/feedback/status_screen.dart";

class BlockedScreen extends StatelessWidget {
  const BlockedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Disable popping of this screen, as popping this is unwanted
    // (only way forward is and should be a reset, giving accidental access
    // to the wallet of a blocked account is unreasonable, even though credentials
    // can no longer be used)
    return PopScope(
      canPop: false,
      child: StatusScreen(
        appBar: YiviAppBar(
          titleTranslationKey: "error.blocked_title",
          leading: null,
        ),
        actions: ActionBar.single(
          label: context.tr("error.button_reset"),
          onTap: () =>
              repositoryOf(context).bridgedDispatch(ClearAllDataEvent()),
          danger: true,
        ),
        body: StatusBody(
          icon: Icons.block_rounded,
          tone: YiviTone.danger,
          title: context.tr("error.blocked_title"),
          message: context.tr("error.types.blocked"),
        ),
      ),
    );
  }
}

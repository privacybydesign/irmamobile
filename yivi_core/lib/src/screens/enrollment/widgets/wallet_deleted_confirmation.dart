import "package:material_ui/material_ui.dart";

import "../../../providers/irma_repository_provider.dart";
import "../../../util/after_frame.dart";
import "../../../widgets/feedback/dialog.dart";

/// Confirms a wipe with a dialog when it is first built, if the wallet was
/// deleted since the last enrollment screen. A dialog stays until the user
/// dismisses it, so they have the time to read it.
class WalletDeletedConfirmation extends StatefulWidget {
  final Widget child;

  const WalletDeletedConfirmation({super.key, required this.child});

  @override
  State<WalletDeletedConfirmation> createState() =>
      _WalletDeletedConfirmationState();
}

class _WalletDeletedConfirmationState extends State<WalletDeletedConfirmation> {
  @override
  void initState() {
    super.initState();

    // Post-frame: the navigator is only reachable once this subtree is mounted.
    afterFrame(() {
      if (!repositoryOf(context).consumeWalletDeleted()) return;

      showNoticeDialog(
        context,
        dialogKey: const Key("wallet_deleted_dialog"),
        titleKey: "enrollment.wallet_deleted.title",
        messageKey: "enrollment.wallet_deleted.body",
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

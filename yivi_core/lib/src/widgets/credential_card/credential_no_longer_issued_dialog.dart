import "package:flutter_i18n/flutter_i18n.dart";
import "package:material_ui/material_ui.dart";

import "../irma_dialog.dart";
import "../yivi_themed_button.dart";

/// Shown instead of opening the issue URL of a credential type the scheme no
/// longer issues. That URL can still be in the scheme while the issuer behind
/// it is gone, which left users on a 404 or a certificate warning.
class CredentialNoLongerIssuedDialog extends StatelessWidget {
  const CredentialNoLongerIssuedDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return IrmaDialog(
      title: FlutterI18n.translate(
        context,
        "credential.no_longer_issued.title",
      ),
      // Not "credential.deprecated": that one points to Add data, and this
      // dialog can be opened from there.
      content: FlutterI18n.translate(
        context,
        "credential.no_longer_issued.body",
      ),
      child: YiviThemedButton(
        key: const Key("credential_no_longer_issued_ok"),
        label: "action_feedback.ok",
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }
}

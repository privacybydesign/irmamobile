import "package:material_ui/material_ui.dart";

import "../../../models/schemaless/credential_store.dart";
import "../../../theme/theme.dart";
import "../../../widgets/base64_image.dart";
import "../../../widgets/credential_card/schemaless_yivi_credential_type_card.dart";

/// The identity documents proof of age can be read from, as they appear in the
/// credential store.
class ProofOfAgeDocumentSheet extends StatelessWidget {
  final List<CredentialDescriptor> documents;
  final void Function(CredentialDescriptor document) onChosen;

  const ProofOfAgeDocumentSheet({
    super.key,
    required this.documents,
    required this.onChosen,
  });

  @override
  Widget build(BuildContext context) {
    final theme = IrmaTheme.of(context);
    // The sheet adds no padding of its own; laid out like the add data list.
    return Padding(
      padding: EdgeInsets.fromLTRB(
        theme.defaultSpacing,
        0,
        theme.defaultSpacing,
        theme.defaultSpacing,
      ),
      child: Column(
        mainAxisSize: .min,
        spacing: theme.smallSpacing,
        children: [
          for (final document in documents)
            SchemalessYiviCredentialTypeCard(
              credentialImageBase64: document.image != null
                  ? Base64Image(
                      base64: document.image!.base64,
                      mimeType: document.image!.mimeType,
                    )
                  : null,
              credentialName: document.name,
              credentialId: document.credentialId,
              issuerName: document.issuer.name,
              trailingIcon: Icons.chevron_right,
              onTap: () => onChosen(document),
            ),
        ],
      ),
    );
  }
}

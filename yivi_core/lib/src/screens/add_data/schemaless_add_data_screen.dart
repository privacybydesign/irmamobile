import "package:flutter_i18n/flutter_i18n.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../data/proof_of_age.dart";
import "../../models/schemaless/credential_store.dart";
import "../../providers/irma_repository_provider.dart";
import "../../providers/nfc_availability_provider.dart";
import "../../providers/schemaless_credential_store_provider.dart";
import "../../theme/theme.dart";
import "../../util/navigation.dart";
import "../../util/nfc_credentials.dart";
import "../../widgets/base64_image.dart";
import "../../widgets/credential_card/schemaless_yivi_credential_type_card.dart";
import "../../widgets/irma_app_bar.dart";
import "../../widgets/irma_dialog.dart";
import "../../widgets/section_header.dart";
import "../../widgets/yivi_bottom_sheet.dart";
import "../../widgets/yivi_themed_button.dart";
import "widgets/proof_of_age_document_sheet.dart";

class SchemalessAddDataScreen extends ConsumerWidget {
  /// Shows an explanation that the credential cannot be loaded because the
  /// device has no NFC hardware.
  void _showNfcUnsupportedDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => IrmaDialog(
        title: FlutterI18n.translate(context, "data.add.nfc_unsupported.title"),
        content: FlutterI18n.translate(
          context,
          "data.add.nfc_unsupported.body",
        ),
        child: YiviThemedButton(
          label: "error.button_ok",
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  void _addDocument(
    BuildContext context,
    WidgetRef ref,
    CredentialDescriptor document, {
    bool proofOfAge = false,
  }) => IrmaRepositoryProvider.of(context).openIssueURL(
    context,
    document.credentialId,
    document.issueURL,
    ref,
    proofOfAge: proofOfAge,
  );

  void _chooseProofOfAgeDocument(
    BuildContext context,
    WidgetRef ref,
    List<CredentialStoreItem> store,
    CredentialDescriptor proofOfAge,
  ) => showYiviBottomSheet(
    context: context,
    titleKey: "data.add.proof_of_age.choose_document",
    centerTitle: true,
    child: ProofOfAgeDocumentSheet(
      documents: proofOfAgeDocuments(store, proofOfAge),
      onChosen: (document) {
        Navigator.of(context).pop();
        _addDocument(context, ref, document, proofOfAge: true);
      },
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = IrmaTheme.of(context);
    final storeItems = ref.watch(groupedCredentialStoreProvider);

    // Treat the device as NFC-capable while the check is loading or if it
    // fails: greying out a credential the user can actually obtain is worse
    // than showing it normally. Only a confirmed "no NFC chip" result greys
    // out the NFC-requiring credentials.
    final nfcAvailable = ref.watch(nfcAvailableProvider).value ?? true;

    return Scaffold(
      backgroundColor: theme.backgroundTertiary,
      appBar: IrmaAppBar(titleTranslationKey: "data.add.title"),
      body: SingleChildScrollView(
        padding: .all(theme.defaultSpacing),
        child: SafeArea(
          child: Column(
            spacing: theme.smallSpacing,
            crossAxisAlignment: .start,
            children: [
              switch (storeItems) {
                AsyncLoading() => Center(child: CircularProgressIndicator()),
                AsyncError(error: final error) => Center(
                  child: Text(
                    error.toString(),
                    style: TextStyle(color: theme.error),
                  ),
                ),
                AsyncData(value: final value) => Column(
                  crossAxisAlignment: .start,
                  spacing: theme.largeSpacing,
                  children: [
                    for (final CredentialStoreCategory(
                          :category,
                          :items,
                          :source,
                        )
                        in value)
                      Column(
                        crossAxisAlignment: .start,
                        spacing: theme.smallSpacing,
                        children: [
                          if (source == CredentialStoreSource.staging)
                            const SectionHeader("data.add.staging")
                          else if (source == CredentialStoreSource.demo)
                            const SectionHeader("data.add.demo")
                          // A credential without a category (irmago marshals
                          // it `omitempty`) groups under "", which would
                          // otherwise render as a blank gap above the cards.
                          else if (category.isNotEmpty)
                            SectionHeader.text(category),
                          Column(
                            spacing: theme.smallSpacing,
                            children: [
                              for (final CredentialStoreItem(:credential, :faq)
                                  in items)
                                () {
                                  final nfcBlocked =
                                      !nfcAvailable &&
                                      (isProofOfAge(credential.credentialId) ||
                                          credentialRequiresNfc(
                                            credential.credentialId,
                                          ));
                                  return SchemalessYiviCredentialTypeCard(
                                    credentialImageBase64:
                                        credential.image != null
                                        ? Base64Image(
                                            base64: credential.image!.base64,
                                            mimeType:
                                                credential.image!.mimeType,
                                          )
                                        : null,
                                    credentialName: credential.name,
                                    credentialId: credential.credentialId,
                                    issuerName: credential.issuer.name,
                                    trailingIcon: Icons.add_circle_sharp,
                                    disabled: nfcBlocked,
                                    disabledHint: nfcBlocked
                                        ? FlutterI18n.translate(
                                            context,
                                            "data.add.nfc_unsupported.hint",
                                          )
                                        : null,
                                    onTap: nfcBlocked
                                        ? () =>
                                              _showNfcUnsupportedDialog(context)
                                        : isProofOfAge(credential.credentialId)
                                        ? () => _chooseProofOfAgeDocument(
                                            context,
                                            ref,
                                            [
                                              for (final section in value)
                                                ...section.items,
                                            ],
                                            credential,
                                          )
                                        // A document goes straight to the
                                        // camera, without the details page.
                                        : credentialRequiresNfc(
                                            credential.credentialId,
                                          )
                                        ? () => _addDocument(
                                            context,
                                            ref,
                                            credential,
                                          )
                                        : () => context
                                              .pushSchemalessDataDetailsScreen(
                                                AddDataDetailsRouteParams(
                                                  credential: credential,
                                                  faq: faq,
                                                ),
                                              ),
                                  );
                                }(),
                            ],
                          ),
                        ],
                      ),
                    SizedBox(height: 25),
                  ],
                ),
              },
            ],
          ),
        ),
      ),
    );
  }
}

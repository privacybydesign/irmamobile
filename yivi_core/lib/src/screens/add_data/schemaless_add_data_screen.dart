import "package:flutter_i18n/flutter_i18n.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_svg/flutter_svg.dart";
import "package:material_ui/material_ui.dart";

import "../../../package_name.dart";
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

  void _chooseProofOfAgeDocument(
    BuildContext context,
    WidgetRef ref,
    ProofOfAgeOffering offering,
  ) => showYiviBottomSheet(
    context: context,
    titleKey: "data.add.proof_of_age.choose_document",
    child: ProofOfAgeDocumentSheet(
      documents: offering.documents,
      onChosen: (document) {
        Navigator.of(context).pop();
        startProofOfAge(context, ref, document);
      },
    ),
  );

  Widget _buildProofOfAge(
    BuildContext context,
    WidgetRef ref,
    List<ProofOfAgeOffering> offerings, {
    required bool nfcAvailable,
  }) {
    final theme = IrmaTheme.of(context);
    return Column(
      crossAxisAlignment: .start,
      spacing: theme.smallSpacing,
      children: [
        const SectionHeader("data.add.proof_of_age.section"),
        for (final offering in offerings)
          SchemalessYiviCredentialTypeCard(
            credentialImageBase64: SvgPicture.asset(yiviAsset("ui/age.svg")),
            credentialName: FlutterI18n.translate(
              context,
              "data.add.proof_of_age.name",
            ),
            credentialId: proofOfAgeId,
            issuerName: offering.staging
                ? FlutterI18n.translate(context, "data.add.staging")
                : offering.documents.map((d) => d.name).join(", "),
            trailingIcon: Icons.add_circle_sharp,
            disabled: !nfcAvailable,
            disabledHint: nfcAvailable
                ? null
                : FlutterI18n.translate(
                    context,
                    "data.add.nfc_unsupported.hint",
                  ),
            onTap: nfcAvailable
                ? () => _chooseProofOfAgeDocument(context, ref, offering)
                : () => _showNfcUnsupportedDialog(context),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = IrmaTheme.of(context);
    final storeItems = ref.watch(groupedCredentialStoreProvider);
    final proofOfAge = ref.watch(proofOfAgeOfferingsProvider);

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
                                      credentialRequiresNfc(
                                        credential.credentialId,
                                      );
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
                                        // A document goes straight to the
                                        // camera, without the details page.
                                        : credentialRequiresNfc(
                                            credential.credentialId,
                                          )
                                        ? () =>
                                              IrmaRepositoryProvider.of(
                                                context,
                                              ).openIssueURL(
                                                context,
                                                credential.credentialId,
                                                credential.issueURL,
                                                ref,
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
                    if (proofOfAge.isNotEmpty)
                      _buildProofOfAge(
                        context,
                        ref,
                        proofOfAge,
                        nfcAvailable: nfcAvailable,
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

import "dart:async";
import "dart:developer";

import "package:material_ui/material_ui.dart";

import "../../../models/certificate_events.dart";
import "../../../models/eudi_configuration.dart";
import "../../../providers/irma_repository_provider.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/feedback/app_toast.dart";
import "../../../widgets/feedback/spinner.dart";
import "../../../widgets/surfaces/inset_group.dart";
import "../widgets/shows_error_events.dart";
import "widgets/cert_manager_tile.dart";
import "widgets/provide_cert_dialog.dart";

class CertificateManagementScreen extends StatefulWidget {
  @override
  State<CertificateManagementScreen> createState() =>
      _CertificateManagementScreenState();
}

class _CertificateManagementScreenState
    extends State<CertificateManagementScreen>
    with ShowsErrorEvents {
  Future<void> _onInstallCertificate() async {
    final repo = repositoryOf(context);

    final newCert = await showDialog<NewCertificate>(
      context: context,
      builder: (context) => const ProvideCertDialog(),
    );

    if (newCert == null || newCert.pemContent.isEmpty || newCert.type.isEmpty) {
      return;
    }

    repo.bridgedDispatch(
      InstallCertificateEvent(
        type: newCert.type,
        pemContent: newCert.pemContent,
      ),
    );
  }

  void _onCertificateTileTap(String thumbprint) =>
      log("Tapped certificate with thumbprint $thumbprint");

  void _onRemoveCertificate(String type, Cert cert) {
    repositoryOf(context).bridgedDispatch(
      RemoveCertificateEvent(type: type, thumbprint: cert.thumbprint),
    );

    showAppToast(context, context.tr("debug.cert_management.removed"));
  }

  @override
  Widget build(BuildContext context) {
    final repo = repositoryOf(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: YiviPalette.of(context).background,
      appBar: YiviAppBar(
        titleTranslationKey: "debug.cert_management.title",
        actions: [
          YiviIconButton(
            icon: Icons.add,
            label: "Add",
            onTap: _onInstallCertificate,
          ),
        ],
      ),
      body: SafeArea(
        child: StreamBuilder<EudiConfiguration>(
          stream: repo.getEudiConfiguration(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return Center(child: Spinner());
            }
            final configuration = snapshot.data!;

            return ListView(
              padding: const EdgeInsets.fromLTRB(
                YiviSpace.x16,
                0,
                YiviSpace.x16,
                YiviSpace.x16,
              ),
              children: [
                InsetGroup(
                  header: context.tr("debug.cert_management.issuer_certs"),
                  children: [
                    for (final cert
                        in configuration.issuerCertificates ?? const <Cert>[])
                      CertManagerTile(
                        cert: cert,
                        onTap: () => _onCertificateTileTap(cert.thumbprint),
                        onDelete: () => _onRemoveCertificate("issuer", cert),
                      ),
                  ],
                ),
                InsetGroup(
                  header: context.tr("debug.cert_management.verifier_certs"),
                  children: [
                    for (final cert
                        in configuration.verifierCertificates ?? const <Cert>[])
                      CertManagerTile(
                        cert: cert,
                        onTap: () => _onCertificateTileTap(cert.thumbprint),
                        onDelete: () => _onRemoveCertificate("verifier", cert),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../data/irma_repository.dart";
import "../../providers/debug_schemes_provider.dart";
import "../../providers/irma_repository_provider.dart";
import "../../providers/wallet_cards_provider.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/i18n.dart";
import "../../widgets/bars/app_bar.dart";
import "../../widgets/feedback/app_toast.dart";
import "../../widgets/feedback/dialog.dart";
import "../../widgets/layout/column_stack.dart";
import "../../widgets/surfaces/inset_group.dart";
import "../../widgets/surfaces/list_row.dart";
import "../more/widgets/tiles.dart";
import "cert_management/cert_management_screen.dart";
import "debug_helper.dart";
import "scheme_management/scheme_management_screen.dart";
import "session/session_helper_screen.dart";
import "widgets/local_backends_tile.dart";

class DebugScreen extends ConsumerStatefulWidget {
  const DebugScreen({super.key});

  @override
  ConsumerState<DebugScreen> createState() => _DebugScreenState();
}

class _DebugScreenState extends ConsumerState<DebugScreen> {
  @override
  initState() {
    super.initState();
    // Asks for the schemes now, so they are there when a button needs them.
    ref.listenManual(debugSchemesProvider, (_, _) {});
  }

  /// Builds a debug issuance request from the schemes, once they are there.
  Future<String> _issuanceRequest(
    String Function(DebugHelper helper) build,
  ) async =>
      build(DebugHelper(schemes: await ref.read(debugSchemesProvider.future)));

  Future<void> _deleteAllDeletableCards(IrmaRepository repo) async {
    final confirmed = await showConfirmDialog(
      context,
      destructive: true,
      titleKey: "debug.delete_credentials.dialog.title",
      messageKey: "debug.delete_credentials.dialog.content",
    );

    if (!confirmed) return;

    // A card without instance ids cannot be deleted, as on its details.
    for (final card in ref.read(walletCardsProvider)) {
      if (card.credentialInstanceIds.isEmpty) continue;
      repo.deleteCredential(card.credentialInstanceIds);
    }

    if (!mounted) return;
    showAppToast(context, context.tr("debug.delete_credentials.success"));
  }

  void _onOpenSchemeManagement() async {
    final confirmed = await showConfirmDialog(
      context,
      titleKey: "debug.scheme_management.warning_dialog.title",
      messageKey: "debug.scheme_management.warning_dialog.content",
    );

    if (confirmed && mounted) {
      openColumnOrPush(
        context,
        source: "debug_schemes",
        builder: (context) => SchemeManagementScreen(),
      );
    }
  }

  void _onOpenCertManagement() async {
    final confirmed = await showConfirmDialog(
      context,
      titleKey: "debug.cert_management.warning_dialog.title",
      messageKey: "debug.cert_management.warning_dialog.content",
    );

    if (confirmed && mounted) {
      openColumnOrPush(
        context,
        source: "debug_certs",
        builder: (context) => CertificateManagementScreen(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = repositoryOf(context);
    final palette = YiviPalette.of(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: palette.background,
      appBar: YiviAppBar(titleTranslationKey: "debug.title"),
      body: BarInsetsBuilder(
        builder: (context, insets) => ListView(
          padding:
              insets +
              const EdgeInsets.fromLTRB(
                YiviSpace.x16,
                YiviSpace.x8,
                YiviSpace.x16,
                YiviSpace.x48,
              ),
          children: [
            InsetGroup(
              dividerIndent: ListRow.iconRowIndent,
              children: [
                Tile(
                  isLink: false,
                  iconData: Icons.list_alt,
                  iconFill: palette.squareBlue,
                  labelTranslationKey: "debug.scheme_management.title",
                  onTap: _onOpenSchemeManagement,
                ),
                Tile(
                  isLink: false,
                  iconData: Icons.verified_outlined,
                  iconFill: palette.squareGreen,
                  labelTranslationKey: "debug.cert_management.title",
                  onTap: _onOpenCertManagement,
                ),
                const LocalBackendsTile(),
              ],
            ),
            const SizedBox(height: YiviSpace.x24),
            InsetGroup(
              dividerIndent: ListRow.iconRowIndent,
              children: [
                Tile(
                  isLink: false,
                  iconData: Icons.badge,
                  iconFill: palette.squarePurple,
                  labelTranslationKey: "debug.issue_digid",
                  onTap: () async {
                    final digidIssuanceRequest = await _issuanceRequest(
                      (helper) => helper.digidProefIssuanceRequest(),
                    );
                    await repo.startTestSession(digidIssuanceRequest);
                  },
                ),
                Tile(
                  isLink: false,
                  iconData: Icons.exposure_plus_2,
                  iconFill: palette.squareAmber,
                  labelTranslationKey: "debug.random_issuance",
                  onTap: () async {
                    final randomIssuanceRequest = await _issuanceRequest(
                      (helper) => helper.randomIssuanceRequest(2),
                    );
                    await repo.startTestSession(randomIssuanceRequest);
                  },
                ),
                Tile(
                  isLink: false,
                  iconData: Icons.share,
                  iconFill: palette.squareRose,
                  labelTranslationKey: "debug.start_session",
                  onTap: () => openColumnOrPush(
                    context,
                    source: "debug_session",
                    builder: (context) => SessionHelperScreen(
                      initialRequest: DebugHelper.disclosureSessionRequest(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: YiviSpace.x24),
            InsetGroup(
              children: [
                Tile(
                  isLink: false,
                  iconData: Icons.delete_outline_rounded,
                  iconFill: palette.squareDanger,
                  labelTranslationKey: "debug.delete_credentials.delete",
                  danger: true,
                  onTap: () => _deleteAllDeletableCards(repo),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

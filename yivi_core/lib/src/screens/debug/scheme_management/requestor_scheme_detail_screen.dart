import "package:material_ui/material_ui.dart";

import "../../../models/debug_schemes.dart";
import "../../../models/scheme_events.dart";
import "../../../providers/irma_repository_provider.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/feedback/app_toast.dart";
import "../../../widgets/layout/column_stack.dart";
import "../../../widgets/surfaces/inset_group.dart";

class RequestorSchemeDetailScreen extends StatelessWidget {
  final DebugRequestorScheme requestorScheme;

  const RequestorSchemeDetailScreen({super.key, required this.requestorScheme});

  void _onDeleteScheme(BuildContext context) {
    repositoryOf(
      context,
    ).bridgedDispatch(RemoveRequestorSchemeEvent(schemeId: requestorScheme.id));
    closeColumnOrPop(context);

    if (!context.mounted) return;
    showAppToast(
      context,
      context.tr("debug.scheme_management.remove", {
        "scheme": requestorScheme.id,
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: YiviPalette.of(context).background,
      appBar: YiviAppBar(
        titleString: requestorScheme.id,
        actions: [
          YiviIconButton(
            icon: Icons.delete_outline_rounded,
            danger: true,
            label: "Delete",
            onTap: () => _onDeleteScheme(context),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(YiviSpace.pageSide),
        child: SafeArea(
          child: InsetGroup(
            children: [
              ListTile(
                title: const Text("Type"),
                subtitle: Text(
                  requestorScheme.demo
                      ? "Demo requestor scheme"
                      : "Production requestor scheme",
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import "package:material_ui/material_ui.dart";

import "../../../models/event.dart";
import "../../../providers/irma_repository_provider.dart";
import "../../../util/i18n.dart";
import "../../../widgets/feedback/app_toast.dart";
import "../../../widgets/layout/column_stack.dart";

/// Removes the scheme [id] with [removal], closes its page and says so.
void removeScheme(
  BuildContext context, {
  required String id,
  required BridgeEvent removal,
}) {
  repositoryOf(context).bridgedDispatch(removal);
  closeColumnOrPop(context);

  if (!context.mounted) return;
  showAppToast(
    context,
    context.tr("debug.scheme_management.remove", {"scheme": id}),
  );
}

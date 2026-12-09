import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../providers/local_backends_provider.dart";
import "../../../providers/preferences_provider.dart";
import "../../../theme/yivi_palette.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/feedback/dialog.dart";
import "../../../widgets/input/pill_text_field.dart";
import "../../more/widgets/tiles.dart";

/// Points the app at a backend setup on a developer's machine. With
/// `adb reverse` for its ports the host is "localhost"; otherwise the
/// machine's address on the local network.
class LocalBackendsTile extends ConsumerWidget {
  const LocalBackendsTile({super.key});

  static String _backendsSummary(WidgetRef ref) {
    final backends = ref.read(localBackendsProvider);
    return backends == null
        ? "Off"
        : "E-mail issuer ${backends.emailIssuer}\n"
              "E-mail link ${backends.keyshareEmailLink}";
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final current = ref.read(localBackendsProvider)?.host ?? "";
    final controller = TextEditingController(text: current);

    final host = await showDialog<String>(
      context: context,
      builder: (context) => YiviDialog(
        title: "Local backends",
        message: LocalBackendsTile._backendsSummary(ref),
        body: PillTextField(
          fieldKey: const Key("local_backend_host_field"),
          controller: controller,
          label: "Host",
          hint: "localhost",
        ),
        actions: [
          PrimaryPillButton(
            label: "Save",
            size: PillSize.regular,
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
          ),
          PillButton(
            label: "Off",
            style: PillStyle.text,
            size: PillSize.regular,
            onPressed: () => Navigator.of(context).pop(""),
          ),
        ],
      ),
    );
    controller.dispose();

    if (host != null) {
      await ref.read(preferencesProvider).localBackendHost.set(host);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final backends = ref.watch(localBackendsProvider);

    final palette = YiviPalette.of(context);
    return Tile(
      key: const Key("local_backends_tile"),
      isLink: false,
      iconData: Icons.dns_outlined,
      iconFill: YiviPalette.of(context).squareTeal,
      labelTranslationKey: "Local backends",
      onTap: () => _edit(context, ref),
      trailing: Text(
        backends == null ? "Off" : "On",
        style: palette.body(14).copyWith(color: palette.secondaryText),
      ),
    );
  }
}

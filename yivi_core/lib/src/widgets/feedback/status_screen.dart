import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "status_body.dart";

/// A screen that only says something (an error, a warning, "update
/// required"): its [body] between an optional [appBar] and the [actions] at
/// the bottom. The texts arrive translated.
class StatusScreen extends StatelessWidget {
  final PreferredSizeWidget? appBar;
  final StatusBody body;
  final Widget? actions;

  const StatusScreen({
    super.key,
    this.appBar,
    required this.body,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      extendBody: true,
      backgroundColor: YiviPalette.of(context).background,
      appBar: appBar,
      body: body,
      bottomNavigationBar: actions,
    );
  }
}

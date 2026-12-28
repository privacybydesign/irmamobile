import "package:flutter/semantics.dart";
import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../util/adaptive_layout.dart";
import "../bars/action_bar.dart";
import "status_body.dart";

/// A screen that only says something (an error, a warning, "update
/// required"): its [body] between an optional [appBar] and the [actions] at
/// the bottom. On a wide window (a tablet, a phone held sideways) the
/// buttons of an [ActionBar] stand under the text instead. The texts arrive
/// translated.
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
    final actions = this.actions;
    final underText = actions is ActionBar && isWideWindow(context);
    final appBar = this.appBar;
    return Scaffold(
      extendBodyBehindAppBar: true,
      extendBody: true,
      backgroundColor: YiviPalette.of(context).background,
      // A screen reader reads the bar first: the body starts behind it, at
      // the top of the screen, and would otherwise come first.
      appBar: appBar == null
          ? null
          : PreferredSize(
              preferredSize: appBar.preferredSize,
              child: Semantics(
                container: true,
                sortKey: const OrdinalSortKey(0),
                child: appBar,
              ),
            ),
      // Always around the body, so turning the device keeps its state.
      body: Semantics(
        container: true,
        sortKey: const OrdinalSortKey(1),
        child: StatusBodyActions(bar: underText ? actions : null, child: body),
      ),
      bottomNavigationBar: underText ? null : actions,
    );
  }
}

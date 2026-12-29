import "package:material_ui/material_ui.dart";

import "../../models/log_entry.dart";
import "../../providers/column_stack_provider.dart";
import "../../providers/pane_selection_provider.dart";
import "../../routing/pane_handoff.dart";
import "../../util/adaptive_layout.dart";
import "../../widgets/layout/column_stack.dart";
import "../activity/activity_entry.dart";
import "widgets/home_tab.dart";

// What the home tabs' pages hand to a detail pane when the phone turns
// sideways (PaneHandoff). Turned upright the home screen just shows the
// list: a pane's pick never opens a page of its own.

/// An activity entry on its own screen: in the Activity tab's pane.
Widget activityHandoff(LogInfo log, Widget child) {
  return PaneHandoff(
    paneAvailable: useHomePanes,
    onHandoff: (container) {
      container.read(homeTabProvider.notifier).select(HomeTab.activity);
      container.read(selectedActivityProvider.notifier).select(log);
    },
    // The party's page pushed from it moves beside the entry's pane.
    child: SubpageOwner(
      tab: HomeTab.activity,
      owner: ValueKey(logKey(log)),
      child: child,
    ),
  );
}

/// The key of [page] in the More tab's detail pane.
Key morePaneKey(MorePage page) => switch (page) {
  MorePage.settings => const Key("more_pane_settings"),
  MorePage.needHelp => const Key("more_pane_need_help"),
  MorePage.debug => const Key("more_pane_debug"),
};

/// A page under Instellingen or Hulp nodig? ([page]) on its own screen
/// (Taal, a step of Hulp nodig?): beside [page] in the More tab's column
/// stack, on a tablet and on a phone held sideways. [source] is the row on
/// [page] that opens it, [column] the page as a column.
Widget moreSubpageHandoff(
  MorePage page, {
  required Object source,
  required WidgetBuilder column,
  required Widget child,
}) {
  return PaneHandoff(
    paneAvailable: useHomePanes,
    onHandoff: (container) {
      container.read(homeTabProvider.notifier).select(HomeTab.more);
      container.read(selectedMorePageProvider.notifier).select(page);
      container
          .read(columnStacksProvider.notifier)
          .handOver(
            HomeTab.more,
            StackPage(source: source, builder: column),
            owner: morePaneKey(page),
          );
    },
    child: child,
  );
}

/// Instellingen or Veelgestelde vragen on their own screen: in the More
/// tab's pane, on a tablet and on a phone held sideways.
Widget morePageHandoff(MorePage page, Widget child) {
  return PaneHandoff(
    paneAvailable: useHomePanes,
    onHandoff: (container) {
      container.read(homeTabProvider.notifier).select(HomeTab.more);
      container.read(selectedMorePageProvider.notifier).select(page);
    },
    child: child,
  );
}

/// Who the pages pushed from under it belong to when the phone turns
/// sideways: the [tab] whose pane then shows [owner] (the key of its
/// detail pane: a card's details, an activity entry). Such a page then
/// moves into that tab's column stack.
class SubpageOwner extends InheritedWidget {
  final HomeTab tab;
  final Object owner;

  const SubpageOwner({
    super.key,
    required this.tab,
    required this.owner,
    required super.child,
  });

  static SubpageOwner? _of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SubpageOwner>();

  @override
  bool updateShouldNotify(SubpageOwner old) =>
      old.tab != tab || old.owner != owner;
}

/// Opens a further page from a page of a home tab: the issuer of a card,
/// its technical details, an activity entry, a party.
///
/// In a column beside the rail ([ColumnStack]) it comes in as the next
/// column ([column]); [source] says which row opened it (tinted while it
/// is open). Elsewhere [push] pushes it as today, wrapping the page in
/// what hands it to the column stack when the phone turns sideways.
void openSubpage(
  BuildContext context, {
  required Object source,
  required WidgetBuilder column,
  required void Function(Widget Function(Widget page) handoff) push,
}) {
  final stack = ColumnStack.maybeOf(context);
  if (stack != null) {
    stack.open(source: source, builder: column);
    return;
  }
  final owner = SubpageOwner._of(context);
  push(
    (page) => owner == null
        ? page
        : PaneHandoff(
            paneAvailable: useHomePanes,
            onHandoff: (container) {
              container.read(homeTabProvider.notifier).select(owner.tab);
              container
                  .read(columnStacksProvider.notifier)
                  .handOver(
                    owner.tab,
                    StackPage(source: source, builder: column),
                    owner: owner.owner,
                  );
            },
            child: page,
          ),
  );
}

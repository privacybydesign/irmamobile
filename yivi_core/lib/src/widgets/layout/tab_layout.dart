import "package:material_ui/material_ui.dart";

import "../../theme/yivi_space.dart";
import "../../util/adaptive_layout.dart";
import "../bars/app_bar.dart";
import "../bars/title_scroll_edge.dart";

/// Space the bottom of a tab's list keeps free, above the bottom safe area:
/// room for the tab bar on phones (floating on iOS, docked on Android, see
/// HomeNavigation), a plain margin where the tabs are a sidebar or a rail.
double bottomBarSpace(BuildContext context) {
  if (useHomePanes(context)) return 24;
  // Floating: the bar (62 high) ends 21 above the screen's bottom, so 49
  // above a home indicator's inset, or 86 where there is none; the rest is to
  // spare. Docked: the bar's 66 above the inset, and 12 to spare.
  return isIOSTheme(context) ? 112 : 78;
}

/// Where the large title of a home tab (Data, Notifications, More) starts,
/// below the status bar: under the bar's row (the Data tab's buttons are in
/// it) and 2 more.
const double tabTitleTop = YiviAppBar.toolbarHeight + 2;

/// Where it ends, for its `TitleScrollEdge`.
const double tabTitleBottom = tabTitleTop + TabLargeTitle.height;

/// The padding of a tab page's scrolling content: 16 at the sides, the large
/// title at [tabTitleTop] below the status bar, and above the bottom bar.
/// Held sideways there is no large title: the content starts under the
/// narrow bar ([ColumnTitleBar]).
EdgeInsets tabPagePadding(BuildContext context) {
  final padding = MediaQuery.paddingOf(context);
  return EdgeInsets.fromLTRB(
    YiviSpace.x16,
    padding.top +
        (usePhoneLandscape(context) ? ColumnTitleBar.bottom : tabTitleTop),
    YiviSpace.x16,
    padding.bottom + bottomBarSpace(context),
  );
}

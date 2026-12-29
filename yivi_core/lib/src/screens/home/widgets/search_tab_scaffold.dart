import "package:flutter/cupertino.dart" show CupertinoIcons;
import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/i18n.dart";
import "../../../widgets/bars/title_scroll_edge.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/input/search_input.dart";
import "../../../widgets/layout/two_pane.dart";
import "home_tab_top.dart";

/// A home tab with a search field. On a phone held upright [HomeTabTop]:
/// the large title, with the field up in the bar while searching. On a
/// wide window (a phone held sideways, a tablet either way up) the list has
/// a narrow bar instead ([ColumnTitleBar]), beside the [detail]: the title
/// in the middle, [leading] at its left, the search button and [trailing]
/// at its right, [rowExtras] under it; the search button swaps it for the
/// field. With nothing in the tab ([empty]) a wide window has no panes: the
/// narrow bar with the title and [trailing] over the whole width, the empty
/// tab under it.
class SearchTabScaffold extends StatelessWidget {
  final bool searching;

  /// The large title, translated.
  final String title;

  /// What the bar's search button says, translated.
  final String searchLabel;
  final Key searchButtonKey;

  /// The field under the large title, or the bar's search button.
  final VoidCallback onStartSearch;

  /// The field, [height] high: 44 in the bar, 48 over the list.
  final Widget Function(double height) field;

  /// Next to the field in the bar.
  final Widget barAction;

  /// In the bar of a phone held upright, while not searching.
  final Widget? leading;
  final Widget? trailing;
  final bool trailingTurnsIntoClose;

  /// Pinned under the bar of a phone held upright, [belowHeight] high.
  final Widget? below;
  final double belowHeight;

  /// Under the narrow bar over the list, [rowExtrasHeight] high in all
  /// (their gaps included).
  final List<Widget> rowExtras;
  final double rowExtrasHeight;

  /// The list; it starts its content under the bar or the row itself
  /// ([rowTop], [edge]).
  final Widget list;

  /// Beside the list in the pane layout; [placeholder] while there is none.
  final Widget? detail;
  final Widget? placeholder;

  /// Nothing in the tab yet: [list] is the empty tab.
  final bool empty;

  const SearchTabScaffold({
    super.key,
    required this.searching,
    required this.title,
    required this.searchLabel,
    required this.searchButtonKey,
    required this.onStartSearch,
    required this.field,
    required this.barAction,
    this.leading,
    this.trailing,
    this.trailingTurnsIntoClose = false,
    this.below,
    this.belowHeight = 0,
    this.rowExtras = const [],
    this.rowExtrasHeight = 0,
    required this.list,
    this.detail,
    this.placeholder,
    this.empty = false,
  });

  /// Where the narrow bar over the list ends, with [extras] high under it.
  static double edge(BuildContext context, {double extras = 0}) =>
      MediaQuery.paddingOf(context).top +
      ColumnTitleBar.bottom +
      (isTabletWindow(context) ? tabletFieldRow : 0) +
      extras;

  /// A tablet's list column has the search field itself under its bar's
  /// buttons, always: the field ([HomeTabSearchField.height]) and 12 under
  /// it.
  static const double tabletFieldRow = HomeTabSearchField.height + 12;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final panes = useHomePanes(context);
    final Widget body;
    if (!panes) {
      body = HomeTabTop(
        title: title,
        searching: searching,
        searchRow: Row(
          spacing: YiviSpace.x4,
          children: [
            Expanded(child: field(SearchInput.barHeight)),
            barAction,
          ],
        ),
        below: below,
        belowHeight: belowHeight,
        searchButtonKey: searchButtonKey,
        searchLabel: searchLabel,
        onSearch: onStartSearch,
        leading: leading,
        trailing: trailing,
        trailingTurnsIntoClose: trailingTurnsIntoClose,
        child: list,
      );
    } else if (empty) {
      // Over the whole width, so clear of the camera cut-out and the
      // rounded corner at the side, as the empty tab under it.
      final insets = MediaQuery.paddingOf(context);
      body = ColumnBarEdge(
        bar: Padding(
          padding: EdgeInsets.only(left: insets.left, right: insets.right),
          child: ColumnTitleBar(title: title, actions: [?trailing]),
        ),
        child: list,
      );
    } else if (isTabletWindow(context)) {
      // A tablet: the buttons at the bar's right (the tab's name is in the
      // capsule), and under them the field itself, to type in at once;
      // Cancel beside it while searching.
      body = TwoPane(
        list: ColumnBarEdge(
          extra: tabletFieldRow + rowExtrasHeight,
          bar: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // While searching the action beside the field takes over.
              ColumnTitleBar(
                title: title,
                actions: [?leading, if (!searching) ?trailing],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: HomeTabSearchField.height,
                      child: Row(
                        spacing: YiviSpace.x4,
                        children: [
                          Expanded(child: field(HomeTabSearchField.height)),
                          if (searching) barAction,
                        ],
                      ),
                    ),
                    ...rowExtras,
                  ],
                ),
              ),
            ],
          ),
          child: list,
        ),
        detail: detail,
        placeholder: placeholder,
      );
    } else {
      final bar = searching
          ? Padding(
              padding: const EdgeInsets.only(left: YiviSpace.x12, right: 4),
              child: Row(
                spacing: YiviSpace.x4,
                children: [
                  Expanded(child: field(SearchInput.barHeight)),
                  barAction,
                ],
              ),
            )
          : ColumnTitleBar(
              title: title,
              leading: leading,
              actions: [
                YiviIconButton(
                  key: searchButtonKey,
                  icon: CupertinoIcons.search,
                  label: searchLabel,
                  onTap: onStartSearch,
                  look: IconButtonLook.bar,
                ),
                ?trailing,
              ],
            );
      body = TwoPane(
        list: ColumnBarEdge(
          extra: rowExtrasHeight,
          bar: rowExtras.isEmpty
              ? bar
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    bar,
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: YiviSpace.x16,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: rowExtras,
                      ),
                    ),
                  ],
                ),
          child: list,
        ),
        detail: detail,
        placeholder: placeholder,
      );
    }
    return Scaffold(
      backgroundColor: palette.background,
      // The keyboard covers the tab; the list keeps clear of it itself.
      resizeToAvoidBottomInset: false,
      body: body,
    );
  }
}

/// The blue Cancel next to a search field (the red is for the main action).
class SearchCancelButton extends StatelessWidget {
  final String labelKey;
  final VoidCallback onPressed;

  const SearchCancelButton({
    required Key key,
    required this.labelKey,
    required this.onPressed,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) =>
      TextLink(label: context.tr(labelKey), onPressed: onPressed);
}

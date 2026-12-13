import "package:material_ui/material_ui.dart";

/// Width from which the app uses its tablet layouts: a sidebar instead of
/// the floating tab bar, and a list pane next to a detail pane.
const double expandedLayoutBreakpoint = 900;

/// Maximum width of the content column on phones in landscape and on
/// tablets in portrait or split view.
const double mediumContentMaxWidth = 640;

/// The most a readable column is wide on a tablet: a full-screen state, the
/// enrollment held upright, an issuance's details, an activity in a pane.
const double readableColumnWidth = 560;

/// The widest a details column is: an open card and its details (the card
/// lands where the details page draws it), an activity's details.
const double detailsColumnWidth = 460;

/// The most each column of a sideways two-column layout is wide (a session
/// screen's, a sheet step's): on a phone held sideways about the screen
/// less the safe areas, halved.
const double sidewaysColumnWidth = 399;

/// The room between the two columns of a sideways layout.
const double sidewaysColumnGap = 40;

/// The most a sideways two-column layout is wide, centred.
const double sidewaysMaxWidth = 2 * sidewaysColumnWidth + sidewaysColumnGap;

/// The most two columns are wide together on a tablet held sideways (the
/// enrollment's pages, a status screen with its disc on the left).
const double wideColumnsMaxWidth = 1000;

/// Width of the list pane in the tablet layouts.
const double listPaneWidth = 392;

/// Width of the sidebar in the tablet layouts.
const double sidebarWidth = 232;

/// Width from which the home screen has the sidebar with labels; below it
/// (a tablet or unfolded phone held sideways, an iPad held upright) the
/// narrow floating rail, so the details pane keeps its room.
const double sidebarBreakpoint = 1300;

/// Whether the home screen has the sidebar ([sidebarBreakpoint]).
bool useSidebar(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= sidebarBreakpoint;

/// Window height from which the PIN screen puts its header (the request
/// waiting behind the lock) apart, above the block with the keypad: below
/// it the room left over is too small, and the header joins the block.
const double tallWindowHeight = 700;

/// Window height below which an action bar puts its buttons in a row.
const double actionsInRowBelowHeight = 450;

/// Whether what the user sees follows iOS: the theme's platform, so a test
/// or the inspector can switch it. Platform APIs keep asking `dart:io` or
/// [defaultTargetPlatform].
bool isIOSTheme(BuildContext context) =>
    Theme.of(context).platform == TargetPlatform.iOS;

/// Whether the window is wider than it is high (held sideways).
bool isWiderThanHigh(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width > size.height;
}

bool isExpandedLayout(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= expandedLayoutBreakpoint;

/// Short side from which a window is a tablet's: an 11-inch iPad, an
/// unfolded phone held upright.
const double _tabletShortSide = 700;

/// Whether the window's short side is a tablet's ([_tabletShortSide]).
bool isTabletWindow(BuildContext context) =>
    MediaQuery.sizeOf(context).shortestSide >= _tabletShortSide;

/// Whether sheets are form sheets in the middle of the window, as on an
/// iPad: on the tablet layouts, and on any tablet window
/// ([isTabletWindow]), under the tablet breakpoint too. Phones, upright or
/// sideways, get the bottom sheet.
bool useFormSheet(BuildContext context) =>
    isExpandedLayout(context) || isTabletWindow(context);

/// A phone held sideways (or a narrow landscape split view): wider than
/// high, but narrower than the tablet layouts. The share and issuance
/// screens then keep who asks and the button in a panel at the left, and
/// sheets lay their content out in two columns.
bool usePhoneLandscape(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width < expandedLayoutBreakpoint && size.width > size.height;
}

/// From this width a sheet lays its content out in two columns: a phone
/// held sideways (an iPhone SE's sheet is 667 wide), an unfolded phone held
/// upright, a tablet's sheet held sideways. Upright phones are at most 440.
const double sheetColumnsWidth = 600;

/// The width of the sheet around its content; see [useSheetColumns].
class SheetWidthScope extends InheritedWidget {
  final double width;

  const SheetWidthScope({super.key, required this.width, required super.child});

  static double? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SheetWidthScope>()?.width;

  @override
  bool updateShouldNotify(SheetWidthScope old) => old.width != width;
}

/// Whether content lays itself out in two columns, with the sheet's compact
/// one-row header: in a sheet when the sheet is at least [sheetColumnsWidth]
/// wide, whatever way the device is held; elsewhere whenever the window is
/// wider than high.
bool useSheetColumns(BuildContext context) {
  final width = SheetWidthScope.of(context);
  if (width != null) return width >= sheetColumnsWidth;
  // Outside a sheet: whenever the window is wider than high, a phone held
  // sideways as well as an unfolded phone or a tablet, so a session screen
  // keeps its panel and button at the left on every one.
  return isWiderThanHigh(context);
}

/// The home tabs as a list with the picked item's details beside it: on a
/// tablet, and on a phone held sideways.
bool useHomePanes(BuildContext context) =>
    isExpandedLayout(context) || usePhoneLandscape(context);

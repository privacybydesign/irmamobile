import "dart:math" as math;

import "package:material_ui/material_ui.dart";

import "../theme/yivi_palette.dart";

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

/// Where a sideways layout's columns are in [room]: the left one's start, the
/// right one's, and how wide each is.
({double left, double right, double width}) sidewaysColumnsIn(double room) {
  final both = math.min(room, sidewaysMaxWidth);
  final left = (room - both) / 2;
  final width = (both - sidewaysColumnGap) / 2;
  return (left: left, right: left + width + sidewaysColumnGap, width: width);
}

/// The most two columns are wide together on a tablet held sideways (the
/// enrollment's pages, a status screen with its disc on the left).
const double wideColumnsMaxWidth = 1000;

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

/// Short side from which a window is a tablet's: an iPad, upright or
/// sideways. Every phone is under it, however wide it is held sideways (a
/// large iPhone is 956 by 440), and so is an unfolded phone.
const double _tabletShortSide = 700;

/// Whether the window is a tablet's ([_tabletShortSide]). With
/// [usePhoneLandscape] and [isWideWindow] the three questions the layouts
/// ask: a tablet, a phone held sideways, or either.
bool isTabletWindow(BuildContext context) =>
    MediaQuery.sizeOf(context).shortestSide >= _tabletShortSide;

/// Whether sheets are form sheets in the middle of the window, as on an
/// iPad: on a tablet. Phones, upright or sideways, get the bottom sheet.
bool useFormSheet(BuildContext context) => isTabletWindow(context);

/// A phone held sideways: wider than high, and not a tablet. The share and
/// issuance screens then keep who asks and the button in a panel at the
/// left, and sheets lay their content out in two columns.
bool usePhoneLandscape(BuildContext context) =>
    !isTabletWindow(context) && isWiderThanHigh(context);

/// A wide window: a tablet either way up, or a phone held sideways.
/// Everything but the upright phone.
bool isWideWindow(BuildContext context) =>
    isTabletWindow(context) || isWiderThanHigh(context);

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
/// tablet either way up, and on a phone held sideways.
bool useHomePanes(BuildContext context) => isWideWindow(context);

/// The fill of the row picked in a list beside its details: on a tablet,
/// where the list stays while pages open at the right, the rose of a
/// picked activity; elsewhere the tint.
Color pickedRowFill(BuildContext context) {
  final palette = YiviPalette.of(context);
  return isTabletWindow(context) ? palette.pickedFill : palette.tint;
}

/// The home tabs under a capsule of glass at the top of the window, the
/// list held at the left: a tablet on iOS. On Android a tablet keeps the
/// docked rail.
bool useHomeCapsule(BuildContext context) =>
    isTabletWindow(context) && isIOSTheme(context);

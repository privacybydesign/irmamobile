import "dart:math" as math;

import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/bars/floating_bar_placement.dart";
import "../../../widgets/layout/centred_max_width.dart";

/// The side margin of a sideways layout: the safe area (59 on an iPhone held
/// sideways), at least 16.
double sidewaysMargin(BuildContext context, {bool end = false}) {
  final insets = MediaQuery.paddingOf(context);
  final inset = end ? insets.right : insets.left;
  return math.max(YiviSpace.pageSide, inset);
}

/// Where the left column ([SidewaysLayout.panel]) starts on a screen with
/// its close button in the corner: 28 below the safe area. [context] is
/// under the bar, its top padding the bar's.
double _sidewaysPanelTop(BuildContext context) => 28 + _aboveBar(context);

/// Where the right column ([SidewaysLayout.content]) starts: 56 below the
/// safe area, clear of the bar's band it scrolls under.
double _sidewaysContentTop(BuildContext context) => 56 + _aboveBar(context);

double _aboveBar(BuildContext context) =>
    (MediaQuery.paddingOf(context).top - YiviAppBar.toolbarHeight).clamp(
      0.0,
      double.infinity,
    );

/// A session screen's sideways layout (the share screen's, the issuance's,
/// the done screen's), and the same on a tablet: two equal columns, 40
/// apart, inside the safe areas, each at most [sidewaysColumnWidth]; on
/// a wide screen centred. The [panel] at the left stays put (who asks, the
/// button); the [content] at the right scrolls.
class SidewaysLayout extends StatelessWidget {
  final Widget panel;
  final Widget content;

  const SidewaysLayout({super.key, required this.panel, required this.content});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: sidewaysMargin(context),
        right: sidewaysMargin(context, end: true),
      ),
      child: CentredMaxWidth(
        maxWidth: sidewaysMaxWidth,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: sidewaysColumnGap,
          children: [
            Expanded(child: panel),
            Expanded(child: content),
          ],
        ),
      ),
    );
  }
}

/// Whether a session screen is split in two columns, a [SessionPanel] at
/// the left and the rest at the right: on every wide window
/// ([isWideWindow]: a phone held sideways, a tablet either way up). Else
/// one column, the button in the bar at the bottom. In a sheet it asks the
/// sheet's width ([useSheetColumns]).
bool useSessionSplit(BuildContext context) =>
    _useSessionColumns(context) || useSheetColumns(context);

/// Whether a request (sharing, signing) is one column in the middle of the
/// window: on a tablet, either way up, as iPadOS shows a task that takes
/// the whole screen. The bar's buttons stay in the window's corners (close
/// at the right, back at the left), the content is [sessionColumnWidth]
/// wide and stands in the middle of the height, and the one button is
/// pinned at the bottom, [sessionColumnButtonWidth] wide. Not in a sheet.
bool useSessionColumn(BuildContext context) =>
    isTabletWindow(context) && SheetWidthScope.of(context) == null;

/// Whether a request's pages are split in two columns ([useSessionSplit]):
/// on a phone held sideways. A tablet has one column ([useSessionColumn]).
bool useRequestSplit(BuildContext context) =>
    useSessionSplit(context) && !useSessionColumn(context);

/// A request's one column on a tablet, and its button.
const double sessionColumnWidth = 520;
const double sessionColumnButtonWidth = 360;

/// A tablet's one column ([useSessionColumn]): the button
/// [sessionColumnButtonWidth] wide in the middle, not as wide as the bar.
Widget sessionColumnButton(BuildContext context, Widget button) =>
    useSessionColumn(context)
    ? Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: sessionColumnButtonWidth),
          child: button,
        ),
      )
    : button;

/// The side padding of a request's page content: [YiviSpace.pageSide]
/// inside the safe area; on a tablet as much as leaves the content
/// [sessionColumnWidth] wide in the middle.
double requestPageSide(BuildContext context, double inset) {
  final side = YiviSpace.pageSide + inset;
  if (!useSessionColumn(context)) return side;
  return math.max(
    side,
    (MediaQuery.sizeOf(context).width - sessionColumnWidth) / 2,
  );
}

/// The left column of a split session screen ([SidewaysLayout.panel]): [top]
/// (the title, who asks, the result's picture) scrolls if it doesn't fit;
/// [action] (the button, with [above] it a reason) stays at the bottom, as
/// low as a full screen's buttons. One rule for every session screen: from
/// [_sidewaysPanelTop], no inset at the start, down to
/// [FloatingBarPlacement.buttonBottom].
class SessionPanel extends StatelessWidget {
  final Widget? top;

  /// None: iOS after sharing on the same phone, where the way back is ◀.
  final Widget? action;
  final Widget? above;

  /// [top] is a picture (a result's cards, paper or disc): it shrinks to
  /// fit the room above [action], keeping its shape, instead of scrolling.
  final bool fitTop;

  /// [action] right under [top] (32 between them), not at the bottom: who
  /// asks and the button as one block at the top of the held column of a
  /// request on a tablet. Scrolls together when it doesn't fit.
  final bool actionUnderTop;

  const SessionPanel({
    super.key,
    required this.top,
    required this.action,
    this.above,
    this.fitTop = false,
    this.actionUnderTop = false,
  });

  @override
  Widget build(BuildContext context) {
    final above = this.above;
    final action = this.action;
    if (actionUnderTop) {
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          0,
          _sidewaysPanelTop(context),
          0,
          FloatingBarPlacement.buttonBottom(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?top,
            if (action != null) ...[
              const SizedBox(height: YiviSpace.x32),
              if (above != null) ...[
                above,
                const SizedBox(height: YiviSpace.x12),
              ],
              action,
            ],
          ],
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(
        0,
        _sidewaysPanelTop(context),
        0,
        FloatingBarPlacement.buttonBottom(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: fitTop
                ? LayoutBuilder(
                    // As wide as the column, as high as it needs; scaled
                    // down when that is higher than the room.
                    builder: (context, room) => FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topCenter,
                      child: SizedBox(width: room.maxWidth, child: top),
                    ),
                  )
                : SingleChildScrollView(child: top),
          ),
          if (action != null) ...[
            const SizedBox(height: YiviSpace.x16),
            if (above != null) ...[
              above,
              const SizedBox(height: YiviSpace.x12),
            ],
            action,
          ],
        ],
      ),
    );
  }
}

/// The right column of a split session screen ([SidewaysLayout.content]):
/// [children] scrolling from [_sidewaysContentTop], clear of the home
/// indicator at the end.
class SessionPanelContent extends StatelessWidget {
  final List<Widget> children;

  /// The scroll view's own key.
  final Key? scrollKey;

  /// The room between the children.
  final double spacing;

  final ScrollController? controller;

  const SessionPanelContent({
    super.key,
    required this.children,
    this.scrollKey,
    this.spacing = 0,
    this.controller,
  });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    key: scrollKey,
    controller: controller,
    padding: EdgeInsets.fromLTRB(
      YiviSpace.x4,
      _sidewaysContentTop(context),
      0,
      56 + MediaQuery.paddingOf(context).bottom,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: spacing,
      children: children,
    ),
  );
}

/// Whether the session screens use their two-column tablet layouts: on a
/// tablet held upright. Wider than high they use the layout of a phone held
/// sideways instead ([useSheetColumns]): who asks and the button in a panel
/// at the left, what is shared scrolling at the right.
bool _useSessionColumns(BuildContext context) {
  return isTabletWindow(context) && !isWiderThanHigh(context);
}

import "dart:math" as math;

import "package:flutter/foundation.dart";
import "package:flutter/rendering.dart";
import "package:flutter/scheduler.dart";
import "package:material_ui/material_ui.dart";

import "../../theme/back_swipe_transitions.dart";
import "../../theme/yivi_corners.dart";
import "../../theme/yivi_motion.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/adaptive_layout.dart";
import "../../util/after_frame.dart";
import "../../util/i18n.dart";
import "../../util/laid_out_box.dart";
import "../bars/app_bar.dart";
import "../bars/compact_bar.dart";
import "../bars/route_fixed_bar.dart";
import "../bars/scroll_edge.dart";
import "../buttons/close_button.dart";
import "../buttons/pill_buttons.dart";
import "../layout/holds_room.dart";
import "../layout/own_heroes.dart";
import "../surfaces/surface.dart";
import "form_sheet_frame.dart";
import "pull_to_dismiss_physics.dart";
import "sheet_actions.dart";
import "sheet_layout.dart";
import "sheet_metrics.dart";

export "sheet_metrics.dart";

part "form_sheet_route.dart";
part "sheet_header.dart";
part "sheet_page.dart";
part "sheet_pages.dart";
part "sheet_route.dart";
part "sheet_scopes.dart";
part "sheet_surface.dart";

/// Under [child] (pages in a navigator of their own, with a bar or buttons
/// over it), a sheet opens over everything: on the app's root navigator
/// instead of the nearest one.
class SheetsOverEverything extends InheritedWidget {
  const SheetsOverEverything({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SheetsOverEverything>() != null;

  @override
  bool updateShouldNotify(SheetsOverEverything oldWidget) => false;
}

/// Shows [builder]'s content in the app's one sheet: a full-width sheet
/// attached to the bottom of the screen, as tall as a native iOS sheet (its
/// top at the top of the safe area, where the Data tab's search field
/// starts), that closes on a tap outside it or a drag down. It is a page
/// route, so a [Hero] can fly into it. On tablets ([useFormSheet]) it
/// floats in the middle, 572 wide, with more air ([SheetMetrics.tablet]).
///
/// A [standalone] sheet is one thing on its own (a filter, a country, an
/// explanation) rather than the steps of a flow (adding a card, a document,
/// an e-mail address, the scanner): on a phone held sideways it is 650 wide
/// in the middle, the screen beside it, where a flow's sheet spans the safe
/// area; on a tablet it is as tall as its content ([SheetPage.fit]), where
/// a flow's sheet keeps one height on every step. Held upright on a phone
/// the two are the same.
///
/// With [compactOnTablet] (the QR scanner) a tablet's sheet keeps the
/// smaller form sheet of before (540 by at most 720) and the phone's room
/// inside ([SheetMetrics.phone]); its cross is at the top right as on any
/// tablet sheet without a way back or on.
///
/// To ask before it closes (for example while something is under way in it),
/// wrap the content in a [SheetConfirmDismiss].
///
/// The sheet adds no padding of its own: the content starts with a
/// [SheetHeader] (or is a [SheetPage]) and pads its body 16 from
/// the sides. Its bottom padding, clear of the home indicator, is in
/// `MediaQuery.paddingOf(context).bottom`, so a list can scroll under the
/// bottom edge.
Future<T?> showSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  SheetMotion motion = SheetMotion.standard,
  bool standalone = false,
  bool compactOnTablet = false,
}) {
  if (useFormSheet(context)) {
    // A page route, as on the phone, so heroes fly into the sheet (they
    // don't into a dialog's popup route).
    return Navigator.of(context, rootNavigator: true).push(
      _FormSheetRoute<T>(
        builder: builder,
        standalone: standalone,
        compact: compactOnTablet,
        barrierLabel: MaterialLocalizations.of(
          context,
        ).modalBarrierDismissLabel,
      ),
    );
  }
  return Navigator.of(
    context,
    rootNavigator: SheetsOverEverything.of(context),
  ).push(
    _SheetRoute<T>(
      builder: builder,
      motion: motion,
      standalone: standalone,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    ),
  );
}

/// How a phone sheet slides up and down: how long, on which curve, and how
/// long it waits before it goes down (a card that lands while the sheet
/// goes).
class SheetMotion {
  final Duration open;
  final Duration close;
  final Curve openCurve;
  final Curve closeCurve;
  final Duration closeDelay;

  const SheetMotion({
    required this.open,
    required this.close,
    this.openCurve = Curves.easeOutCubic,
    this.closeCurve = Curves.easeInCubic,
    this.closeDelay = Duration.zero,
  });

  /// Every other sheet.
  static const standard = SheetMotion(
    open: YiviMotion.page,
    close: Duration(milliseconds: 320),
  );

  /// A sheet over the share screen (the message, choosing what to add): it
  /// goes down a beat after it is told to.
  static const share = SheetMotion(
    open: Duration(milliseconds: 380),
    close: Duration(milliseconds: 320),
    openCurve: YiviMotion.ease,
    closeCurve: YiviMotion.leave,
    closeDelay: Duration(milliseconds: 120),
  );

  /// The sheet a card is added in.
  static const issue = SheetMotion(
    open: YiviMotion.page,
    close: Duration(milliseconds: 360),
    openCurve: YiviMotion.ease,
    closeCurve: YiviMotion.leave,
  );

  SheetMotion copyWith({Duration? closeDelay}) => SheetMotion(
    open: open,
    close: close,
    openCurve: openCurve,
    closeCurve: closeCurve,
    closeDelay: closeDelay ?? this.closeDelay,
  );
}

/// Makes the sheet at [context] wait [delay] before it goes down, the next
/// time it closes: a card is picked up first and lands while it goes.
void _delayClose(BuildContext context, Duration delay) {
  final route = _sheetRouteOf(context);
  if (route is _SheetRoute) {
    route.motion = route.motion.copyWith(closeDelay: delay);
  }
}

/// The dim over the page under a sheet: the phone's sheet and every form
/// sheet on a tablet.
const sheetDim = Color(0x470C1824);

/// Closes the sheet [context] is in: at once, or, while something in it does
/// not let it go ([SheetConfirmDismiss]), by asking that first. A
/// close, not a step back: a [NavigatorPopHandler] in the sheet (a flow
/// with screens of its own, that steps back on the system back) sees
/// [_sheetClosing] and leaves its screens as they are.
void _closeSheet(BuildContext context) {
  final route = _sheetRouteOf(context);
  if (route is _SheetRoute) {
    route._close();
  } else {
    (route?.navigator ?? Navigator.of(context)).maybePop();
  }
}

/// The route of the sheet [context] is in: also from a page of its
/// [SheetPages], which is a route of the pages' own navigator.
ModalRoute<dynamic>? _sheetRouteOf(BuildContext context) {
  final route = ModalRoute.of(context);
  if (route is! _SheetPageRoute) return route;
  final outer = route.navigator?.context;
  return outer == null ? null : ModalRoute.of(outer);
}

/// Whether the pop that a [PopScope] or [NavigatorPopHandler] at [context]
/// is told about is the sheet being closed, rather than the system back.
bool _sheetClosing(BuildContext context) {
  final route = _sheetRouteOf(context);
  return route is _SheetRoute && route._closeAsked;
}

/// A hand on the sheet at [context]: whether a drag or pull of it is under
/// way ([dragging], until the sheet has settled after it), and how far up
/// the sheet is meanwhile ([shown]: 1 all the way up, 0 gone). Null outside
/// a sheet.
SheetHand? _sheetHand(BuildContext context) {
  final route = _sheetRouteOf(context);
  if (route is! _SheetRoute) return null;
  return (dragging: route._hand, shown: route.animation!);
}

/// Asks before the sheet around it closes, while [ask] is true: a tap outside
/// the sheet, its close button or the system back then runs [confirm]
/// instead, and the sheet closes only when that returns true. A drag or pull
/// down does not move the sheet then; its list just scrolls. While [ask] is
/// false the sheet closes as usual.
class SheetConfirmDismiss extends StatelessWidget {
  final bool ask;
  final Future<bool> Function() confirm;
  final Widget child;

  const SheetConfirmDismiss({
    super.key,
    required this.ask,
    required this.confirm,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !ask,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      // The sheet's navigator, also from a page of its pages.
      final navigator =
          _sheetRouteOf(context)?.navigator ?? Navigator.of(context);
      if (await confirm() && navigator.mounted) navigator.pop();
    },
    child: child,
  );
}

/// A page of [SheetPages] with screens of its own (adding a document):
/// while [enabled], a back swipe on the page goes back one of its screens,
/// following the finger, instead of back a page of the sheet.
abstract interface class SheetInnerSwipe {
  /// Whether a swipe that starts now goes back a screen in the page.
  bool get enabled;

  void start();

  /// [delta]: the part of the page's width the finger moved, to the right.
  void update(double delta);

  /// [velocity]: the finger's speed when let go, in page widths per second,
  /// to the right.
  void end(double velocity);
}

/// How a sheet page shows each button of its bar while pages change: the
/// button at [spot] ([child]), which is [look] (compared with the other
/// page's at the same spot).
typedef SheetButtonHold =
    Widget Function(BarSpot spot, Object look, Widget child);

/// A hand on a sheet: whether a drag or pull of it is under way
/// ([dragging], until the sheet has settled after it), and how far up the
/// sheet is meanwhile ([shown]: 1 all the way up, 0 gone).
typedef SheetHand = ({ValueListenable<bool> dragging, Animation<double> shown});

/// The sheet around a context: the phone's sheet, a tablet's form sheet,
/// or none. Each getter looks it up when it is read, and has an answer
/// outside a sheet too.
final class Sheet {
  const Sheet._(this._context);

  final BuildContext _context;

  static Sheet of(BuildContext context) => Sheet._(context);

  /// A tablet's form sheet, floating in the middle of the window.
  bool get floating => _SheetFloating.of(_context);

  /// The pop scopes in the sheet are being told about a close by its close
  /// button (not the system back).
  bool get closing => _sheetClosing(_context);

  /// The hand on the sheet; null outside one.
  SheetHand? get hand => _sheetHand(_context);

  /// Closes the sheet, through a scope that may ask first; outside a sheet
  /// the route is asked to pop.
  void close() => _closeSheet(_context);

  /// The sheet waits [delay] before it goes when it is next closed; nothing
  /// outside a sheet.
  void delayClose(Duration delay) => _delayClose(_context, delay);

  /// The way on goes in the bar: where a sheet has columns (a phone held
  /// sideways), also outside a sheet, and on a tablet's sheet on a page
  /// where you type.
  static bool actionInBar(BuildContext context) => _actionInBar(context);
}

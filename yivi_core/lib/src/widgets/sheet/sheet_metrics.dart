import "package:material_ui/material_ui.dart";

/// The room in a sheet: how far its content and buttons keep from its
/// sides, how much taller its rows are, and where its bar and bottom
/// button sit. A tablet's sheet has more air ([tablet]); every other
/// sheet the phone's ([phone]). Text sizes are the same in both.
@immutable
class SheetMetrics {
  /// From the sheet's sides to its content and its buttons at the bottom.
  final double side;

  /// Added to the least height of a row ([ListRow]).
  final double rowExtra;

  /// Around the bar's buttons (the bar is 64 high on both).
  final EdgeInsets bar;

  /// Under the button at the bottom of a floating sheet; null: where a
  /// full screen has it (the phone's sheet ends at the screen's edge).
  final double? buttonBottom;

  /// Under a sheet's content, above the room the device takes at the bottom.
  static const double contentBottom = 20;

  /// Under scrolled content that ends above the page's note or buttons.
  static const double aboveBottom = 16;

  /// On a phone held sideways: from the sheet's sides to its two columns and
  /// the buttons under them.
  static const double sidewaysSide = 20;

  const SheetMetrics._({
    required this.side,
    required this.rowExtra,
    required this.bar,
    this.buttonBottom,
  });

  /// Every sheet on a phone, and the QR scanner's on a tablet.
  static const phone = SheetMetrics._(
    side: 16,
    rowExtra: 0,
    bar: EdgeInsets.fromLTRB(16, 16, 16, 4),
  );

  /// A tablet's sheet: 32 from the sides, rows 16 taller, the buttons
  /// in the 64 high bar 14 from its edges and centred in it, and the button
  /// at the bottom 28 above the sheet's edge.
  static const tablet = SheetMetrics._(
    side: 32,
    rowExtra: 16,
    bar: EdgeInsets.fromLTRB(14, 10, 14, 10),
    buttonBottom: 28,
  );

  /// Whether these are a tablet's.
  bool get roomy => rowExtra > 0;

  /// The metrics of the sheet around [context]; [phone] outside a sheet.
  static SheetMetrics of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<SheetMetricsScope>()
          ?.metrics ??
      phone;
}

/// Hands a sheet's [SheetMetrics] to its content.
class SheetMetricsScope extends InheritedWidget {
  final SheetMetrics metrics;

  const SheetMetricsScope({
    super.key,
    required this.metrics,
    required super.child,
  });

  @override
  bool updateShouldNotify(SheetMetricsScope old) => old.metrics != metrics;
}

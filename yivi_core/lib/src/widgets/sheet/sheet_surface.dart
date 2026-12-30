part of "sheet.dart";

/// The look of every sheet: solid, corners of 38 (concentric with a
/// 44 close button inset 16). Attached to the bottom edge it has square
/// bottom corners, which the screen's own corners round off.
class _SheetSurface extends StatefulWidget {
  final bool attached;

  /// Its full height; lower while a page fits its content.
  final double height;
  // Room for the home indicator, handed to the content as its bottom padding.
  final double bottomInset;

  /// The keyboard's height: the content (its scroll view and pinned buttons)
  /// ends above it, the sheet itself does not move or grow.
  final double keyboard;
  final Widget child;

  /// See [showSheet]: in a flow (not standalone) a floating sheet never
  /// gets lower from one page to the next.
  final bool standalone;

  /// Told whether the sheet is lower than [height] (or on its way there), so
  /// the route leaves the page above it uncovered.
  final ValueChanged<bool>? onFitted;

  /// The room inside it.
  final SheetMetrics metrics;

  const _SheetSurface({
    required this.attached,
    required this.height,
    this.bottomInset = 0,
    this.keyboard = 0,
    this.standalone = false,
    this.onFitted,
    this.metrics = SheetMetrics.phone,
    required this.child,
  });

  static const _radius = Radius.circular(YiviCorners.sheet);

  @override
  State<_SheetSurface> createState() => _SheetSurfaceState();
}

class _SheetSurfaceState extends State<_SheetSurface>
    with SingleTickerProviderStateMixin {
  /// The height a page that fits its content asks for ([SheetPage.fit]);
  /// null: full height.
  double? _fit;

  /// No page has said yet how high it wants the sheet: the first answer
  /// is taken at once, while the sheet is still coming up.
  bool _first = true;

  /// The height laid out now, between full and fitted while it changes.
  late final _height = AnimationController.unbounded(vsync: this);

  /// The height of the frame the last report was measured in.
  double _laidOut = 0;

  @override
  void dispose() {
    _height.dispose();
    super.dispose();
  }

  /// A page's report: [slack] is how much room its content leaves (negative
  /// when it scrolls), null when it wants the full height.
  void _report(double? slack) {
    if (!mounted) return;
    final full = widget.height;
    double? fit;
    if (slack != null) {
      final wanted = _laidOut - slack;
      // Nearly full: just full.
      fit = wanted >= full - 24 ? null : wanted;
    }
    // A tablet's sheet in a flow keeps one height on every step: it grows to
    // a taller page, and stays there.
    if (!widget.attached && !widget.standalone && !_first) {
      final now = _fit;
      if (now == null || (fit != null && fit < now)) fit = now;
    }
    if (fit == _fit && !_first) return;
    if (fit != null && _fit != null && (fit - _fit!).abs() < 0.5) return;
    final wasFirst = _first;
    _first = false;
    _fit = fit;
    final target = fit ?? full;
    if (fit != null) widget.onFitted?.call(true);
    if (wasFirst || MediaQuery.disableAnimationsOf(context)) {
      _height.value = target;
      if (fit == null) widget.onFitted?.call(false);
      setState(() {});
      return;
    }
    // Grows into the full sheet while the next page slides in (or back to
    // the fitted one as it slides out), as a low sheet grows into the one a
    // card is added in.
    _height
        .animateTo(
          target,
          duration: const Duration(milliseconds: 450),
          curve: YiviMotion.ease,
        )
        .whenCompleteOrCancel(() {
          if (mounted && _fit == null) widget.onFitted?.call(false);
        });
  }

  @override
  Widget build(BuildContext context) {
    final attached = widget.attached;
    final full = widget.height;
    if (_first || (_fit == null && !_height.isAnimating)) {
      _height.value = _fit ?? full;
    }
    final keyboard = widget.keyboard;
    final bottomInset = widget.bottomInset;
    final palette = YiviPalette.of(context);
    final radius = attached
        ? const BorderRadius.vertical(top: _SheetSurface._radius)
        : const BorderRadius.all(_SheetSurface._radius);
    final shape = RoundedRectangleBorder(borderRadius: radius);
    final media = MediaQuery.of(context);
    // Solid, at the sheet level: in light the page colour, so its white cards stand out without a shadow; in dark below
    // the raised cards in it ([YiviPaletteScope]).
    final fill = palette.sheet;
    final sheet = Surface(
      key: const Key("sheet_surface"),
      fill: fill,
      shape: shape,
      // Its content lays out by the sheet's width, not the screen's
      // (useSheetColumns).
      child: LayoutBuilder(
        builder: (context, constraints) => SheetWidthScope(
          width: constraints.maxWidth,
          child: ClipPath(
            clipper: ShapeBorderClipper(shape: shape),
            child: _SheetHeight(
              height: _height,
              onLaidOut: (h) => _laidOut = h,
              covered: (h) => attached ? keyboard : _covered(h),
              child: MediaQuery(
                data: media.copyWith(
                  padding: media.padding.copyWith(
                    top: 0,
                    bottom: SheetMetrics.contentBottom + bottomInset,
                    // In landscape the sheet sits between the side insets.
                    left: 0,
                    right: 0,
                  ),
                  // The device's inset where the sheet meets the bottom edge,
                  // so a button lands where it does on a full screen.
                  viewPadding: media.viewPadding.copyWith(
                    top: 0,
                    bottom: attached ? media.viewPadding.bottom : 0,
                  ),
                ),
                // Its bar has the way on at the bottom when it floats.
                child: _SheetFloating(
                  floating: !attached,
                  standalone: widget.standalone,
                  child: SheetMetricsScope(
                    metrics: widget.metrics,
                    child: _SheetFit(
                      report: _report,
                      // Cards on the sheet one level above it.
                      child: YiviPaletteScope.onSheet(child: widget.child),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (attached) return sheet;
    // Floating, a sheet lower than the full one sits in the middle of where
    // the full one would be, or of what the keyboard leaves of it.
    return AnimatedBuilder(
      animation: _height,
      child: sheet,
      builder: (context, child) => Padding(
        padding: EdgeInsets.only(top: _above(_height.value)),
        child: child,
      ),
    );
  }

  /// Floating: how far below the top of the full sheet's place a sheet
  /// [height] high starts, centred in what the keyboard leaves of it.
  double _above(double height) =>
      math.max(0.0, (widget.height - widget.keyboard - height) / 2);

  /// Floating: how much of a sheet [height] high the keyboard covers.
  double _covered(double height) => math.max(
    0.0,
    _above(height) + height - (widget.height - widget.keyboard),
  );
}

/// The sheet's height while it changes between fitting its content and
/// full. Tells [onLaidOut] the height of every layout.
class _SheetHeight extends StatelessWidget {
  final Animation<double> height;
  final ValueChanged<double> onLaidOut;

  /// How much of the sheet, at a height, the keyboard covers: the content
  /// ends above it.
  final double Function(double height) covered;
  final Widget child;

  const _SheetHeight({
    required this.height,
    required this.onLaidOut,
    required this.covered,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: height,
      child: child,
      builder: (context, child) {
        onLaidOut(height.value);
        return SizedBox(
          height: height.value,
          child: Padding(
            padding: EdgeInsets.only(bottom: covered(height.value)),
            child: child,
          ),
        );
      },
    );
  }
}

/// Where a page of a sheet tells it how high it wants to be: see
/// [SheetPage.fit].
class _SheetFit extends InheritedWidget {
  final ValueChanged<double?> report;

  const _SheetFit({required this.report, required super.child});

  static ValueChanged<double?>? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SheetFit>()?.report;

  @override
  bool updateShouldNotify(_SheetFit old) => old.report != report;
}

/// Tells a [SheetScrollView] in a page that fits its content to measure
/// it ([SheetPage.fit]); only on the page on top.
class _FitPage extends InheritedWidget {
  final ValueChanged<double?> report;

  const _FitPage({required this.report, required super.child});

  static _FitPage? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FitPage>();

  @override
  bool updateShouldNotify(_FitPage old) => old.report != report;
}

part of "sheet.dart";

/// Whether the sheet around [context] floats in the middle of the window
/// (a tablet's sheet) rather than being attached to the bottom edge. Its
/// way on is then at the bottom, full width, unless the page is one where
/// you type ([_SheetTyping]).
///
/// It also says whether the sheet is [showSheet]'s standalone one.
class _SheetFloating extends InheritedWidget {
  final bool floating;
  final bool standalone;

  const _SheetFloating({
    required this.floating,
    required this.standalone,
    required super.child,
  });

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SheetFloating>()?.floating ??
      false;

  /// Whether the sheet around [context] stands on its own ([showSheet]).
  static bool standaloneOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_SheetFloating>()
          ?.standalone ??
      false;

  @override
  bool updateShouldNotify(_SheetFloating old) =>
      old.floating != floating || old.standalone != standalone;
}

/// Whether a sheet page shows its way on ([SheetAction]) in its bar: in a
/// wide sheet (a phone held sideways), where there is no room for a button
/// at the bottom, and on a tablet's sheet on a page where you type
/// ([SheetPage.typing]), where the keyboard would cover it. A phone held
/// upright, and a tablet's sheet on every other page, has it at the bottom,
/// full width. [typing] stands in for the page around [context].
bool _actionInBar(BuildContext context, {bool? typing}) =>
    _SheetFloating.of(context)
    ? typing ?? _SheetTyping.of(context)
    : useSheetColumns(context);

/// Whether the sheet page around [context] is one where you type (a search,
/// an address, a code): see [SheetPage.typing].
class _SheetTyping extends InheritedWidget {
  final bool typing;

  const _SheetTyping({required this.typing, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SheetTyping>()?.typing ??
      false;

  @override
  bool updateShouldNotify(_SheetTyping old) => old.typing != typing;
}

/// What a sideways [SheetPage] puts at the bottom of its
/// [SheetSplit]'s left column: its [SheetPage.bottom], when it is not
/// in the bar.
class SheetSplitBottom extends InheritedWidget {
  final Widget bottom;

  const SheetSplitBottom({
    super.key,
    required this.bottom,
    required super.child,
  });

  static Widget? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SheetSplitBottom>()?.bottom;

  @override
  bool updateShouldNotify(SheetSplitBottom old) => old.bottom != bottom;
}

/// Every page under it has the close button at the right of the bar where
/// the way on is at the bottom (a phone held upright, a tablet's sheet), also
/// the pages that are otherwise left by back or a drag down (adding a card:
/// the right of the bar is free there). Where the way on is in the bar the
/// pages keep their own buttons.
class SheetKeepsClose extends InheritedWidget {
  const SheetKeepsClose({super.key, required super.child});

  /// Whether [context] is in the pages of adding a card (sideways their way
  /// on takes the close button's place).
  static bool inScope(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SheetKeepsClose>() != null;

  /// Whether the pages at [context] show the close button at the right.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SheetKeepsClose>() != null &&
      !_actionInBar(context);

  @override
  bool updateShouldNotify(SheetKeepsClose oldWidget) => false;
}

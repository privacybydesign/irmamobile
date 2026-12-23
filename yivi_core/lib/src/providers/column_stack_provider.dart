import "package:flutter/widgets.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

/// A page of a home tab's column stack (`ColumnStack`): a further page
/// opened from a column beside the rail (the issuer of a card, its
/// technical details, Taal under Instellingen).
class StackPage {
  /// What opened it: the row that stays tinted while it is open, and that
  /// closes it again when tapped once more.
  final Object source;

  /// The page as a column: a `ColumnPage`.
  final WidgetBuilder builder;

  StackPage({required this.source, required this.builder});
}

/// The pages open in one tab's column stack, over its detail [owner] (the
/// key of the detail pane they were opened from).
@immutable
class ColumnStackState {
  final Object? owner;
  final List<StackPage> pages;

  const ColumnStackState({this.owner, this.pages = const []});

  static const empty = ColumnStackState();
}

/// The column stacks of the home tabs, by tab: kept here so that going to
/// another tab and back finds the pages as they were.
class ColumnStacks extends Notifier<Map<Object, ColumnStackState>> {
  @override
  Map<Object, ColumnStackState> build() => const {};

  ColumnStackState of(Object stack) => state[stack] ?? ColumnStackState.empty;

  void _set(Object stack, ColumnStackState value) =>
      state = {...state, stack: value};

  /// [page], opened from the column at [level] (0 the detail pane, 1 the
  /// first page, …): it replaces what was open to that column's right. The
  /// same page once more (a second tap on its row) closes it instead.
  void open(
    Object stack, {
    required int level,
    required StackPage page,
    Object? owner,
  }) {
    final current = of(stack);
    final pages = current.pages;
    if (pages.length > level && pages[level].source == page.source) {
      popTo(stack, level);
      return;
    }
    _set(
      stack,
      ColumnStackState(
        owner: level == 0 ? owner : current.owner,
        pages: [...pages.take(level), page],
      ),
    );
  }

  /// [page] under the pages open over [owner]: a page that was open on its
  /// own screen when the phone turned sideways. The pages hand over from
  /// the top one down, so each next one goes under the ones before.
  void handOver(Object stack, StackPage page, {required Object owner}) {
    final current = of(stack);
    _set(
      stack,
      ColumnStackState(
        owner: owner,
        pages: [page, if (current.owner == owner) ...current.pages],
      ),
    );
  }

  /// The top page closed; false when there was none.
  bool pop(Object stack) {
    final pages = of(stack).pages;
    if (pages.isEmpty) return false;
    popTo(stack, pages.length - 1);
    return true;
  }

  /// Only the first [depth] pages left open.
  void popTo(Object stack, int depth) {
    final current = of(stack);
    if (current.pages.length <= depth) return;
    _set(
      stack,
      ColumnStackState(
        owner: depth == 0 ? null : current.owner,
        pages: current.pages.take(depth).toList(),
      ),
    );
  }

  /// Back to the tab's own two columns.
  void clear(Object stack) => popTo(stack, 0);

  /// Every tab back to its own two columns (the phone turned upright).
  void clearAll() {
    if (state.values.every((s) => s.pages.isEmpty)) return;
    state = const {};
  }
}

final columnStacksProvider =
    NotifierProvider<ColumnStacks, Map<Object, ColumnStackState>>(
      ColumnStacks.new,
    );

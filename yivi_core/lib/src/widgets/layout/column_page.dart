import "package:material_ui/material_ui.dart";

import "../../theme/yivi_motion.dart";
import "../../theme/yivi_palette.dart";
import "../../util/after_frame.dart";
import "../../util/laid_out_box.dart";
import "../bars/compact_bar.dart";
import "../bars/scroll_edge.dart";
import "../bars/title_scroll_edge.dart";
import "column_stack.dart";
import "two_pane.dart";

/// A page in a column beside the rail (a detail pane): its scroll view
/// ([builder]) under a bar pinned at the column's top, as the upright
/// pages have one. Content scrolls on under the bar; once it does, the bar
/// gets the hard scroll edge ([ScrollEdgeBand]), and once the page's
/// header ([headerKey]) has gone under it, the compact title
/// ([compactTitle]) drops in, in the middle. [builder] puts the header key
/// it is given on that header. The bar's left slot holds
/// [leading] (a back arrow; by default that of a column stack, while a page
/// is open beside this one), its right [actions]; with either the content
/// starts under the bar, without it starts at the column's top and the bar
/// is empty until something scrolls under it.
class ColumnPage extends StatefulWidget {
  /// The scroll view, with the padding its content keeps: clear of the bar
  /// and the system's insets, at most [columnContentMaxWidth] wide in the
  /// middle on a tablet ([paneContentPadding]); [headerKey] goes on the
  /// page's own title or picture.
  final Widget Function(
    BuildContext context,
    EdgeInsets padding,
    GlobalKey headerKey,
  )
  builder;

  /// The bar's title once the page's header is under it: a small card and
  /// its name, a party, the page's title ([ColumnPage.title]).
  final Widget? compactTitle;

  /// With less than 1, that part of the header under the bar is enough (a
  /// big card).
  final double headerPart;

  final Widget? leading;
  final List<Widget> actions;

  const ColumnPage({
    super.key,
    required this.builder,
    this.compactTitle,
    this.headerPart = 1,
    this.leading,
    this.actions = const [],
  });

  /// [text] as a bar's title, as the upright pages' bars have it.
  static Widget title(BuildContext context, String text) {
    final palette = YiviPalette.of(context);
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: palette.barTitle.copyWith(color: palette.text),
    );
  }

  @override
  State<ColumnPage> createState() => _ColumnPageState();
}

class _ColumnPageState extends State<ColumnPage> {
  final _column = GlobalKey();
  final _header = GlobalKey();

  /// Whether the header has gone under the bar: the compact title shows.
  final _headerUnder = ValueNotifier(false);

  @override
  void dispose() {
    _headerUnder.dispose();
    super.dispose();
  }

  /// The bar's bottom, from the column's top: the status bar over the pane,
  /// and the narrow bar under it.
  double _barBottom(BuildContext context) =>
      paneInsetsOf(context).top + ColumnTitleBar.bottom;

  /// Measured after the frame: during the scroll notification the header
  /// still has the position of the previous frame.
  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final metrics = n.metrics;
    afterFrame(() {
      if (!mounted) return;
      final column = _column.currentContext.laidOutBox;
      final header = _header.currentContext.laidOutBox;
      // Without a header (or scrolled so far that it is no longer built):
      // as soon as anything is under the bar.
      if (column == null || header == null) {
        _headerUnder.value =
            metrics.pixels - metrics.minScrollExtent > ScrollEdgeNotifier.ramp;
        return;
      }
      final bottom = header
          .localToGlobal(Offset(0, header.size.height * widget.headerPart))
          .dy;
      final barBottom =
          column.localToGlobal(Offset.zero).dy + _barBottom(context);
      _headerUnder.value = bottom < barBottom;
    });
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final insets = paneInsetsOf(context);
    final barBottom = _barBottom(context);
    // The left column of a stack with a page open beside it: back.
    final leading = widget.leading ?? columnStackBack(context);
    final withButtons = leading != null || widget.actions.isNotEmpty;
    final base = paneContentPadding(context);
    // With buttons the content starts under the bar.
    final under = barBottom - insets.top;
    final compact = widget.compactTitle;
    return NotificationListener<ScrollNotification>(
      key: _column,
      onNotification: _onScroll,
      child: ScrollEdge(
        height: barBottom,
        bar: [
          Positioned(
            key: const Key("column_page_bar"),
            left: 0,
            right: insets.right,
            top: insets.top + ColumnTitleBar.top,
            height: ColumnTitleBar.height,
            child: Stack(
              children: [
                if (compact != null)
                  Positioned.fill(
                    left: ColumnTitleBar.titleSide,
                    right: ColumnTitleBar.titleSide,
                    child: ExcludeSemantics(
                      // The page says the same under it.
                      child: CompactBarDropIn(
                        shown: _headerUnder,
                        bar: (t) => Opacity(
                          key: const Key("column_page_compact_title"),
                          opacity: t,
                          child: Center(child: compact),
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ColumnTitleBar.side,
                  ),
                  child: Row(
                    children: [?leading, const Spacer(), ...widget.actions],
                  ),
                ),
              ],
            ),
          ),
        ],
        // The content moves down under the back arrow as the columns
        // shift, and up again as they shift back.
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: withButtons ? 1 : 0),
          duration: YiviMotion.duration(context, columnStackSlide),
          curve: YiviMotion.ease,
          builder: (context, t, _) => widget.builder(
            context,
            base.copyWith(top: base.top + under * t),
            _header,
          ),
        ),
      ),
    );
  }
}

/// A page with its [title] on it, as a column of a home tab: the title
/// (once it has scrolled under the bar, in the bar) and [children] under
/// it, in a scroll view. Instellingen, Taal, the steps of Hulp nodig?, the
/// technical details of a card.
class TitledColumnPage extends StatelessWidget {
  final String title;

  /// Whether the page shows [title] above [children]; off for a page that
  /// says what it is in a title of its own among them.
  final bool showTitle;
  final ScrollController? controller;
  final ScrollPhysics? physics;
  final List<Widget> children;

  const TitledColumnPage({
    super.key,
    required this.title,
    this.showTitle = true,
    this.controller,
    this.physics,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return ColumnPage(
      compactTitle: ColumnPage.title(context, title),
      builder: (context, padding, headerKey) {
        // Lower by what the column's bar asks (a back arrow in it).
        final page = PaneTitle.pagePadding(context);
        final under = padding.top - paneContentPadding(context).top;
        return SingleChildScrollView(
          controller: controller,
          physics: physics,
          padding: page.copyWith(top: page.top + under),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showTitle) PaneTitle.text(title, key: headerKey),
              ...children,
            ],
          ),
        );
      },
    );
  }
}

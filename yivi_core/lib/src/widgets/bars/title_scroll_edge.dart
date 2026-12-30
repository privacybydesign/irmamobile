import "package:flutter/foundation.dart";
import "package:flutter/scheduler.dart";
import "package:material_ui/material_ui.dart";

import "../../theme/yivi_motion.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/adaptive_layout.dart";
import "../../util/after_frame.dart";
import "../buttons/pill_buttons.dart";
import "../layout/tab_layout.dart";
import "../text/translated_text.dart";
import "app_bar.dart";
import "bar_title.dart";
import "scroll_edge.dart";

/// The top of a tab page with a large title (More, Notifications): the hard
/// scroll edge, and once the large title has scrolled under it a small title
/// that fades in there, centred, as on iOS. On a phone held sideways there
/// is no large title: the narrow bar with the title is always there
/// ([ColumnBarEdge]).
class TitleScrollEdge extends StatefulWidget {
  /// The small title, the same as the large one.
  final String title;

  /// How far the large title's bottom is below the top of the scrolling
  /// content (under the status bar): past that, less the bar's height, it is
  /// under the bar.
  final double largeTitleBottom;
  final Widget child;

  const TitleScrollEdge({
    super.key,
    required this.title,
    required this.largeTitleBottom,
    required this.child,
  });

  /// The bar under the status bar, where the small title sits: as high as
  /// the Data tab's, whose buttons are in it.
  static const barHeight = YiviAppBar.toolbarHeight;

  @override
  State<TitleScrollEdge> createState() => _TitleScrollEdgeState();
}

class _TitleScrollEdgeState extends State<TitleScrollEdge> {
  /// The small title is shown; the band comes and goes with it.
  final _titleShown = ValueNotifier(false);

  @override
  void dispose() {
    _titleShown.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final shown =
        n.metrics.pixels - n.metrics.minScrollExtent >=
        widget.largeTitleBottom - TitleScrollEdge.barHeight;
    // A scroll can end during layout (the content changed size under it):
    // the title then changes once the frame is done, not in the middle of it.
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      afterFrame(() => _titleShown.value = shown);
    } else {
      _titleShown.value = shown;
    }
    return false;
  }

  /// How far the small title keeps from the screen's sides, for a bar's
  /// button there.
  static const double _titleSide = YiviIconButton.size + YiviSpace.x12;

  @override
  Widget build(BuildContext context) {
    // Beside the rail (held sideways, a tablet): no large title, the small
    // one stays in the list column's narrow bar.
    if (isWideWindow(context)) {
      return ColumnBarEdge(
        bar: ColumnTitleBar(title: widget.title),
        child: widget.child,
      );
    }
    final top = MediaQuery.paddingOf(context).top;
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: ScrollEdge(
        height: top + TitleScrollEdge.barHeight,
        band: (context, under) => HeaderEdgeBand(shown: _titleShown),
        bar: [
          Positioned(
            left: _titleSide,
            right: _titleSide,
            top: top,
            height: TitleScrollEdge.barHeight,
            child: IgnorePointer(
              child: ExcludeSemantics(
                // The large title says the same on the page.
                child: BarTitleFade(
                  shown: _titleShown,
                  fadeKey: const Key("title_scroll_edge_title"),
                  child: Center(child: BarTitle(widget.title)),
                ),
              ),
            ),
          ),
        ],
        child: widget.child,
      ),
    );
  }
}

/// The large title at the top of a home tab (Data, Notifications, More),
/// from the translation at [titleKey]: the same size on each, at the same
/// place ([tabTitleTop], at the content's edge), scrolling under the bar
/// where the small title takes over.
class TabLargeTitle extends StatelessWidget {
  final String titleKey;

  const TabLargeTitle(this.titleKey, {super.key});

  /// The title's row.
  static const double height = 44;

  @override
  Widget build(BuildContext context) {
    // Beside the rail the narrow bar has the title ([ColumnTitleBar]).
    if (isWideWindow(context)) return const SizedBox.shrink();
    return _title(context);
  }

  Widget _title(BuildContext context) => SizedBox(
    height: height,
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: Semantics(
        header: true,
        container: true,
        child: TranslatedText(
          titleKey,
          maxLines: 1,
          style: YiviPalette.of(context)
              .display(30, weight: FontWeight.w700)
              .copyWith(
                height: 36 / 30,
                letterSpacing: -0.3,
                color: YiviPalette.of(context).text,
              ),
        ),
      ),
    ),
  );
}

/// A bar's small title fading in and out with [shown] (as on iOS, once the
/// large title on the page has scrolled under the bar). [fadeKey] is the key
/// of its [AnimatedOpacity]. With [hiddenFromSemantics] a screen reader
/// skips it while it is hidden.
class BarTitleFade extends StatelessWidget {
  final ValueListenable<bool> shown;
  final Key? fadeKey;
  final bool hiddenFromSemantics;
  final Widget child;

  const BarTitleFade({
    super.key,
    required this.shown,
    this.fadeKey,
    this.hiddenFromSemantics = false,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: shown,
    builder: (context, visible, child) {
      final fade = AnimatedOpacity(
        key: fadeKey,
        opacity: visible ? 1 : 0,
        duration: YiviMotion.quick,
        curve: Curves.easeOut,
        child: child,
      );
      if (!hiddenFromSemantics) return fade;
      return ExcludeSemantics(excluding: !visible, child: fade);
    },
    child: child,
  );
}

/// The narrow bar at the top of a column beside the rail (a phone held
/// sideways): [title] in the middle, [leading] at its left and [actions] at
/// its right, 44 high, [top] under the status bar.
class ColumnTitleBar extends StatelessWidget {
  final String title;
  final Widget? leading;
  final List<Widget> actions;

  const ColumnTitleBar({
    super.key,
    required this.title,
    this.leading,
    this.actions = const [],
  });

  static const double height = YiviIconButton.size;

  /// Its buttons, in from the column's sides.
  static const double side = YiviSpace.x4;

  /// Its title, in from the column's sides: clear of two buttons on either
  /// side.
  static const double titleSide = side + 2 * YiviIconButton.size;

  /// Its room under the status bar.
  static const double top = 8;

  /// Where it ends, under the status bar: where the column's content
  /// starts.
  static const double bottom = top + height;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return ColumnBar(
      leading: leading,
      actions: actions,
      // Under a tablet's capsule the tab's name is in the capsule; a
      // screen reader still gets the page's heading.
      title: useHomeCapsule(context)
          ? Positioned(
              left: 0,
              top: 0,
              width: 1,
              height: 1,
              child: Semantics(header: true, container: true, label: title),
            )
          : ColumnBar.inMiddle(
              Center(
                child: Semantics(
                  header: true,
                  container: true,
                  child: Text(
                    title,
                    key: const Key("column_bar_title"),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: palette.display(16, weight: FontWeight.w600),
                  ),
                ),
              ),
            ),
    );
  }
}

/// The row of a column's narrow bar: [leading] at its left, [actions] at its
/// right and [title] under them, placed in the bar's [Stack]
/// ([ColumnBar.inMiddle]).
class ColumnBar extends StatelessWidget {
  final Widget? title;
  final Widget? leading;
  final List<Widget> actions;

  const ColumnBar({
    super.key,
    this.title,
    this.leading,
    this.actions = const [],
  });

  /// [child] in the middle of the bar, clear of its buttons.
  static Widget inMiddle(Widget child) => Positioned.fill(
    left: ColumnTitleBar.titleSide,
    right: ColumnTitleBar.titleSide,
    child: child,
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    height: ColumnTitleBar.height,
    child: Stack(
      children: [
        ?title,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ColumnTitleBar.side),
          child: Row(children: [?leading, const Spacer(), ...actions]),
        ),
      ],
    ),
  );
}

/// A column ([child]) that scrolls under its narrow [bar] ([ColumnTitleBar]
/// or what takes its place), with the hard scroll edge once content is
/// under it. [child] starts its content [ColumnTitleBar.bottom] under the
/// status bar itself, and [extra] lower when [bar] is that much higher.
class ColumnBarEdge extends StatelessWidget {
  final Widget bar;
  final double extra;
  final Widget child;

  const ColumnBarEdge({
    super.key,
    required this.bar,
    this.extra = 0,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return ScrollEdge(
      height: top + ColumnTitleBar.bottom + extra,
      bar: [
        Positioned(
          left: 0,
          right: 0,
          top: top + ColumnTitleBar.top,
          child: bar,
        ),
      ],
      child: child,
    );
  }
}

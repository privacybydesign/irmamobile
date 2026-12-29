import "package:flutter/cupertino.dart" show CupertinoIcons;
import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/i18n.dart";
import "../buttons/close_button.dart";
import "../buttons/pill_buttons.dart";
import "../layout/column_stack.dart";
import "../text/translated_text.dart";
import "route_fixed_bar.dart";
import "scroll_edge.dart";
import "title_scroll_edge.dart";

class QrCodeBarButton extends StatelessWidget {
  const QrCodeBarButton({super.key, this.onTap});

  final Function()? onTap;

  @override
  Widget build(BuildContext context) {
    // The bar puts it 16 from the edges, like the other buttons. Black in
    // light mode, as the bar's other buttons.
    final palette = YiviPalette.of(context);
    return YiviIconButton(
      icon: Icons.qr_code_scanner_rounded,
      iconSize: 28,
      iconColor: palette.isDark ? null : palette.text,
      label: context.tr("home.nav_bar.scan_qr"),
      onTap: onTap ?? () {},
    );
  }
}

/// What a bar's button is, to tell whether two pages have the same button
/// at a spot ([RouteFixedBar]): back, close and the QR button by kind, a
/// round button by its icon (and count), anything else by its type and key,
/// or never the same without a key.
Object barButtonLook(BuildContext context, Widget button) => switch (button) {
  YiviBackButton() => #back,
  YiviCloseButton() => #close,
  BarButtonWithLook() => button.barLook(context),
  QrCodeBarButton() => #qr,
  YiviIconButton(:final icon, :final count, :final look) => (icon, count, look),
  Widget(:final key?) => (button.runtimeType, key),
  _ => Object(),
};

/// The round back button ([YiviIconButton]) at the start of an app bar.
class YiviBackButton extends StatelessWidget {
  final VoidCallback? onTap;

  const YiviBackButton({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    return YiviIconButton(
      key: const Key("irma_app_bar_leading"),
      label: context.tr("ui.go_back"),
      icon: CupertinoIcons.arrow_left,
      onTap: onTap ?? () => Navigator.of(context).pop(),
      look: IconButtonLook.bar,
    );
  }
}

/// The bar at the top of a screen: no bar of its own, but the title and
/// round buttons ([YiviIconButton]) over the page, 16 from the edges, with
/// a hard scroll edge behind them once content scrolls underneath (see
/// [BarInsetsBuilder] and `extendBodyBehindAppBar`).
///
/// Unlike Material's AppBar it does not clip what reaches past it.
class YiviAppBar extends StatelessWidget implements PreferredSizeWidget {
  /// Every page's bar, the home tabs' too: its 44 pt buttons [buttonTop]
  /// under the status bar and 4 above its bottom, where the band (once
  /// content scrolls under it) ends. One place for them on every page, so a
  /// button can stay where it is while the page under it changes.
  static const double toolbarHeight = 52;

  /// How far in from each side of the safe area a bar's buttons and title
  /// sit.
  static const double sideInset = 16;

  /// Where a bar's buttons start, under the status bar.
  static const double buttonTop = 4;

  /// Where a detail page's content starts, under the status bar: under the
  /// bar, with 12 to spare.
  static const double contentTop = toolbarHeight + 12;

  /// How far a close button in a free corner ([edgeActions]) is from the top
  /// and the side of the screen: clear of an iPhone's rounded corner.
  static const double cornerInset = 24;

  /// The room around the buttons in the toolbar: [sideInset] in from the
  /// safe area at the sides, [buttonTop] above and 4 below; with the
  /// actions in the [corner] (landscape) [cornerInset] at the top and the
  /// right, and none below.
  static EdgeInsets toolbarPadding(
    BuildContext context, {
    bool corner = false,
  }) {
    final padding = MediaQuery.paddingOf(context);
    return EdgeInsets.fromLTRB(
      sideInset + padding.left,
      corner ? cornerInset : buttonTop,
      corner ? cornerInset : sideInset + padding.right,
      corner ? 0 : 4,
    );
  }

  final String? titleTranslationKey;
  final String? titleString;
  final Widget? title;
  final Widget? leading;
  final List<Widget> actions;

  /// Shows the title only while true, fading it in and out. For screens
  /// whose content starts with a large title,
  /// as on iOS: the bar's title appears once the large one has scrolled
  /// under the bar. Null keeps the title always visible.
  final ValueListenable<bool>? titleVisibility;

  /// In place of the centred title: a bar from the leading edge up to the
  /// actions, as the compact bar on a detail page that says what it is about
  /// once its header has scrolled away. The title is then not shown.
  final Widget? startBar;

  /// In landscape the close button sits in the corner, beside the content:
  /// the bar then shows no title (the content starts at the top). On a phone
  /// held sideways the corner is 16 from the screen's edge, in the strip of
  /// the Dynamic Island, which sits halfway down and leaves the corners free
  /// (see [_cornerIsFree]). Where the inset is a panel down the whole side (an
  /// unfolded phone), the actions stay 16 inside the safe area.
  final bool edgeActions;

  /// The hard scroll edge behind the bar once content is under it. Off where
  /// nothing scrolls under the bar (landscape, with the close button in the
  /// corner beside the content).
  final bool edge;

  /// For a bar whose header only appears once you scroll (a small title,
  /// the requestor's pill): the edge comes and goes with it
  /// ([HeaderEdgeBand]) instead of with the first scroll.
  final ValueListenable<bool>? edgeShown;

  /// The colour the hard scroll edge is lighter than: the page's, or the
  /// red wash's top when nobody vouches for a requestor.
  final Color? edgeColor;

  static const Widget _back = YiviBackButton();

  YiviAppBar({
    this.titleTranslationKey,
    this.titleString,
    this.title,
    this.leading = _back,
    this.actions = const [],
    this.titleVisibility,
    this.startBar,
    this.edgeActions = false,
    this.edge = true,
    this.edgeShown,
    this.edgeColor,
  }) : assert(
         [title, titleTranslationKey, titleString].nonNulls.length == 1,
         "only one of them can be non-null",
       );

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);

    final Widget plainTitle = Semantics(
      header: true,
      container: true,
      namesRoute: true,
      child: DefaultTextStyle.merge(
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        child:
            title ??
            TranslatedText(
              titleTranslationKey ?? (titleString ?? ""),
              style: palette.barTitle.copyWith(color: palette.text),
              textAlign: TextAlign.center,
            ),
      ),
    );
    final visibility = titleVisibility;
    final titleWidget = visibility == null
        ? plainTitle
        : BarTitleFade(
            shown: visibility,
            fadeKey: const Key("irma_app_bar_title"),
            // The large title on the page says the same while this one is
            // hidden.
            hiddenFromSemantics: true,
            child: plainTitle,
          );

    // In a free corner (landscape) the close button keeps clear of the
    // screen's rounded corner: further in than the 16 elsewhere.
    final corner = edgeActions && _cornerIsFree(context);

    // While its page is pushed or covered by a push the bar's buttons stay
    // where they are: a button the other page has too stays as it is, the
    // others fade in or out where they are. The title stays in the bar and
    // hands over to the other page's, as on iOS 18; the same plain title on
    // both pages stays as it is, as a shared button does.
    // In a column beside the rail the way back is the column's: an arrow
    // only while it has one ([columnStackBack]).
    final leading =
        identical(this.leading, _back) && ColumnStack.maybeOf(context) != null
        ? columnStackBack(context)
        : this.leading;
    final trailing = actions.reversed.toList();
    final plain =
        title == null && visibility == null && startBar == null && !edgeActions;
    return RouteFixedBar(
      buttons: {
        if (leading != null) BarSpot.start: barButtonLook(context, leading),
        for (final (i, a) in trailing.indexed)
          BarSpot.end(i): barButtonLook(context, a),
      },
      title: plain ? (#barTitle, titleTranslationKey, titleString) : null,
      builder: (context, role) {
        return _bar(
          context,
          corner: corner,
          titleWidget: role.title(titleWidget),
          startBar: startBar == null ? null : role.title(startBar!),
          leading: leading == null ? null : role.button(BarSpot.start, leading),
          actions: [
            for (final (i, a) in actions.indexed)
              role.button(BarSpot.end(actions.length - 1 - i), a),
          ],
        );
      },
    );
  }

  Widget _bar(
    BuildContext context, {
    required bool corner,
    required Widget titleWidget,
    required Widget? startBar,
    required Widget? leading,
    required List<Widget> actions,
  }) {
    final padding = MediaQuery.paddingOf(context);
    final toolbar = SizedBox(
      height: toolbarHeight,
      child: Padding(
        padding: toolbarPadding(context, corner: corner),
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // With the actions in the corner (landscape) the content starts
            // at the top beside them: no title in the bar.
            if (edgeActions && startBar == null)
              const SizedBox.shrink()
            else if (startBar case final bar?)
              // From the start up to the actions, with the same gap.
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: leading != null ? 52 : 0,
                  end: actions.isNotEmpty ? 52 : 0,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: bar,
                ),
              )
            else
              // The title keeps clear of a 44 pt button on either side.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 52),
                child: Center(child: titleWidget),
              ),
            if (leading != null)
              Align(alignment: Alignment.centerLeft, child: leading),
            if (actions.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: YiviSpace.x8,
                  children: actions,
                ),
              ),
          ],
        ),
      ),
    );

    final content = Padding(
      padding: EdgeInsets.only(top: padding.top),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [toolbar],
      ),
    );

    // Behind the status bar and the buttons: the hard scroll edge once the
    // page's content is under the bar (see [ScrollEdgeBand]).
    return Stack(
      key: const Key("irma_app_bar"),
      children: [
        if (edge)
          Positioned.fill(
            child: edgeShown == null
                ? _AppBarEdge(color: edgeColor)
                : HeaderEdgeBand(shown: edgeShown!),
          ),
        content,
      ],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(toolbarHeight);
}

/// What a screen under a floating [YiviAppBar] and bottom bar needs: with
/// `extendBodyBehindAppBar` and `extendBody` the scaffold reports both bars
/// in the body's media padding, and the scrolling content adds them to its
/// own padding, so it starts below the bars but scrolls underneath them.
/// Builds [builder] with the room the bars (and the safe areas) take above
/// and below the content, from its own context's padding: use it directly
/// in a scaffold's body, where the screen's own context does not see the
/// bars yet.
class BarInsetsBuilder extends StatelessWidget {
  final Widget Function(BuildContext context, EdgeInsets insets) builder;

  const BarInsetsBuilder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) =>
      builder(context, MediaQuery.paddingOf(context));
}

/// The scroll edge of an [YiviAppBar]: it follows the page's scroll view
/// through the [Scaffold]'s [ScrollNotificationObserver], as a Material app
/// bar knows it is scrolled under. Outside a scaffold it never shows.
class _AppBarEdge extends StatefulWidget {
  final Color? color;

  const _AppBarEdge({this.color});

  @override
  State<_AppBarEdge> createState() => _AppBarEdgeState();
}

class _AppBarEdgeState extends State<_AppBarEdge> {
  final _under = ScrollEdgeNotifier();
  ScrollNotificationObserverState? _observer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final observer = ScrollNotificationObserver.maybeOf(context);
    if (observer == _observer) return;
    _observer?.removeListener(_onScroll);
    _observer = observer?..addListener(_onScroll);
  }

  void _onScroll(ScrollNotification notification) =>
      _under.handle(notification);

  @override
  void dispose() {
    _observer?.removeListener(_onScroll);
    _under.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScrollEdgeBand(under: _under, color: widget.color);
}

/// Whether the top corners beside the safe area are free to use: on a phone
/// held sideways the safe area is the same on both sides (the Dynamic Island
/// is only halfway down one of them). An inset on one side only is a panel
/// down the whole side, as on an unfolded phone, and covers the corner too.
bool _cornerIsFree(BuildContext context) {
  final padding = MediaQuery.paddingOf(context);
  return padding.left == padding.right;
}

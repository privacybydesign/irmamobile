part of "sheet.dart";

/// What the bar of a sheet page shows in its middle.
@immutable
class SheetTitle {
  const SheetTitle(
    this.text, {
    this.widget,
    this.centred = false,
    this.reveal = const SheetTitleReveal.always(),
  });

  /// Names the page, also for screen readers.
  final String text;

  /// In the title's place: a tag, a search field (see
  /// [SheetHeader.titleWidget]).
  final Widget? widget;

  /// [widget] stays in the middle of the bar on a phone held sideways too
  /// (a tag), instead of standing next to the title at the start.
  final bool centred;
  final SheetTitleReveal reveal;
}

/// When the bar's title shows.
sealed class SheetTitleReveal {
  const SheetTitleReveal();

  const factory SheetTitleReveal.always() = _Always;

  /// Once the page has scrolled [offset] far: its heading is in the page,
  /// and the bar names the page once that is under it.
  const factory SheetTitleReveal.afterScroll(double offset) = _AfterScroll;

  /// Once all of the page's own big [heading] has scrolled up under the bar
  /// (measured, so a heading that wraps is waited for).
  const factory SheetTitleReveal.under(GlobalKey heading) = _Under;

  /// Never: the bar shows no title (the title still names the page for
  /// screen readers), as on the PIN in a sheet, which says itself what it
  /// is for.
  const factory SheetTitleReveal.never() = _Never;
}

final class _Always extends SheetTitleReveal {
  const _Always();
}

final class _AfterScroll extends SheetTitleReveal {
  const _AfterScroll(this.offset);
  final double offset;
}

final class _Never extends SheetTitleReveal {
  const _Never();
}

final class _Under extends SheetTitleReveal {
  const _Under(this.heading);
  final GlobalKey heading;
}

/// Where a sheet page's close button is: at the end of the bar, at its
/// start (see [SheetHeader.closeAtStart]), or none (a page left by
/// dragging its header down, or by its way on).
enum SheetClose { end, start, none }

/// The ways out of a sheet page.
@immutable
class SheetExits {
  const SheetExits({this.onBack, this.close = SheetClose.end});
  final VoidCallback? onBack;
  final SheetClose close;
}

/// A row that sticks under the bar, over the content, on the bar's band,
/// once the top of [after] has scrolled under the bar (who gives the card,
/// once their card has gone up). It drops in without moving the content.
typedef SheetUnderBar = ({Widget row, GlobalKey after});

/// How a page lays out its content.
enum _PageBody {
  /// Scrolls under the bar.
  scroll,

  /// Fills the page and keeps clear of the home indicator itself.
  fill,

  /// Lays itself out in the sheet's two columns ([SheetSplit]).
  split,
}

/// One page of a sheet: its [SheetHeader], its content, and [bottom]
/// (a button) pinned to the bottom of the sheet, as on a full screen.
///
/// The content scrolls on under the header; once it is under it, the header
/// gets the hard scroll edge of iOS ([ScrollEdgeBand]).
class SheetPage extends StatefulWidget {
  final SheetTitle title;
  final SheetExits exits;
  final _PageBody _body;
  final Widget? child;

  /// Instead of [child]: slivers, built as they scroll into view, for a long
  /// list.
  final List<Widget>? slivers;
  final Widget? bottom;

  /// The way on: at the bottom on a phone held upright (under [bottom]), in
  /// the bar at the top right elsewhere ([_actionInBar]). Screens inside
  /// the page can put theirs in its [SheetActionSlot] instead.
  final SheetAction? action;

  /// Around [child] in the scroll view; zero when [child] pads itself.
  final EdgeInsets padding;

  /// On a phone held upright: the bottom bar shows the buttons the screens
  /// inside put in the page's [SheetActionSlot] (the document steps), and
  /// stays put while they change; it keeps its room while a screen has none.
  final bool slotBottom;

  /// The sheet is as high as this page's content, while it is the page on
  /// top: a short choice is a low sheet. It grows into the full sheet as a
  /// page without [fit] comes in over it, and goes back as that page goes.
  /// On a tablet a standalone sheet's pages fit by default ([showSheet]); a
  /// flow's sheet only grows ([_SheetSurfaceState._report]).
  final bool fit;

  /// On a phone held sideways, [bottom] (the progress) goes into the bar,
  /// right after the title's widget, instead of under the content.
  final bool bottomInBar;
  final SheetUnderBar? underBar;

  /// Around what scrolls, above the bottom's band, with the controller of
  /// its scroll view: something that floats over the content there (that
  /// more is below). Only with a bottom under the content.
  final Widget Function(ScrollController controller, Widget child)? overScroll;

  /// A page where you type (a search, an e-mail address, a phone number, a
  /// code, a document's data): on a tablet its way on stays in the bar, where
  /// the keyboard does not cover it, instead of at the bottom.
  final bool typing;

  /// Content that scrolls under the bar: a [child] or [slivers].
  const SheetPage.scroll({
    super.key,
    required this.title,
    this.exits = const SheetExits(),
    this.child,
    this.slivers,
    this.padding = EdgeInsets.zero,
    this.bottom,
    this.action,
    this.fit = false,
    this.underBar,
    this.overScroll,
    this.typing = false,
  }) : _body = _PageBody.scroll,
       slotBottom = false,
       bottomInBar = false,
       assert((child == null) != (slivers == null), "child or slivers"),
       assert(!fit || child != null, "a page that fits has a child");

  /// A [child] that fills the page and keeps clear of the home indicator
  /// itself (a PIN pad, a camera, screens with their own buttons).
  const SheetPage.fill({
    super.key,
    required this.title,
    this.exits = const SheetExits(),
    required Widget this.child,
    this.padding = EdgeInsets.zero,
    this.bottom,
    this.action,
    this.slotBottom = false,
    this.bottomInBar = false,
    this.typing = false,
  }) : _body = _PageBody.fill,
       slivers = null,
       fit = false,
       underBar = null,
       overScroll = null;

  /// A [child] that lays itself out in a [SheetSplit]: only where the sheet
  /// has columns ([useSheetColumns]). No padding, no scroll of its own.
  const SheetPage.split({
    super.key,
    required this.title,
    this.exits = const SheetExits(),
    required Widget this.child,
    this.bottom,
    this.action,
    this.bottomInBar = false,
    this.typing = false,
  }) : _body = _PageBody.split,
       slivers = null,
       padding = EdgeInsets.zero,
       slotBottom = false,
       fit = false,
       underBar = null,
       overScroll = null;

  bool get _scrolls => _body == _PageBody.scroll;
  bool get _split => _body == _PageBody.split;

  @override
  State<SheetPage> createState() => _SheetPageState();
}

class _SheetPageState extends State<SheetPage> {
  final _under = ScrollEdgeNotifier();

  /// The scroll view's controller, for [SheetPage.overScroll].
  ScrollController? _overScroll;

  /// Where each button of the bar is drawn (see [_Chrome.sources]).
  final _sources = <BarSpot, BarButtonSource>{};
  final _slot = SheetActionSlot();

  /// Whether the page has scrolled past [SheetTitleReveal.afterScroll].
  final _past = ValueNotifier(false);

  /// Whether [SheetPage.underBar] shows.
  final _underBarShown = ValueNotifier(false);

  @override
  void dispose() {
    _overScroll?.dispose();
    _under.dispose();
    _slot.dispose();
    _past.dispose();
    _underBarShown.dispose();
    super.dispose();
  }

  /// The bar, to measure the page's heading against.
  final _barKey = GlobalKey();

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final heading = switch (widget.title.reveal) {
      _Under(:final heading) => heading.currentContext.laidOutBox,
      _ => null,
    };
    final bar = _barKey.currentContext.laidOutBox;
    final after = widget.underBar?.after.currentContext.laidOutBox;
    if (after != null && bar != null) {
      // The top of the name, 12 into the card, as the share screen's bar.
      _underBarShown.value =
          after.localToGlobal(const Offset(0, 12)).dy <
          bar.localToGlobal(Offset(0, bar.size.height)).dy;
    }
    if (heading != null && bar != null) {
      // As a page's bar ([headerUnderBar]): the title comes as the last of
      // the heading goes under the bar, not once it has been gone a while.
      final bottom = heading.localToGlobal(Offset(0, heading.size.height)).dy;
      _past.value =
          bottom <
          bar.localToGlobal(Offset(0, bar.size.height)).dy +
              headerUnderBarBelowBand;
      return false;
    }
    final afterScroll = switch (widget.title.reveal) {
      _AfterScroll(:final offset) => offset,
      _ => null,
    };
    if (afterScroll != null) _past.value = n.metrics.pixels > afterScroll;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final role = _SheetPageRole.maybeOf(context);
    final title = widget.title.text;
    final onBack = widget.exits.onBack;
    final action = widget.action;
    // As [Sheet.actionInBar] says for what is in the page (see _SheetTyping
    // around it).
    final inBar = Sheet.of(context).floating
        ? widget.typing
        : useSheetColumns(context);
    final bottomUp =
        widget.bottomInBar &&
        useSheetColumns(context) &&
        !Sheet.of(context).floating;
    _slot.takesBottom =
        widget.slotBottom &&
        !widget._scrolls &&
        !inBar &&
        !useSheetColumns(context);
    // What the bar has, by spot: filled as the header builds its buttons.
    final chrome = _Chrome(widget.title.widget?.key, _sources);
    final buttons = chrome.buttons;
    role?.chrome[role.pageKey] = chrome;
    // While pages change, what only one of the two pages has fades; what
    // both have stays put (the top page's stands in for the other's).
    final moving = role != null && role.otherKey != null;
    final other = role?.other;
    if (moving && other == null) {
      // The other page builds after this one, the first time: look again
      // once it has noted its bar. Until then, nothing fades.
      afterFrame(() {
        if (role.other != null) setState(() {});
      });
    }
    final top = role?.top ?? true;
    // A page with its content as a child fits it on a tablet's standalone
    // sheet.
    final fit =
        widget.fit ||
        (widget._scrolls &&
            widget.child != null &&
            Sheet.of(context).floating &&
            _SheetFloating.standaloneOf(context));
    // The page on top says how high the sheet should be: as its content, or
    // full.
    final report = top ? _SheetFit.of(context) : null;
    if (report != null && !fit) {
      afterFrame(() => report(null));
    }
    // A title widget both pages have (same key) does not hand over: the
    // top page's stays, the one underneath is hidden under it.
    final titleKey = widget.title.widget?.key;
    final sharedTitle =
        moving && other != null && titleKey != null && other.title == titleKey;
    // On top while pages change, this page draws the other's buttons.
    final ghostsOf = moving && top ? other : null;
    if (ghostsOf != null) chrome.drawsFor = role!.otherKey;
    // Each button of the bar: noted, and while pages change shown as
    // [BarButtonMotion] says. Under the top page, and at rest, a page's
    // buttons are hidden (the page is offstage at rest).
    Widget hold(BarSpot spot, Object look, Widget child) {
      buttons[spot] = look;
      if (role == null) return child;
      final source = chrome.sources[spot] ??= BarButtonSource();
      if (!moving) {
        return _kept(
          top,
          BarButtonPaint(
            motion: () => BarButtonMotion.still,
            source: source,
            child: child,
          ),
        );
      }
      return _HeldButton(
        role: role,
        shared: () => role.other?.buttons[spot] == look,
        source: source,
        child: child,
      );
    }

    final head = <Widget>[
      // In pages the bar's buttons stay put while pages change; the title
      // hands over to the other page's in the bar. The way on in the bar
      // comes from the page, or from a screen inside it (the slot).
      ListenableBuilder(
        listenable: Listenable.merge([_slot, _past]),
        builder: (context, _) {
          final slotted = action == null ? _slot.action : null;
          // Until the page has scrolled its heading away, nothing in the
          // title's place (the title still names the page).
          final hideTitle = widget.title.reveal is! _Always && !_past.value;
          final titleWidget = widget.title.widget;
          return SheetHeader(
            title: title,
            // A widget in the title's place shows when the title would: it
            // fades in once the heading has scrolled away.
            titleWidget: titleWidget == null
                ? (hideTitle ? const SizedBox.shrink() : null)
                : AnimatedOpacity(
                    opacity: hideTitle ? 0 : 1,
                    duration: YiviMotion.quick,
                    child: titleWidget,
                  ),
            titleWidgetCentred:
                widget.title.centred || widget.title.widget == null,
            onBack: onBack,
            action: inBar ? (action ?? slotted) : null,
            onAction: slotted == null
                ? null
                : () => _slot.action?.onTap?.call(),
            closable: widget.exits.close != SheetClose.none,
            closeAtStart: widget.exits.close == SheetClose.start,
            hold: hold,
            // The title moves with its page; with Reduce motion the two
            // fade into each other (one both pages have stays put).
            titleOpacity: role == null
                ? null
                : sharedTitle
                ? (top ? null : kAlwaysDismissedAnimation)
                : role.reduce
                ? role.titleOpacity
                : null,
            titleMotion: role == null || role.reduce || sharedTitle
                ? null
                : (child) => _BarTitleMotion(role: role, child: child),
            extra: bottomUp ? widget.bottom : null,
          );
        },
      ),
    ];
    final body = NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: ScrollEdgeListener(
        notifier: _under,
        child: Column(
          mainAxisSize: role == null ? MainAxisSize.min : MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _body(context, inBar ? null : action, bottomUp: bottomUp),
        ),
      ),
    );
    // Taps on the bar stay on the bar, also where content is under it.
    final underBar = widget.underBar?.row;
    final bar = Listener(
      behavior: HitTestBehavior.opaque,
      child: Stack(
        // The row under the bar hangs out of it.
        clipBehavior: Clip.none,
        children: [
          // Clipped to the sheet's top corners itself: it is drawn outside
          // the sheet's rounded clip, and filled the corners square.
          Positioned.fill(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: _SheetSurface._radius,
              ),
              // The band is the edge of this page's content: it goes
              // with it as pages change, so it never switches at the end,
              // and the content under it never shows through the bar.
              child: role == null
                  ? ScrollEdgeBand(under: _under, color: palette.sheet)
                  : role.slide(
                      ScrollEdgeBand(under: _under, color: palette.sheet),
                    ),
            ),
          ),
          Column(
            key: _barKey,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...head,
              if (underBar != null)
                SizedBox(
                  height: 0,
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    maxHeight: double.infinity,
                    child: role == null
                        ? _underBar(underBar)
                        : role.slide(_underBar(underBar)),
                  ),
                ),
            ],
          ),
          // On top while pages change: the other page's buttons, over both
          // pages, where they are.
          if (ghostsOf != null)
            Positioned(
              left: 0,
              top: 0,
              width: 0,
              height: 0,
              child: _Ghosts(role: role!, other: ghostsOf, mine: buttons),
            ),
        ],
      ),
    );
    final page = SheetActionSlotScope(
      slot: _slot,
      child: BarOverBody(
        expand: role != null,
        bar: bar,
        body: role == null ? body : role.slide(body),
      ),
    );
    final typed = _SheetTyping(typing: widget.typing, child: page);
    return report != null && fit
        ? _FitPage(report: report, child: typed)
        : typed;
  }

  /// [SheetPage.underBar] on the bar's band (the band as it is with
  /// content under it).
  Widget _underBar(Widget row) {
    final palette = YiviPalette.of(context);
    return CompactBarDropIn(
      shown: _underBarShown,
      // Who gives the card opens their page.
      interactive: true,
      bar: (t) => Opacity(
        opacity: t,
        child: DecoratedBox(
          key: const Key("glass_sheet_under_bar"),
          decoration: BoxDecoration(
            color: ScrollEdgeBand.fill(palette, base: palette.sheet),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              SheetMetrics.of(context).side,
              YiviSpace.x4,
              SheetMetrics.of(context).side,
              10,
            ),
            child: row,
          ),
        ),
      ),
    );
  }

  /// What scrolls, and the buttons under it: [SheetPage.bottom] and
  /// [action] (the way on, when it is not in the bar).
  List<Widget> _body(
    BuildContext context,
    SheetAction? action, {
    bool bottomUp = false,
  }) {
    final padding = widget.padding;
    final child = widget.child;
    final slivers = widget.slivers;
    final button = action == null
        ? null
        : SheetActionRow(
            primaryKey: action.key,
            primaryLabel: action.label,
            primaryShortLabel: action.shortLabel,
            onPrimary: action.enabled ? action.onTap : null,
            primaryLeading: action.busy ? const Spinner.onButton() : null,
            primaryNeutral: action.neutral,
          );
    final given = bottomUp ? null : widget.bottom;
    final bottom = button == null
        ? given
        : given == null
        ? button
        : sheetStack(given, button);
    if (_slot.takesBottom) return _slotBody(padding, child!);
    // Sideways with the way on out of the bar: at the bottom of the split's
    // left column, not in a bar across the sheet.
    // The document steps' screens lay themselves out in a split sideways
    // too ([slotBottom]).
    if ((widget._split || widget.slotBottom) &&
        bottom != null &&
        useSheetColumns(context)) {
      return [
        Expanded(
          child: Padding(
            padding: padding,
            child: SheetSplitBottom(bottom: bottom, child: child!),
          ),
        ),
      ];
    }
    return [
      if (!widget._scrolls) ...[
        Expanded(
          child: Padding(padding: padding, child: child),
        ),
        if (bottom != null) SheetBottomBar(child: bottom),
      ] else if (bottom == null)
        Flexible(
          child: SheetScrollView(
            padding: padding,
            slivers: slivers,
            child: child,
          ),
        )
      else ...[
        Expanded(child: _overBottom(padding, slivers, child)),
        SheetBottomBar(child: bottom),
      ],
    ];
  }
}

/// The body of a page whose bottom bar shows the slot's buttons
/// ([SheetPage.slotBottom]).
extension on _SheetPageState {
  /// What scrolls above the bottom's band: cut off where the bottom (a
  /// note, the buttons) starts, so the content doesn't run on under it as
  /// text over text; open at the top, where it goes on under the header.
  Widget _overBottom(EdgeInsets padding, List<Widget>? slivers, Widget? child) {
    final over = widget.overScroll;
    final controller = over == null
        ? null
        : (_overScroll ??= ScrollController());
    final scroll = OpenTop(
      child: SheetScrollView(
        controller: controller,
        padding: padding,
        clearBottom: false,
        slivers: slivers,
        child: child,
      ),
    );
    return over == null ? scroll : over(controller!, scroll);
  }

  List<Widget> _slotBody(EdgeInsets padding, Widget child) {
    SheetAction? latest(SheetAction? a, SheetAction? Function() now) =>
        a == null || !a.enabled
        ? a
        : SheetAction(
            key: a.key,
            label: a.label,
            shortLabel: a.shortLabel,
            busy: a.busy,
            // The latest callback (the slot takes a new one without a
            // rebuild).
            onTap: () => now()?.onTap?.call(),
          );
    return [
      Expanded(
        child: Padding(
          padding: padding,
          // The bar under it keeps clear of the home indicator.
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: child,
          ),
        ),
      ),
      ListenableBuilder(
        listenable: _slot,
        builder: (context, _) {
          final primary = latest(_slot.action, () => _slot.action);
          final secondary = latest(_slot.secondary, () => _slot.secondary);
          final empty = primary == null && secondary == null;
          final row = SheetActionRow(
            primaryKey: primary?.key,
            // A screen without buttons: the bar keeps its room, empty.
            primaryLabel: empty ? " " : primary?.label,
            primaryShortLabel: primary?.shortLabel,
            onPrimary: primary?.onTap,
            primaryLeading: primary?.busy ?? false
                ? const Spinner.onButton()
                : null,
            secondaryKey: secondary?.key,
            secondaryLabel: secondary?.label,
            onSecondary: secondary?.onTap,
          );
          // What the page puts above the buttons (the progress) stays,
          // also while a screen has no buttons.
          final above = widget.bottom;
          final buttons = _FadingButtons(visible: !empty, child: row);
          return SheetBottomBar(
            child: above == null ? buttons : sheetStack(above, buttons),
          );
        },
      ),
    ];
  }
}

/// The scrolling body of a sheet, under its [SheetHeader]: it pulls the
/// sheet down from its top (see [_SheetScope]), goes on under the header
/// (which clips it no more than the sheet does; see [SheetPage]), and
/// ends clear of the home indicator. [child] pads itself from the
/// sides unless [padding] does.
class SheetScrollView extends StatelessWidget {
  final Widget? child;

  /// Instead of [child]: slivers, built as they scroll into view (a long
  /// list).
  final List<Widget>? slivers;
  final EdgeInsets padding;

  /// Ends clear of the home indicator; off when a button sits under it.
  final bool clearBottom;
  final ScrollController? controller;

  const SheetScrollView({
    super.key,
    this.child,
    this.slivers,
    this.padding = EdgeInsets.zero,
    this.clearBottom = true,
    this.controller,
  }) : assert((child == null) != (slivers == null), "child or slivers");

  /// Room between the header and the content at rest.
  static const _top = 6.0;

  @override
  Widget build(BuildContext context) {
    // Not clipped at the top: the content goes on under a
    // [SheetPage]'s header (its hard scroll edge). The page clips the
    // bottom.
    final inset = _padding(context);
    final physics = _sheetScrollPhysics(context);
    final fit = slivers == null ? _FitPage.maybeOf(context) : null;
    if (fit != null) {
      return _FitMeasure(
        report: fit.report,
        padding: inset,
        child: SingleChildScrollView(
          controller: controller,
          physics: physics,
          clipBehavior: Clip.none,
          padding: inset,
          child: _SizeReport(child: child!),
        ),
      );
    }
    return switch (slivers) {
      final slivers? => CustomScrollView(
        controller: controller,
        physics: physics,
        clipBehavior: Clip.none,
        slivers: [
          SliverPadding(
            padding: inset,
            sliver: SliverMainAxisGroup(slivers: slivers),
          ),
        ],
      ),
      null => SingleChildScrollView(
        controller: controller,
        physics: physics,
        clipBehavior: Clip.none,
        padding: inset,
        child: child,
      ),
    };
  }

  EdgeInsets _padding(BuildContext context) => padding.copyWith(
    top: padding.top + _top,
    bottom:
        padding.bottom +
        (clearBottom ? MediaQuery.paddingOf(context).bottom : 16),
  );
}

/// A sheet with the title [titleKey] over [child]: a [SheetPage] in
/// [showSheet].
Future<void> showTitledSheet({
  required BuildContext context,
  required String titleKey,
  required Widget child,
}) => showSheet<void>(
  context: context,
  standalone: true,
  builder: (context) =>
      SheetPage.scroll(title: SheetTitle(context.tr(titleKey)), child: child),
);

/// How many sheets are fully open: the band behind Android's buttons then
/// takes the sheet's colour.
abstract final class SheetCover {
  static final covering = ValueNotifier<int>(0);
}

/// Measures a fitting page's content after each layout: how much room its
/// scroll view leaves ([report] gets the slack; negative when it scrolls).
class _FitMeasure extends StatefulWidget {
  final ValueChanged<double?> report;
  final EdgeInsets padding;
  final Widget child;

  const _FitMeasure({
    required this.report,
    required this.padding,
    required this.child,
  });

  @override
  State<_FitMeasure> createState() => _FitMeasureState();
}

class _FitMeasureState extends State<_FitMeasure> {
  final _content = GlobalKey(debugLabel: "sheet_fit_content");

  /// The room the scroll view has: the height the content could take.
  double? _room;

  void _measure() {
    if (!mounted) return;
    final content = _SizeReport.find(_content.currentContext);
    final room = _room;
    if (room == null || !room.isFinite || content == null || !content.hasSize) {
      return;
    }
    widget.report(room - (content.size.height + widget.padding.vertical));
  }

  @override
  Widget build(BuildContext context) {
    return _SizeChanged(
      onChanged: () => afterFrame(_measure),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxHeight != _room) {
            _room = constraints.maxHeight;
            afterFrame(_measure);
          }
          return KeyedSubtree(key: _content, child: widget.child);
        },
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // On top again (back from a page over it): say so once more.
    afterFrame(_measure);
  }

  @override
  void didUpdateWidget(_FitMeasure old) {
    super.didUpdateWidget(old);
    afterFrame(_measure);
  }
}

/// Tells [onChanged] when its subtree's [_SizeReport] changes size.
class _SizeChanged extends InheritedWidget {
  final VoidCallback onChanged;

  const _SizeChanged({required this.onChanged, required super.child});

  @override
  bool updateShouldNotify(_SizeChanged old) => false;
}

/// The content of a fitting page, whose size [_FitMeasure] reads.
class _SizeReport extends SingleChildRenderObjectWidget {
  const _SizeReport({required Widget super.child});

  /// The content's box under [context].
  static RenderBox? find(BuildContext? context) {
    RenderBox? found;
    void visit(Element e) {
      if (found != null) return;
      if (e.widget is _SizeReport) {
        found = e.renderObject as RenderBox?;
        return;
      }
      e.visitChildren(visit);
    }

    if (context is Element) context.visitChildren(visit);
    return found;
  }

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSizeReport(
    context.getInheritedWidgetOfExactType<_SizeChanged>()?.onChanged,
  );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderSizeReport render,
  ) {
    render.onChanged = context
        .getInheritedWidgetOfExactType<_SizeChanged>()
        ?.onChanged;
  }
}

class _RenderSizeReport extends RenderProxyBox {
  _RenderSizeReport(this.onChanged);

  VoidCallback? onChanged;
  Size? _last;

  @override
  void performLayout() {
    super.performLayout();
    if (size != _last) {
      _last = size;
      onChanged?.call();
    }
  }
}

/// The slot's buttons ([SheetPage.slotBottom]), keeping their room: they
/// fade in when a screen puts some there, and fade out (as they were) when
/// it takes them away.
class _FadingButtons extends StatefulWidget {
  const _FadingButtons({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  State<_FadingButtons> createState() => _FadingButtonsState();
}

class _FadingButtonsState extends State<_FadingButtons> {
  /// The last buttons shown, while they fade out.
  Widget? _leaving;

  @override
  void didUpdateWidget(_FadingButtons old) {
    super.didUpdateWidget(old);
    if (old.visible && !widget.visible) _leaving = old.child;
    if (widget.visible) _leaving = null;
  }

  @override
  Widget build(BuildContext context) {
    final shown = widget.visible ? widget.child : _leaving;
    return AnimatedOpacity(
      opacity: widget.visible ? 1 : 0,
      duration: YiviMotion.duration(context, YiviMotion.quick),
      onEnd: () {
        if (!widget.visible && _leaving != null) {
          setState(() => _leaving = null);
        }
      },
      child: IgnorePointer(
        ignoring: !widget.visible,
        child: ExcludeSemantics(
          excluding: !widget.visible,
          child:
              shown ?? Visibility.maintain(visible: false, child: widget.child),
        ),
      ),
    );
  }
}

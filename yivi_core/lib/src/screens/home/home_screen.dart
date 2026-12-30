import "dart:math" as math;

import "package:flutter/semantics.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../models/native_events.dart";
import "../../platform/camera_side.dart";
import "../../providers/column_stack_provider.dart";
import "../../providers/irma_repository_provider.dart";
import "../../providers/pane_selection_provider.dart";
import "../../theme/yivi_edges.dart";
import "../../theme/yivi_palette.dart";
import "../../util/adaptive_layout.dart";
import "../../util/after_frame.dart";
import "../../widgets/bars/floating_bar_placement.dart";
import "../../widgets/bars/scroll_to_top.dart";
import "../../widgets/layout/centred_max_width.dart";
import "../../widgets/layout/column_stack.dart";
import "../activity/activity_tab.dart";
import "../data/card_transition/card_origin.dart";
import "../data/card_transition/card_transition.dart";
import "../data/card_transition/card_transition_layer.dart";
import "../data/data_tab.dart";
import "../more/more_tab.dart";
import "../notifications/notifications_provider.dart";
import "../notifications/notifications_tab.dart";
import "widgets/home_navigation.dart";
import "widgets/home_tab.dart";
import "widgets/pending_pointer_listener.dart";

/// A phone held sideways: the rail this far from the edge without a notch,
/// and the tab beside it and Scan below it this far from the rail.
const _railEdge = 16.0;
const _railGap = 12.0;

class HomeScreen extends ConsumerStatefulWidget {
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// The tabs, kept alive across the layouts (tab bar, rail).
  final _keptTabs = GlobalKey();

  /// Each tab, to scroll its lists up when its button is tapped again.
  final _tabKeys = {for (final tab in HomeTab.values) tab: GlobalKey()};

  /// Another tab, or, on the tab already selected, its lists back to the
  /// top, as on iOS.
  void _changeTab(HomeTab tab) {
    if (tab == ref.read(homeTabProvider)) {
      // Pages open beside the list close first: back to the tab's own two
      // columns.
      final stacks = ref.read(columnStacksProvider.notifier);
      if (stacks.of(tab).pages.isNotEmpty) return stacks.clear(tab);
      final shown = _tabKeys[tab]!.currentContext;
      if (shown != null) scrollListsToTop(shown);
      return;
    }
    ref.read(homeTabProvider.notifier).select(tab);
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);

    // The tabs are kept alive, so leaving Notifications is no dispose of it:
    // what it showed counts as read once another tab is picked.
    ref.listen(homeTabProvider, (previous, next) {
      if (previous == .notifications && next != .notifications) {
        ref.read(notificationsProvider.notifier).markAllRead();
      }
      // A card open over the tab that goes ends at once: no flight back to
      // a tab that is no longer shown.
      if (previous != next) _cardTransition(context)?.dismiss();
    });
    // Turned sideways with a card open: it moves into the pane.
    if (useHomePanes(context) && _cardTransition(context) != null) {
      afterFrame(_handCardToPane);
    }
    // Turned upright with pages open beside a pane: back on the tab, no
    // page of their own.
    if (!useHomePanes(context) &&
        ref.read(columnStacksProvider).values.any((s) => s.pages.isNotEmpty)) {
      afterFrame(ref.read(columnStacksProvider.notifier).clearAll);
    }
    final tabState = ref.watch(homeTabProvider);
    // We wrap this widget in a PopScope to make sure a back press on Android returns the user to the
    // home tab first. If the home tab is already selected, then we cannot go back further. The HomeScreen is the
    // root route in the navigator. In that case, we background the app on Android.
    // On iOS, there is no back button so we don't have to handle this case.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, popResult) {
        // A card open from the stack closes first.
        if (CardTransitionScope.maybeOf(context)?.closeOpen() ?? false) {
          return;
        }
        // Then a page open beside a pane.
        if (useHomePanes(context) &&
            ref.read(columnStacksProvider.notifier).pop(tabState)) {
          return;
        }
        if (tabState == .data) {
          ref
              .read(irmaRepositoryProvider)
              .bridgedDispatch(AndroidSendToBackgroundEvent());
        } else {
          _changeTab(.data);
        }
      },
      child: PendingPointerListener(
        child: Scaffold(
          backgroundColor: palette.background,
          resizeToAvoidBottomInset: false,
          body: useHomeCapsule(context)
              ? _withCapsule(context, tabState)
              : useHomePanes(context)
              ? _withRail(context, tabState)
              : _withTabBar(context, tabState),
        ),
      ),
    );
  }

  CardTransition? _cardTransition(BuildContext context) =>
      CardTransitionScope.currentOf(context);

  /// The open card, in the pane of the tab it opened from, and its
  /// transition ended: the layout has a pane now (the phone turned).
  void _handCardToPane() {
    if (!mounted || !useHomePanes(context)) return;
    final t = _cardTransition(context);
    if (t == null) return;
    if (t.origin == CardOrigin.notification) {
      ref.read(selectedNotificationCardProvider.notifier).select(t.hash);
      ref.read(selectedNotificationProvider.notifier).select(null);
    } else {
      ref.read(homeTabProvider.notifier).select(HomeTab.data);
      ref.read(selectedCardProvider.notifier).select(t.hash);
    }
    t.dismiss();
  }

  /// A phone held upright: the tab bar at the bottom, floating over the tab
  /// on iOS (the content goes on under it), docked under it on Android,
  /// down under the system's buttons or gesture handle.
  Widget _withTabBar(BuildContext context, HomeTab tab) {
    final padding = MediaQuery.paddingOf(context);
    final docked = HomeNavigation.docked(context);
    final bar = HomeTabBar(
      selectedTab: tab,
      onChangeTab: _changeTab,
      docked: docked,
    );
    return Stack(
      children: [
        Positioned.fill(child: BehindOpenCard(child: _tab(tab))),
        // A card opened from the stack, over the tab.
        const Positioned.fill(child: OpenCardLayer()),
        // The tab bar over that: it goes down off the screen as a card
        // opens, and comes back up as the card closes over the details
        // still on their way out (under them it stayed hidden until the
        // cards below the closing one had risen past it, after the rest).
        if (docked)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: BehindOpenCard(child: CardTransitionDrop(child: bar)),
          )
        else ...[
          // Clear of a side panel (an unfolded phone); 21 from the sides, as
          // native.
          Positioned(
            left: 21 + padding.left,
            right: 21 + padding.right,
            bottom: FloatingBarPlacement.tabBarBottom(context),
            child: BehindOpenCard(
              child: CardTransitionDrop(
                child: CentredMaxWidth(
                  maxWidth: mediumContentMaxWidth,
                  child: bar,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// The selected tab, with the ones visited before kept alive out of
  /// sight, so going back to a tab finds it as it was left.
  Widget _tab(HomeTab tab) => _KeptTabs(
    key: _keptTabs,
    selected: tab,
    tabKeys: _tabKeys,
    builder: (tab) => switch (tab) {
      .notifications => NotificationsTab(),
      .data => DataTab(),
      .activity => ActivityTab(),
      .more => MoreTab(onChangeTab: _changeTab),
    },
  );

  /// A tablet, either way up, on iOS: the tabs by name in a capsule of
  /// glass at the top, in the middle, always there; under it the tab (its
  /// list held at the left, the picked item's details and the pages opened
  /// from them at the right). The Scan button loose in the bottom right
  /// corner. The tab lays itself out as if the status bar ended under the
  /// capsule, and keeps clear of the Scan button at its bottom.
  Widget _withCapsule(BuildContext context, HomeTab tab) {
    final palette = YiviPalette.of(context);
    final media = MediaQuery.of(context);
    final padding = media.padding;
    final top = padding.top + HomeCapsule.zone;
    return Stack(
      children: [
        Positioned.fill(
          child: MediaQuery(
            data: media.copyWith(
              padding: padding.copyWith(top: top),
              viewPadding: media.viewPadding.copyWith(top: top),
            ),
            // Read after the tabs, before the Scan button.
            child: Semantics(
              container: true,
              sortKey: const OrdinalSortKey(1),
              child: _tab(tab),
            ),
          ),
        ),
        Positioned(
          top: padding.top + HomeCapsule.gap,
          left: 0,
          right: 0,
          child: Center(
            child: Semantics(
              container: true,
              sortKey: const OrdinalSortKey(0),
              child: HomeCapsule(selectedTab: tab, onChangeTab: _changeTab),
            ),
          ),
        ),
        Positioned(
          right: padding.right + HomeScanButton.cornerGap,
          bottom: HomeScanButton.cornerGap,
          child: Semantics(
            container: true,
            sortKey: const OrdinalSortKey(2),
            child: HomeScanButton(
              size: HomeScanButton.cornerSize,
              pressScale: HomeScanButton.barPressScale,
              shadows: [YiviEdges.floatingShadow(palette)],
            ),
          ),
        ),
      ],
    );
  }

  /// The window size the camera's side was last asked for.
  Size? _askedFor;

  /// A phone held sideways (and a tablet on Android): a
  /// rail on the left instead of the tab bar, with the tab (a list and the
  /// picked item's details) beside it. On iOS the rail is glass, centred
  /// top to bottom, the Scan button loose in the corner below it and a line
  /// between rail and tab; on Android the rail is docked to the edge, the
  /// Scan button at its bottom.
  Widget _withRail(BuildContext context, HomeTab tab) {
    final palette = YiviPalette.of(context);
    final padding = MediaQuery.paddingOf(context);
    final size = MediaQuery.sizeOf(context);
    final docked = HomeNavigation.docked(context);
    if (docked) {
      final railWidth = padding.left + HomeRail.dockedWidth;
      return Stack(
        children: [
          Positioned.fill(
            left: railWidth,
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: true,
              child: _tab(tab),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: railWidth,
            child: HomeRail(
              selectedTab: tab,
              onChangeTab: _changeTab,
              docked: true,
            ),
          ),
        ],
      );
    }
    // In the safe area on the notch side; 16 from the edge without a notch.
    // iOS keeps the same inset on both sides, also on the side the camera
    // is not: there the rail is 16 from the edge too.
    final cameraRight =
        isIOSTheme(context) &&
        ref.watch(cameraSideProvider) == CameraSide.right;
    // Turned (the window has another size): asked again.
    if (size != _askedFor) {
      _askedFor = size;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(cameraSideProvider.notifier).ask();
      });
    }
    final railLeft = padding.left > 0 && !cameraRight
        ? padding.left
        : _railEdge;
    // The tab starts 12 to the rail's right, after the line.
    final contentLeft = railLeft + HomeRail.width + _railGap;
    // Scan in the corner, 16 from the bottom edge; the rail in the middle
    // of the height, or of the room above Scan (12 apart) when it would
    // come any nearer.
    final scanTop =
        size.height - HomeScanButton.cornerGap - HomeScanButton.railFreeSize;
    // The rail takes the height above Scan (12 apart), from as far under
    // the top edge as it is from the side.
    final railTop = math.max(padding.top, _railEdge);
    final railHeight = HomeRail.heightIn(scanTop - _railGap - railTop);
    final rail = HomeRail(
      selectedTab: tab,
      onChangeTab: _changeTab,
      docked: false,
      railHeight: railHeight,
    );
    return Stack(
      children: [
        Positioned.fill(
          left: contentLeft,
          child: MediaQuery.removePadding(
            context: context,
            removeLeft: true,
            child: _tab(tab),
          ),
        ),
        Positioned(
          key: const Key("home_rail_line"),
          left: contentLeft - 1,
          top: 0,
          bottom: 0,
          width: 1,
          child: ColoredBox(color: palette.divider),
        ),
        Positioned(left: railLeft, top: railTop, child: rail),
        Positioned(
          left: railLeft,
          top: scanTop,
          child: HomeScanButton(
            size: HomeScanButton.railFreeSize,
            pressScale: HomeScanButton.barPressScale,
            // The rail's own shadow: the two float at one height.
            shadows: [YiviEdges.floatingShadow(palette)],
          ),
        ),
      ],
    );
  }
}

/// The tabs visited so far, built once and kept; only [selected] is in
/// sight, the others take no taps, focus, tickers or hero flights.
class _KeptTabs extends StatefulWidget {
  final HomeTab selected;
  final Map<HomeTab, GlobalKey> tabKeys;
  final Widget Function(HomeTab tab) builder;

  const _KeptTabs({
    super.key,
    required this.selected,
    required this.tabKeys,
    required this.builder,
  });

  @override
  State<_KeptTabs> createState() => _KeptTabsState();
}

class _KeptTabsState extends State<_KeptTabs> {
  final _visited = <HomeTab>{};

  @override
  Widget build(BuildContext context) {
    _visited.add(widget.selected);
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final tab in HomeTab.values)
          if (_visited.contains(tab))
            KeyedSubtree(
              key: ValueKey(tab),
              // The tab's own pages beside its panes.
              child: ColumnStackTab(
                stack: tab,
                child: _kept(tab, shown: tab == widget.selected),
              ),
            ),
      ],
    );
  }

  Widget _kept(HomeTab tab, {required bool shown}) => Offstage(
    offstage: !shown,
    child: TickerMode(
      enabled: shown,
      child: HeroMode(
        enabled: shown,
        child: ExcludeFocus(
          excluding: !shown,
          child: KeyedSubtree(
            key: widget.tabKeys[tab],
            child: widget.builder(tab),
          ),
        ),
      ),
    ),
  );
}

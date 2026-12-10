import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/session_state.dart";
import "../../../models/session_user_interaction.dart";
import "../../../providers/last_shared_provider.dart";
import "../../../providers/session_state_provider.dart";
import "../../../providers/session_user_choices_provider.dart";
import "../../../providers/wallet_cards_provider.dart";
import "../../../theme/yivi_motion.dart";
import "../../../util/pushed_routes.dart";
import "../models/disclosure_plan_view.dart";
import "add_first_page.dart";
import "add_picker_page.dart";
import "card_spots.dart";
import "disclosure_change_page.dart";
import "disclosure_overview_page.dart";
import "flow_bar.dart";
import "which_card_page.dart";
import "which_combination_page.dart";

/// The disclosure (and signature) request of [session], in phases on one
/// route: first "Eerst toevoegen" when a required choice could not be
/// answered when it opened (or the request cannot be finished at all), then
/// the overview. The phases change with a shared-axis page change. "Kies
/// wat je deelt" is a page of its own over it, pushed as every page is.
class DisclosureFlow extends ConsumerStatefulWidget {
  final SessionState session;
  final VoidCallback onDismiss;

  /// Ends the session without asking.
  final VoidCallback onClose;

  /// Shares [choices]; [shared] are the cards that go, for the done screen.
  final void Function(
    List<ChoiceSelection> choices,
    List<SelectableCredentialInstance> shared,
  )
  onShare;

  /// The answer was sent already and its PIN was left with back: the
  /// overview as it was shared, with nothing to change (irmago keeps the
  /// answer it has); sharing goes to the PIN again.
  final bool sent;

  const DisclosureFlow({
    super.key,
    required this.session,
    required this.onDismiss,
    required this.onClose,
    required this.onShare,
    this.sent = false,
  });

  @override
  ConsumerState<DisclosureFlow> createState() => _DisclosureFlowState();
}

enum _Phase { add, overview }

class _DisclosureFlowState extends ConsumerState<DisclosureFlow> {
  /// "Bekijk wat je deelt" was tapped: the add step is done with.
  late bool _reviewed = widget.sent;

  /// "Kies wat je deelt", while it is open.
  Route<void>? _changeRoute;

  final _spots = CardSpots();

  /// The pages pushed over the flow and its bar (the requestor's), on the
  /// app's navigator, taken away when the request ends.
  final _routes = PushedRoutes(root: true);

  /// The flow's own navigator: the add step and the overview, "Kies wat je
  /// deelt" and the choice pages over them, all under the flow's one bar
  /// ([FlowBarHost]). It goes with the request, and its pages with it.
  final _navigator = GlobalKey<NavigatorState>(debugLabel: "disclosure_flow");

  /// Pushes [route] on the flow's own navigator.
  Future<void> _push(Route<void> route) =>
      _navigator.currentState?.push(route) ?? Future<void>.value();

  /// The card with [hash] as it is drawn in flight: as the pages draw it.
  Credential? _artOf(String hash) {
    final card = candidateOf(widget.session.disclosurePlan, hash);
    return card == null
        ? null
        : sharedCardFor(card, ref.read(walletCardsProvider));
  }

  /// Changes the page with [change], carrying the cards drawn on [from] to
  /// their places on [to] (2.8).
  void _carry(String from, String to, VoidCallback change) {
    final boxes = _spots.boxes(context, from);
    setState(change);
    _spots.carry(context, from: boxes, page: to, fromPage: from, art: _artOf);
  }

  /// Opens "Kies wat je deelt" as a page of its own, brought to [choice]
  /// when set: it slides in as every page does, the cards flying from the
  /// pile to their places on it; back takes it away again (2.8).
  void _openChange(int? choice) {
    if (_changeRoute?.isActive ?? false) return;
    final boxes = _spots.boxes(context, "overview");
    final route = MaterialPageRoute<void>(
      builder: (_) => Consumer(
        builder: (context, ref, _) => DisclosureChangePage(
          session: ref.watch(sessionStateProvider(_id)).value ?? widget.session,
          actions: _actions,
          scrollTo: choice,
          spots: _spots,
          onDone: _closeChange,
        ),
      ),
    );
    _changeRoute = route;
    _push(route).whenComplete(() {
      if (_changeRoute == route) _changeRoute = null;
    });
    _carryBetweenPages(boxes, from: "overview", to: "change");
  }

  /// "Klaar" or back on "Kies wat je deelt": the page goes and its cards
  /// fly back into the pile. A swipe takes the page away under the finger,
  /// its cards with it.
  void _closeChange() {
    final route = _changeRoute;
    if (route == null || !route.isCurrent) return;
    final boxes = _spots.boxes(context, "change");
    route.navigator?.pop();
    _carryBetweenPages(boxes, from: "change", to: "overview");
  }

  /// The cards at [boxes] on page [from] fly to their places on page [to]
  /// while the pages slide, landing where those will be once they stop.
  void _carryBetweenPages(
    Map<String, Rect> boxes, {
    required String from,
    required String to,
  }) => _spots.carry(
    context,
    from: boxes,
    page: to,
    fromPage: from,
    settled: true,
    art: _artOf,
  );

  @override
  void dispose() {
    // The request ended: the flow's own pages go with its navigator; the
    // requestor's page, on the app's navigator, is taken away.
    _routes.dispose();
    super.dispose();
  }

  /// The plan as it is now.
  DisclosurePlan? get _plan =>
      ref.read(sessionStateProvider(_id)).value?.disclosurePlan ??
      widget.session.disclosurePlan;

  /// The hashes of the cards [choice] shares now; with [slot], only that
  /// slot's.
  Set<String> _chosenOf(int choice, {DisclosureSlot? slot}) {
    final plan = _plan;
    if (plan == null) return const {};
    final chosen = resolve(
      plan,
      ref.read(disclosureSelectionProvider(_id)),
      sharesOf: ref.read(sharesOfProvider(_id)),
    );
    return {
      for (final s
          in chosen.optionOf(choice)?.slots ?? const <DisclosureSlot>[])
        if (slot == null || s.id == slot.id)
          for (final c in chosen.of(s)) c.hash,
    };
  }

  /// The boxes of the cards of [choice] (of its [slot]) on [page]: only
  /// those fly, never a card of another choice.
  Map<String, Rect> _boxesOf(int choice, String page, {DisclosureSlot? slot}) {
    final hashes = _chosenOf(choice, slot: slot);
    return {
      for (final MapEntry(:key, :value) in _spots.boxes(context, page).entries)
        if (hashes.contains(key)) key: value,
    };
  }

  /// "Welk kaartje deel je?" or "Welke combinatie deel je?", while it is
  /// open over "Kies wat je deelt".
  Route<void>? _choiceRoute;

  /// Opens the choice page [page] for [choice] over "Kies wat je deelt": it
  /// slides in as every page does, the cards of that choice flying from
  /// their places to theirs on it (2.1, 2.8).
  void _openChoice(
    int choice,
    Widget Function(VoidCallback onDone) page, {
    DisclosureSlot? slot,
  }) {
    if (_choiceRoute?.isActive ?? false) return;
    final boxes = _boxesOf(choice, "change", slot: slot);
    final route = MaterialPageRoute<void>(
      builder: (_) => page(() => _closeChoice(choice, slot: slot)),
    );
    _choiceRoute = route;
    _push(route).whenComplete(() {
      if (_choiceRoute == route) _choiceRoute = null;
    });
    _carryBetweenPages(boxes, from: "change", to: "choice");
  }

  /// The button or the back arrow of a choice page: it goes, and the cards
  /// [choice] shares now fly back to their places on "Kies wat je deelt". A
  /// swipe takes the page away under the finger, its cards with it.
  void _closeChoice(int choice, {DisclosureSlot? slot}) {
    final route = _choiceRoute;
    if (route == null || !route.isCurrent) return;
    final boxes = _boxesOf(choice, "choice", slot: slot);
    route.navigator?.pop();
    _carryBetweenPages(boxes, from: "choice", to: "change");
  }

  /// Adds one of [ways] for [choice] in a sheet over its choice page (2.2):
  /// closed without a card, the page stays as it was; once a card is
  /// added, the page goes with the sheet, and the card lands on its place
  /// on "Kies wat je deelt", where it is now the chosen one. The page goes
  /// as the card starts to fly: "Kies wat je deelt" under it is then laid
  /// out again, so the card has a place to land on.
  Future<void> _addFromChoice(int choice, List<AddWay> ways) async {
    if (ways.isEmpty) return;
    final page = _choiceRoute;
    var added = false;
    void closePage() {
      if (page == null || !page.isActive) return;
      if (page.isCurrent) {
        page.navigator?.pop();
      } else {
        page.navigator?.removeRoute(page);
      }
    }

    await showAddSheet(
      context: context,
      sessionId: _id,
      choice: choice,
      ways: ways,
      way: ways.length == 1 ? ways.single : null,
      landingOf: (card) {
        final keys = _spots.ofCard("change", card);
        return (keys: keys, to: CardSpots.settledBoxOfAny(keys));
      },
      onAdded: () => added = true,
      onLanding: closePage,
    );
    if (added) closePage();
  }

  /// The choice pages of the change page (2.1).
  late final _actions = ChangeActions(
    pickCard: (i) => _openChoice(
      i,
      (onDone) => WhichCardPage(
        key: const Key("which_card_sheet"),
        sessionId: _id,
        choice: i,
        spots: _spots,
        onDone: onDone,
        onAdd: (ways) => _addFromChoice(i, ways),
      ),
    ),
    pickSlot: (i, slot) => _openChoice(
      i,
      (onDone) => WhichCardPage(
        key: const Key("which_card_sheet"),
        sessionId: _id,
        choice: i,
        slot: slot,
        spots: _spots,
        onDone: onDone,
        onAdd: (ways) => _addFromChoice(i, ways),
      ),
      slot: slot,
    ),
    pickCombination: (i) => _openChoice(
      i,
      (onDone) => WhichCombinationPage(
        key: const Key("which_combination_sheet"),
        sessionId: _id,
        choice: i,
        spots: _spots,
        onDone: onDone,
        onAdd: (way) => _addFromChoice(i, [way]),
      ),
    ),
    add: _add,
  );

  /// The phase shown, and whether the last change went deeper (add step →
  /// overview → change page) or back.
  _Phase? _phase;
  bool _forward = true;

  final _landing = <int, GlobalKey>{};

  GlobalKey _landingKey(int choice) =>
      _landing[choice] ??= GlobalKey(debugLabel: "add_row_$choice");

  int get _id => widget.session.id;

  /// Adds for [choice]: straight on [way], else from "Kies wat je
  /// toevoegt" with the ways to complete it.
  void _add(int choice, AddWay? way) {
    final plan = widget.session.disclosurePlan;
    if (plan == null || choice >= plan.choices.length) return;
    showAddSheet(
      context: context,
      sessionId: _id,
      choice: choice,
      ways: addWays(plan.choices[choice]),
      way: way,
      landing: _landingKey(choice),
      // Onto the card itself in its row, not the row's picture: that is a
      // little bigger, and the card would shrink into place once landed.
      // Until the row draws the card, its picture.
      landingOf: (card) {
        final keys = [..._spots.ofCard("add", card), _landingKey(choice)];
        return (keys: keys, to: CardSpots.settledBoxOfAny(keys));
      },
      liftFrom: way == null ? null : _landingKey(choice),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plan =
        widget.session.disclosurePlan ?? DisclosurePlan(choices: const []);
    final fixed = ref.watch(fixedChoicesProvider(_id)) ?? const <int>[];
    final blocked = blockedChoices(plan).isNotEmpty;
    final phase = !_reviewed && (fixed.isNotEmpty || blocked)
        ? _Phase.add
        : _Phase.overview;
    if (phase != _phase) {
      _forward = phase.index > (_phase?.index ?? -1);
      _phase = phase;
    }
    final page = switch (phase) {
      _Phase.add => AddFirstPage(
        key: const ValueKey(_Phase.add),
        session: widget.session,
        fixed: fixed,
        onDismiss: widget.onDismiss,
        onClose: widget.onClose,
        onReview: () => _carry("add", "overview", () => _reviewed = true),
        onAdd: _add,
        landingKey: _landingKey,
        spots: _spots,
        routes: _routes,
      ),
      _Phase.overview => DisclosureOverviewPage(
        key: const ValueKey(_Phase.overview),
        session: widget.session,
        onDismiss: widget.onDismiss,
        onClose: widget.onClose,
        onShare: widget.onShare,
        onChange: widget.sent ? null : _openChange,
        spots: _spots,
        routes: _routes,
      ),
    };
    final phases = AnimatedSwitcher(
      duration: YiviMotion.duration(context, const Duration(milliseconds: 380)),
      transitionBuilder: (child, animation) =>
          _SharedAxis(animation: animation, forward: _forward, child: child),
      layoutBuilder: (current, previous) =>
          Stack(children: [...previous, ?current]),
      child: page,
    );
    // The phases are the first page of the flow's own navigator; the bar
    // stays over all of its pages. Back (Android's, a swipe) goes back in
    // the flow first.
    return FlowBarHost(
      builder: (context, observer) => NavigatorPopHandler(
        onPopWithResult: (_) => _navigator.currentState?.maybePop(),
        child: Navigator(
          key: _navigator,
          observers: [observer],
          pages: [
            MaterialPage<void>(key: const ValueKey("flow"), child: phases),
          ],
          onDidRemovePage: (_) {},
        ),
      ),
    );
  }
}

/// The app's shared-axis page change: the new page comes in from 30 pt to
/// the side while fading in; the old one goes the other way, fading out.
class _SharedAxis extends StatelessWidget {
  final Animation<double> animation;
  final bool forward;
  final Widget child;

  const _SharedAxis({
    required this.animation,
    required this.forward,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      final t = YiviMotion.ease.transform(animation.value);
      final status = animation.status;
      final leaving =
          status == AnimationStatus.reverse ||
          status == AnimationStatus.dismissed;
      final side = (forward ? 1 : -1) * (leaving ? -1 : 1);
      return Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(30.0 * (1 - t) * side, 0),
          child: child,
        ),
      );
    },
  );
}

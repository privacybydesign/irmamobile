import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/session_state.dart";
import "../../../models/session_user_interaction.dart";
import "../../../providers/disclosure_selection_provider.dart";
import "../../../providers/last_shared_provider.dart";
import "../../../providers/session_state_provider.dart";
import "../../../providers/wallet_cards_provider.dart";
import "../../../theme/page_transitions.dart";
import "../../../theme/yivi_motion.dart";
import "../../../util/pushed_routes.dart";
import "../models/disclosure_plan_view.dart";
import "add_first_page.dart";
import "add_sheet.dart";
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

/// A page the flow opens over another: its route, while it is open.
class _OpenPage {
  Route<void>? route;

  bool get isOpen => route?.isActive ?? false;
}

class _DisclosureFlowState extends ConsumerState<DisclosureFlow> {
  /// "Bekijk wat je deelt" was tapped: the add step is done with.
  late bool _reviewed = widget.sent;

  /// "Kies wat je deelt", while it is open.
  final _change = _OpenPage();

  final _spots = CardSpots();

  /// The pages pushed over the flow and its bar (the requestor's), on the
  /// app's navigator, taken away when the request ends. Not when the left
  /// column is held: the requestor's page is then one of the flow's own.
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
  void _carry(SpotPage from, SpotPage to, VoidCallback change) {
    final boxes = _spots.boxes(context, from);
    setState(change);
    _spots.carry(context, from: boxes, page: to, fromPage: from, art: _artOf);
  }

  /// Opens "Kies wat je deelt" as a page of its own, brought to [choice]
  /// when set: it slides in as every page does, the cards flying from the
  /// pile to their places on it; back takes it away again (2.8).
  void _openChange(int? choice) {
    if (_change.isOpen) return;
    final boxes = _spots.boxes(context, SpotPage.overview);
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
    _openOver(
      _change,
      route,
      boxes,
      from: SpotPage.overview,
      to: SpotPage.change,
    );
  }

  /// "Klaar" or back on "Kies wat je deelt": the page goes and its cards
  /// fly back into the pile. A swipe takes the page away under the finger,
  /// its cards with it.
  void _closeChange() {
    _closeOver(
      _change,
      () => _spots.boxes(context, SpotPage.change),
      from: SpotPage.change,
      to: SpotPage.overview,
    );
  }

  /// Pushes [route] as [page], the cards at [boxes] on page [from] flying to
  /// their places on page [to].
  void _openOver(
    _OpenPage page,
    Route<void> route,
    Map<String, Rect> boxes, {
    required SpotPage from,
    required SpotPage to,
  }) {
    page.route = route;
    _push(route).whenComplete(() {
      if (page.route == route) page.route = null;
    });
    _carryBetweenPages(boxes, from: from, to: to);
  }

  /// Takes [page] away when it is on top, the cards at [boxes] on page
  /// [from] flying back to their places on page [to].
  void _closeOver(
    _OpenPage page,
    Map<String, Rect> Function() boxes, {
    required SpotPage from,
    required SpotPage to,
  }) {
    final route = page.route;
    if (route == null || !route.isCurrent) return;
    final taken = boxes();
    route.navigator?.pop();
    _carryBetweenPages(taken, from: from, to: to);
  }

  /// The cards at [boxes] on page [from] fly to their places on page [to]
  /// while the pages slide ([CardSpots.carryBetweenPages]).
  void _carryBetweenPages(
    Map<String, Rect> boxes, {
    required SpotPage from,
    required SpotPage to,
  }) =>
      _spots.carryBetweenPages(context, boxes, from: from, to: to, art: _artOf);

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
  Map<String, Rect> _boxesOf(
    int choice,
    SpotPage page, {
    DisclosureSlot? slot,
  }) {
    final hashes = _chosenOf(choice, slot: slot);
    return {
      for (final MapEntry(:key, :value) in _spots.boxes(context, page).entries)
        if (hashes.contains(key)) key: value,
    };
  }

  /// "Welk kaartje deel je?" or "Welke combinatie deel je?", while it is
  /// open over "Kies wat je deelt".
  final _choice = _OpenPage();

  /// Opens the choice page [page] for [choice] over "Kies wat je deelt": it
  /// slides in as every page does, the cards of that choice flying from
  /// their places to theirs on it (2.1, 2.8).
  void _openChoice(
    int choice,
    Widget Function(VoidCallback onDone) page, {
    DisclosureSlot? slot,
  }) {
    if (_choice.isOpen) return;
    final boxes = _boxesOf(choice, SpotPage.change, slot: slot);
    final route = MaterialPageRoute<void>(
      builder: (_) => page(() => _closeChoice(choice, slot: slot)),
    );
    _openOver(
      _choice,
      route,
      boxes,
      from: SpotPage.change,
      to: SpotPage.choice,
    );
  }

  /// The button or the back arrow of a choice page: it goes, and the cards
  /// [choice] shares now fly back to their places on "Kies wat je deelt". A
  /// swipe takes the page away under the finger, its cards with it.
  void _closeChoice(int choice, {DisclosureSlot? slot}) {
    _closeOver(
      _choice,
      () => _boxesOf(choice, SpotPage.choice, slot: slot),
      from: SpotPage.choice,
      to: SpotPage.change,
    );
  }

  /// Adds one of [ways] for [choice] in a sheet over its choice page (2.2):
  /// closed without a card, the page stays as it was; once a card is
  /// added, the page goes with the sheet, and the card lands on its place
  /// on "Kies wat je deelt", where it is now the chosen one. The page goes
  /// as the card starts to fly: "Kies wat je deelt" under it is then laid
  /// out again, so the card has a place to land on.
  Future<void> _addFromChoice(int choice, List<AddWay> ways) async {
    if (ways.isEmpty) return;
    final page = _choice.route;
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
        final keys = _spots.ofCard(SpotPage.change, card);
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
        key: const Key("which_card_page"),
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
        key: const Key("which_card_page"),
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
        key: const Key("which_combination_page"),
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

  /// How long one phase takes to change into the next (the shared axis).
  static const _phaseChange = Duration(milliseconds: 380);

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
      // Onto the card itself in its row, not the row's picture: that is a
      // little bigger, and the card would shrink into place once landed.
      // Until the row draws the card, its picture.
      landingOf: (card) {
        final keys = [
          ..._spots.ofCard(SpotPage.add, card),
          _landingKey(choice),
        ];
        return (keys: keys, to: CardSpots.settledBoxOfAny(keys));
      },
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
        onReview: () =>
            _carry(SpotPage.add, SpotPage.overview, () => _reviewed = true),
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
      duration: YiviMotion.duration(context, _phaseChange),
      transitionBuilder: (child, animation) {
        final forward = _forward;
        return SharedAxisTransition(
          animation: animation,
          // Forward: the new phase in from the right, the old one out to
          // the left; back the other way.
          side: () {
            final status = animation.status;
            final leaving =
                status == AnimationStatus.reverse ||
                status == AnimationStatus.dismissed;
            return ((forward ? 1 : -1) * (leaving ? -1 : 1)).toDouble();
          },
          child: child,
        );
      },
      layoutBuilder: (current, previous) =>
          Stack(children: [...previous, ?current]),
      child: page,
    );
    // The phases are the first page of the flow's own navigator; the bar
    // stays over all of its pages. Held sideways and on a tablet the
    // navigator is the right column, beside who asks and the button, which
    // stay put ([FlowBarHost]). Back (Android's, a swipe) goes back in the
    // flow first.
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

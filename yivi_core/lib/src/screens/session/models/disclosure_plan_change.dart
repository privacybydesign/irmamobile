part of "disclosure_plan_view.dart";

// --- Kies wat je deelt (2.3, 2.4) --------------------------------------------------

/// The link under a choice, or a slot, on the change page.
enum ChangeLink {
  /// "Ander kaartje kiezen ›": a small choice with more than one kind.
  pickCard,

  /// "{Ander …} kiezen ›": one kind with more than one card, or one that can
  /// be added again.
  pickKind,

  /// "Kies welke je deelt ›": a slot that takes several cards.
  pickSeveral,

  /// "Andere combinatie kiezen ›": a big choice with more than one option,
  /// or an optional big choice.
  pickCombination,
}

/// The kinds (credential types) in play in a small [choice]: of the cards in
/// its complete options and of what can be added.
Set<String> _kindsInPlay(DisclosureChoice choice) => {
  for (final option in choice.options)
    for (final slot in option.slots)
      if (slot.candidates.any(usable) || canAddAnother(slot)) slotType(slot),
};

/// Whether [slot] has something to change: more than one usable card (as
/// rows of identical cards are one), or a card that can be added again.
bool _slotChangeable(DisclosureSlot slot) =>
    groupsOf(slot).where((g) => g.usable).length > 1 || canAddAnother(slot);

/// What the change page shows for a required choice, or a shared optional
/// one: the slots of the option in use and their cards, the link per slot
/// (big choice) and the link of the choice.
class ChangeCard {
  final int choice;
  final List<DisclosureSlot> slots;

  /// Per slot id its link inside a big choice, or for a multiple slot.
  final Map<String, ChangeLink> slotLinks;

  /// The link of the choice, if any.
  final ChangeLink? link;

  const ChangeCard(this.choice, this.slots, this.slotLinks, this.link);
}

/// The cards of the change page for the choices that are shared, required
/// ones and switched-on optional ones, in request order.
List<ChangeCard> changeCards(
  DisclosurePlan plan,
  DisclosureSelection s, {
  SharesOf sharesOf = _never,
}) {
  final chosen = resolve(plan, s, sharesOf: sharesOf);
  final out = <ChangeCard>[];
  for (final (i, choice) in plan.choices.indexed) {
    final option = chosen.optionOf(i);
    if (option == null || !chosen.shared(i)) continue;
    final slotLinks = <String, ChangeLink>{};
    ChangeLink? link;
    if (isBig(choice)) {
      for (final slot in option.slots) {
        if (slot.multiple) {
          slotLinks[slot.id] = ChangeLink.pickSeveral;
        } else if (_slotChangeable(slot)) {
          slotLinks[slot.id] = ChangeLink.pickKind;
        }
      }
      if (choice.options.length > 1 || choice.optional) {
        link = ChangeLink.pickCombination;
      }
    } else {
      final slot = option.slots.single;
      if (slot.multiple) {
        link = ChangeLink.pickSeveral;
      } else if (_kindsInPlay(choice).length > 1) {
        link = ChangeLink.pickCard;
      } else if (choice.options.any((o) => o.slots.any(_slotChangeable))) {
        link = ChangeLink.pickKind;
      }
    }
    out.add(ChangeCard(i, option.slots, slotLinks, link));
  }
  return out;
}

/// The one link under an optional choice that is not shared (2.3).
enum OptionalLink {
  /// "Combinatie kiezen ›".
  chooseCombination,

  /// "Kaartje kiezen ›".
  chooseCard,

  /// "Ook delen": one option with one distinct card, shared at once.
  alsoShare,

  /// "＋ {name} toevoegen": not in the app, one way.
  addOne,

  /// "＋ Kaartje toevoegen": not in the app, several ways.
  add,
}

/// An optional choice on the change page.
class OptionalItem {
  final int choice;

  /// Shared: its card with "Niet delen" (a [ChangeCard] shows it).
  final bool shared;

  /// Not shared: the option it shows (pictures), and the link.
  final int shownOption;
  final OptionalLink? link;

  const OptionalItem(
    this.choice, {
    required this.shared,
    this.shownOption = 0,
    this.link,
  });
}

/// The link under not-shared optional choice [i].
OptionalLink? optionalLink(
  int i,
  DisclosurePlan plan,
  DisclosureSelection s, {
  SharesOf sharesOf = _never,
}) {
  final choice = plan.choices[i];
  final o = chosenOption(i, choice, s, sharesOf: sharesOf);
  if (o < 0) {
    final ways = addWays(choice);
    if (ways.isEmpty) return null;
    return ways.length == 1 ? OptionalLink.addOne : OptionalLink.add;
  }
  final plain =
      choice.options.length == 1 && choice.options.single.slots.length == 1;
  if (plain) {
    final slot = choice.options.single.slots.single;
    if (groupsOf(slot).where((g) => g.usable).length == 1) {
      return OptionalLink.alsoShare;
    }
  }
  return isBig(choice)
      ? OptionalLink.chooseCombination
      : OptionalLink.chooseCard;
}

/// The optional choices of the change page, in request order. One that can
/// be neither shared nor added is left out (2.10).
List<OptionalItem> optionalItems(
  DisclosurePlan plan,
  DisclosureSelection s, {
  SharesOf sharesOf = _never,
}) {
  final chosen = resolve(plan, s, sharesOf: sharesOf);
  final out = <OptionalItem>[];
  for (final (i, choice) in plan.choices.indexed) {
    if (!choice.optional) continue;
    if (chosen.shared(i)) {
      out.add(OptionalItem(i, shared: true));
      continue;
    }
    final link = optionalLink(i, plan, s, sharesOf: sharesOf);
    if (link == null) continue;
    final o = chosen.option[i];
    out.add(
      OptionalItem(
        i,
        shared: false,
        shownOption: o >= 0 ? o : addWays(choice).first.option,
        link: link,
      ),
    );
  }
  return out;
}

// --- Change pages (2.5) -------------------------------------------------------------

/// One row of "Welk kaartje deel je?": a group of identical cards of a slot.
class WhichCardRow {
  final DisclosureSlot slot;
  final int option;
  final CandidateGroup group;

  /// Whether it is the chosen one (radio filled, or ticked).
  final bool selected;

  const WhichCardRow(
    this.slot,
    this.option,
    this.group, {
    required this.selected,
  });

  /// Why it cannot be picked; listed last, without a radio (2.10).
  CardProblem? get problem => problemOf(group.first);
}

/// The content of "Welk kaartje deel je?".
class WhichCardRows {
  /// The rows: usable groups first, unusable last.
  final List<WhichCardRow> rows;

  /// One kind in the list: its head once, rows with values only.
  final bool oneKind;

  /// The first row is "Niet delen" (optional choice), and it is selected.
  final bool nothingRow;
  final bool nothingSelected;

  /// Rows have a radio (or a check for a multiple slot) and the page a
  /// "Kies" (or "Klaar") button: at least two things to pick from.
  final bool radios;

  /// Ticks instead of radios, title "Welke kaartjes deel je?".
  final bool multiple;

  /// The kinds that can be added from here ("＋ Ander … toevoegen", or "＋
  /// Ander kaartje toevoegen" when several).
  final List<DisclosureSlot> addable;

  /// The slot is used by another choice too: the "telt voor twee vragen"
  /// line (2.14).
  final bool linked;

  const WhichCardRows({
    required this.rows,
    required this.oneKind,
    required this.nothingRow,
    required this.nothingSelected,
    required this.radios,
    required this.multiple,
    required this.addable,
    required this.linked,
  });
}

WhichCardRows _rows(
  DisclosurePlan plan,
  List<(int, DisclosureSlot)> slots,
  Chosen chosen, {
  required int choice,
  required bool optional,
  required bool shared,
}) {
  final rows = <WhichCardRow>[];
  final dead = <WhichCardRow>[];
  for (final (o, slot) in slots) {
    final picked = {for (final c in chosen.of(slot)) c.hash};
    final inUse = shared && chosen.option[choice] == o;
    for (final g in groupsOf(slot)) {
      final row = WhichCardRow(
        slot,
        o,
        g,
        selected: inUse && g.cards.any((c) => picked.contains(c.hash)),
      );
      (g.usable ? rows : dead).add(row);
    }
  }
  final multiple = slots.length == 1 && slots.single.$2.multiple;
  final pickable = rows.length + (optional ? 1 : 0);
  final ids = {for (final (_, slot) in slots) slot.id};
  final linked = plan.choices.indexed.any(
    (e) =>
        e.$1 != choice &&
        e.$2.options.any((o) => o.slots.any((s) => ids.contains(s.id))),
  );
  return WhichCardRows(
    rows: [...rows, ...dead],
    oneKind: {for (final (_, slot) in slots) slotType(slot)}.length == 1,
    nothingRow: optional,
    nothingSelected: optional && !shared,
    radios: multiple || pickable >= 2,
    multiple: multiple,
    addable: [
      for (final (_, slot) in slots)
        if (canAddAnother(slot)) slot,
    ],
    linked: linked,
  );
}

/// "Welk kaartje deel je?" for small choice [i]: the cards of all its
/// options, one selection.
WhichCardRows rowsForChoice(
  int i,
  DisclosurePlan plan,
  DisclosureSelection s, {
  SharesOf sharesOf = _never,
}) {
  final choice = plan.choices[i];
  final chosen = resolve(plan, s, sharesOf: sharesOf);
  return _rows(
    plan,
    [
      for (final (o, option) in choice.options.indexed)
        if (option.slots.length == 1) (o, option.slots.single),
    ],
    chosen,
    choice: i,
    optional: choice.optional,
    shared: chosen.shared(i),
  );
}

/// "Welk kaartje deel je?" for one slot of the option in use of choice [i]
/// (a slot inside a big choice, or a multiple slot).
WhichCardRows rowsForSlot(
  int i,
  DisclosureSlot slot,
  DisclosurePlan plan,
  DisclosureSelection s, {
  SharesOf sharesOf = _never,
}) {
  final chosen = resolve(plan, s, sharesOf: sharesOf);
  return _rows(
    plan,
    [(chosen.option[i], slot)],
    chosen,
    choice: i,
    optional: false,
    shared: true,
  );
}

/// One block of "Welke combinatie deel je?".
class CombinationBlock {
  final int option;

  /// Every slot has a usable card.
  final bool complete;

  /// The chosen one.
  final bool selected;

  /// Not complete: the slots still to add ("Nog toevoegen: {names}").
  final List<DisclosureSlot> missing;

  const CombinationBlock(
    this.option, {
    required this.complete,
    required this.selected,
    this.missing = const [],
  });
}

/// The content of "Welke combinatie deel je?".
class CombinationBlocks {
  final List<CombinationBlock> blocks;
  final bool nothingRow;
  final bool nothingSelected;

  /// A "Kies" button: at least two blocks with a radio.
  final bool choose;

  const CombinationBlocks(
    this.blocks, {
    required this.nothingRow,
    required this.nothingSelected,
    required this.choose,
  });
}

/// The options of choice [i]: complete first, then the ones that can still
/// be completed from Yivi; request order within each group. An option that
/// cannot be completed from Yivi is left out (2.10).
CombinationBlocks combinationBlocks(
  int i,
  DisclosurePlan plan,
  DisclosureSelection s, {
  SharesOf sharesOf = _never,
}) {
  final choice = plan.choices[i];
  final chosen = resolve(plan, s, sharesOf: sharesOf);
  final shared = chosen.shared(i);
  final done = <CombinationBlock>[];
  final todo = <CombinationBlock>[];
  for (final (o, option) in choice.options.indexed) {
    if (complete(option)) {
      done.add(
        CombinationBlock(
          o,
          complete: true,
          selected: shared && chosen.option[i] == o,
        ),
      );
    } else if (_canComplete(option)) {
      todo.add(
        CombinationBlock(
          o,
          complete: false,
          selected: false,
          missing: _todoSlots(option),
        ),
      );
    }
  }
  final pickable = done.length + (choice.optional ? 1 : 0);
  return CombinationBlocks(
    [...done, ...todo],
    nothingRow: choice.optional,
    nothingSelected: choice.optional && !shared,
    choose: pickable >= 2,
  );
}

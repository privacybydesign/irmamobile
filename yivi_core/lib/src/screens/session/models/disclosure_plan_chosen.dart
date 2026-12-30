part of "disclosure_plan_view.dart";

// --- Defaults and what is chosen ---------------------------------------------------

/// The card(s) [slot] starts on (2.6): all usable cards for a multiple
/// slot; else the card last shared with this requestor, else last shared
/// with anyone, else the first usable card, passing over [taken] (the cards
/// of the option's other slots) where it can.
List<SelectableCredentialInstance> defaultCards(
  DisclosureSlot slot, {
  SharesOf sharesOf = _never,
  Set<String> taken = const {},
}) {
  final cards = slot.candidates.where(usable).toList();
  if (cards.isEmpty) return const [];
  if (slot.multiple) return cards;
  int latestFirst(DateTime? a, DateTime? b) =>
      a == null ? (b == null ? 0 : 1) : (b == null ? -1 : b.compareTo(a));
  final ranked = [...cards]
    ..sort((a, b) {
      final sa = sharesOf(a.hash), sb = sharesOf(b.hash);
      final them = latestFirst(sa.withRequestor, sb.withRequestor);
      if (them != 0) return them;
      return latestFirst(sa.withAnyone, sb.withAnyone);
    });
  return [
    ranked.firstWhereOrNull((c) => !taken.contains(c.hash)) ?? ranked.first,
  ];
}

/// The option [choice] starts on (2.6): the complete option last shared with
/// this requestor (all its slots), else the first complete one; -1 when none
/// is complete.
int defaultOption(DisclosureChoice choice, {SharesOf sharesOf = _never}) {
  DateTime? lastShared(DisclosureOption option) {
    DateTime? last;
    for (final slot in option.slots) {
      final times = [
        for (final c in slot.candidates.where(usable))
          ?sharesOf(c.hash).withRequestor,
      ];
      if (times.isEmpty) return null;
      final latest = times.reduce((a, b) => a.isAfter(b) ? a : b);
      if (last == null || latest.isAfter(last)) last = latest;
    }
    return last;
  }

  var best = -1;
  DateTime? bestAt;
  for (final (o, option) in choice.options.indexed) {
    if (!complete(option)) continue;
    final at = lastShared(option);
    if (at != null && (bestAt == null || at.isAfter(bestAt))) {
      best = o;
      bestAt = at;
    }
  }
  return best >= 0 ? best : choice.options.indexWhere(complete);
}

/// The option of choice [index] in use: the user's pick while it is
/// complete, else [defaultOption]. -1 when none is complete.
int chosenOption(
  int index,
  DisclosureChoice choice,
  DisclosureSelection s, {
  SharesOf sharesOf = _never,
}) {
  final picked = s.option[index];
  if (picked != null &&
      picked >= 0 &&
      picked < choice.options.length &&
      complete(choice.options[picked])) {
    return picked;
  }
  return defaultOption(choice, sharesOf: sharesOf);
}

/// The cards in use for [slot]: the user's usable picks that are still
/// candidates (a stale pick falls back), else [defaultCards].
List<SelectableCredentialInstance> chosenCards(
  DisclosureSlot slot,
  DisclosureSelection s, {
  SharesOf sharesOf = _never,
  Set<String> taken = const {},
}) {
  final usableCards = slot.candidates.where(usable).toList();
  final picked = [
    for (final hash in s.cards[_selectionKey(slot)] ?? const <String>[])
      ?usableCards.firstWhereOrNull((c) => c.hash == hash),
  ];
  if (picked.isNotEmpty) return slot.multiple ? picked : [picked.first];
  return defaultCards(slot, sharesOf: sharesOf, taken: taken);
}

/// The selection worked out for the whole plan: per choice the option in
/// use, and per slot id the cards. A slot id that appears in two choices has
/// one set of cards (the first place it is resolved).
class Chosen {
  final DisclosurePlan plan;
  final DisclosureSelection selection;

  /// Per choice the option in use; -1 when none is complete.
  final List<int> option;

  /// Per slot id the cards in use (only for slots of options in use).
  final Map<String, List<SelectableCredentialInstance>> cards;

  const Chosen._(this.plan, this.selection, this.option, this.cards);

  /// Whether choice [i] is shared: a required one always, an optional one
  /// when switched on; and it has a complete option.
  bool shared(int i) =>
      option[i] >= 0 &&
      (!plan.choices[i].optional || selection.optionalOn.contains(i));

  /// The cards of [slot] in use.
  List<SelectableCredentialInstance> of(DisclosureSlot slot) =>
      cards[_selectionKey(slot)] ?? const [];

  /// The option of choice [i] in use, or null.
  DisclosureOption? optionOf(int i) =>
      option[i] < 0 ? null : plan.choices[i].options[option[i]];
}

Chosen resolve(
  DisclosurePlan plan,
  DisclosureSelection s, {
  SharesOf sharesOf = _never,
}) {
  final options = <int>[];
  final cards = <String, List<SelectableCredentialInstance>>{};
  for (final (i, choice) in plan.choices.indexed) {
    final o = chosenOption(i, choice, s, sharesOf: sharesOf);
    options.add(o);
    if (o < 0) continue;
    final taken = <String>{};
    for (final slot in choice.options[o].slots) {
      final chosen = cards[_selectionKey(slot)] ??= chosenCards(
        slot,
        s,
        sharesOf: sharesOf,
        taken: taken,
      );
      taken.addAll(chosen.map((c) => c.hash));
    }
  }
  return Chosen._(plan, s, options, cards);
}

/// What is sent to irmago when the user shares: per choice the option in use
/// and the cards per slot, each with every attribute it shows; -1 for an
/// optional choice that is not shared.
List<ChoiceSelection> answerFor(
  DisclosurePlan plan,
  DisclosureSelection s, {
  SharesOf sharesOf = _never,
}) {
  final chosen = resolve(plan, s, sharesOf: sharesOf);
  return [
    for (final (i, _) in plan.choices.indexed)
      if (!chosen.shared(i))
        ChoiceSelection.none()
      else
        ChoiceSelection(
          option: chosen.option[i],
          slots: [
            for (final slot in chosen.optionOf(i)!.slots)
              SlotSelection(
                slotId: slot.id,
                credentials: [
                  for (final card in chosen.of(slot))
                    SelectedCredential(
                      credentialId: card.credentialId,
                      credentialHash: card.hash,
                      attributePaths: [
                        for (final a in card.attributes) a.claimPath,
                      ],
                    ),
                ],
              ),
          ],
        ),
  ];
}

/// The cards that are shared (the pile, the done screen): required and
/// shared optional, each card once.
List<SelectableCredentialInstance> usedCards(
  DisclosurePlan plan,
  DisclosureSelection s, {
  SharesOf sharesOf = _never,
}) {
  final chosen = resolve(plan, s, sharesOf: sharesOf);
  final seen = <String>{};
  return [
    for (final (i, _) in plan.choices.indexed)
      if (chosen.shared(i))
        for (final slot in chosen.optionOf(i)!.slots)
          for (final card in chosen.of(slot))
            if (seen.add(card.hash)) card,
  ];
}

// --- The overview (2.2) ---------------------------------------------------------

/// One block of values on the overview: the cards whose values it lists.
/// A card without attributes is the one row "only that you have this card".
class ValueBlock {
  /// The choice it belongs to.
  final int choice;
  final List<SelectableCredentialInstance> cards;

  /// The block of a shared optional choice: its own card, with the chip.
  final bool optional;

  const ValueBlock(this.choice, this.cards, {this.optional = false});
}

/// What the overview lists: per required choice a block of the cards of its
/// option (one block per card of a multiple slot), then one block per shared
/// optional choice. A slot id used by two choices is listed once.
List<ValueBlock> overviewBlocks(
  DisclosurePlan plan,
  DisclosureSelection s, {
  SharesOf sharesOf = _never,
}) {
  final chosen = resolve(plan, s, sharesOf: sharesOf);
  final listed = <String>{};
  List<ValueBlock> blocksOf(int i, {required bool optional}) {
    final main = <SelectableCredentialInstance>[];
    final extra = <ValueBlock>[];
    for (final slot in chosen.optionOf(i)!.slots) {
      if (!listed.add(_selectionKey(slot))) continue;
      if (slot.multiple) {
        for (final card in chosen.of(slot)) {
          extra.add(ValueBlock(i, [card], optional: optional));
        }
      } else {
        main.addAll(chosen.of(slot));
      }
    }
    return [
      if (main.isNotEmpty) ValueBlock(i, main, optional: optional),
      ...extra,
    ];
  }

  return [
    for (final (i, choice) in plan.choices.indexed)
      if (!choice.optional && chosen.shared(i)) ...blocksOf(i, optional: false),
    for (final (i, choice) in plan.choices.indexed)
      if (choice.optional && chosen.shared(i)) ...blocksOf(i, optional: true),
  ];
}

/// Whether anything in [plan] can change ("Wijzig" rather than "Bekijk"): a
/// choice with several options, an optional one, or a slot with more than one
/// card or a card that can be added.
bool canChangeAnything(DisclosurePlan plan) => plan.choices.any(
  (c) =>
      c.options.length > 1 ||
      c.optional ||
      c.options.any((o) => o.slots.any(_slotChangeable)),
);

/// The optional choices that are not shared but could be, or could be added:
/// what the hint under the pile counts (2.2). A choice that can be neither is
/// left out (2.10).
List<int> optionalHint(
  DisclosurePlan plan,
  DisclosureSelection s, {
  SharesOf sharesOf = _never,
}) {
  final chosen = resolve(plan, s, sharesOf: sharesOf);
  return [
    for (final (i, choice) in plan.choices.indexed)
      if (choice.optional &&
          !chosen.shared(i) &&
          (chosen.option[i] >= 0 || addWays(choice).isNotEmpty))
        i,
  ];
}

/// The names of the shared values the requestor declared it keeps (2.14),
/// each name once, in the order they are listed.
List<String> keptNames(
  DisclosurePlan plan,
  DisclosureSelection s, {
  SharesOf sharesOf = _never,
}) {
  final names = <String>[];
  for (final block in overviewBlocks(plan, s, sharesOf: sharesOf)) {
    for (final card in block.cards) {
      for (final a in card.attributes) {
        if (a.intentToRetain == true &&
            !names.contains(a.effectiveDisplayName)) {
          names.add(a.effectiveDisplayName);
        }
      }
    }
  }
  return names;
}

part of "disclosure_plan_view.dart";

// --- Adding (2.1, 2.5.3) ---------------------------------------------------------

/// One way to answer a choice by adding cards: an option that is not
/// complete but can be completed from Yivi.
class AddWay {
  final int option;

  /// The slots it still needs, and the ones that already have a card.
  final List<DisclosureSlot> todo;
  final List<DisclosureSlot> owned;

  const AddWay(this.option, this.todo, this.owned);

  /// The problem of its first slot to do (a card that must be added again).
  CardProblem? get problem => slotProblem(todo.first);
}

/// The ways to answer [choice] by adding, nearest first ([_nearestFirst]).
/// An option that cannot be completed from Yivi is not a way (2.10).
List<AddWay> addWays(DisclosureChoice choice) => _nearestFirst([
  for (final (o, option) in choice.options.indexed)
    if (!complete(option) && _canComplete(option))
      AddWay(o, _todoSlots(option), [
        for (final slot in option.slots)
          if (slot.candidates.any(usable)) slot,
      ]),
]);

/// Ways you already hold part of first (least left to add first), then the
/// rest; request order within each group.
List<AddWay> _nearestFirst(List<AddWay> ways) {
  int rank(AddWay w) => (w.owned.isNotEmpty ? 0 : 100) + w.todo.length;
  return ways.indexed
      .sortedByCompare((e) => e, (a, b) {
        final r = rank(a.$2) - rank(b.$2);
        return r != 0 ? r : a.$1 - b.$1;
      })
      .map((e) => e.$2)
      .toList();
}

/// The required choices that stop the request: no option is complete and
/// none can be completed from Yivi (2.10).
List<int> blockedChoices(DisclosurePlan plan) => [
  for (final (i, choice) in plan.choices.indexed)
    if (needsWork(choice) && addWays(choice).isEmpty) i,
];

/// A card in the app with another value than is asked (2.1): the card, the
/// attribute that differs, and what is asked of it.
class OtherValue {
  final Credential card;
  final Attribute have;
  final Attribute asked;

  const OtherValue(this.card, this.have, this.asked);
}

/// For a required choice that cannot be answered: the card in the app of a
/// kind its first way needs, with another value than is asked. irmago does
/// not send such cards as candidates, so they are found in [wallet].
OtherValue? _otherValueOf(DisclosureChoice choice, List<Credential> wallet) {
  if (!needsWork(choice)) return null;
  for (final way in addWays(choice)) {
    for (final slot in way.todo) {
      if (slot.candidates.isNotEmpty) continue;
      for (final d in slot.obtainable) {
        for (final card in wallet.where(
          (c) => c.credentialId == d.credentialId,
        )) {
          for (final asked in d.attributes) {
            final allowed = allowedValues(asked);
            if (allowed.isEmpty) continue;
            final have = attributeAt(card.attributes, asked.claimPath);
            if (have == null || allowed.any((v) => sameValue(have.value, v))) {
              continue;
            }
            return OtherValue(card, have, asked);
          }
        }
      }
    }
  }
  return null;
}

/// The state of a row of the add step.
enum AddRowState {
  /// Answered now: "Staat nu in je app".
  done,

  /// One way to add it.
  oneWay,

  /// Several ways, each one card: "Kies er één om toe te voegen."
  severalCards,

  /// Several ways, some with several cards: "Kies uit drie mogelijkheden".
  severalThings,

  /// Yivi cannot add it: the request stops here (2.10).
  blocked,
}

/// One row of the add step (2.1).
class AddStepRow {
  final int choice;
  final AddRowState state;

  /// The ways to add it, nearest first; empty when done or blocked.
  final List<AddWay> ways;

  /// When done: the option now in use.
  final int? doneOption;

  /// A card that must be added again (one way), or the first way that has
  /// such a card (several ways), and that way.
  final CardProblem? problem;
  final AddWay? problemWay;

  /// A card in the app with another value than is asked.
  final OtherValue? otherValue;

  /// One way of several slots, of which some are owned: "Horen bij elkaar ·
  /// {have} van {total} in je app".
  final (int, int)? together;

  /// What is asked of the values, per attribute with allowed values (the
  /// blue tags), of the first way.
  final List<Attribute> asked;

  /// Blocked: the option it is about, its problem, and its first slot to do.
  final DisclosureSlot? blockedSlot;

  const AddStepRow({
    required this.choice,
    required this.state,
    this.ways = const [],
    this.doneOption,
    this.problem,
    this.problemWay,
    this.otherValue,
    this.together,
    this.asked = const [],
    this.blockedSlot,
  });

  bool get todo => state != AddRowState.done && state != AddRowState.blocked;
}

/// The rows of the add step: the choices that needed work when the request
/// opened ([fixed]), each with its state now; when a required choice cannot
/// be completed from Yivi, only the rows that stop the request (2.10).
List<AddStepRow> addStepRows(
  DisclosurePlan plan,
  List<int> fixed, {
  List<Credential> wallet = const [],
}) {
  final blocked = blockedChoices(plan);
  final shown = blocked.isNotEmpty ? blocked : fixed;
  return [
    for (final i in shown)
      if (i < plan.choices.length) _rowOf(plan, i, wallet),
  ];
}

AddStepRow _rowOf(DisclosurePlan plan, int i, List<Credential> wallet) {
  final choice = plan.choices[i];
  if (!needsWork(choice)) {
    return AddStepRow(
      choice: i,
      state: AddRowState.done,
      doneOption: choice.options.indexWhere(complete),
    );
  }
  final ways = addWays(choice);
  if (ways.isEmpty) {
    // A choice without any option (all it asks is no longer issued, say)
    // has no slot to name.
    final slot = choice.options.isEmpty
        ? null
        : _todoSlots(choice.options.first).firstOrNull;
    return AddStepRow(
      choice: i,
      state: AddRowState.blocked,
      problem: slot == null ? null : slotProblem(slot),
      blockedSlot: slot,
    );
  }
  final asked = [
    for (final slot in ways.first.todo)
      for (final a in addableFor(slot)?.attributes ?? const <Attribute>[])
        if (allowedValues(a).isNotEmpty) a,
  ];
  if (ways.length == 1) {
    final way = ways.single;
    final option = choice.options[way.option];
    return AddStepRow(
      choice: i,
      state: AddRowState.oneWay,
      ways: ways,
      problem: way.problem,
      problemWay: way.problem == null ? null : way,
      otherValue: _otherValueOf(choice, wallet),
      together: option.slots.length > 1
          ? (option.slots.length - way.todo.length, option.slots.length)
          : null,
      asked: asked,
    );
  }
  final bad = ways.firstWhereOrNull((w) => w.problem != null);
  return AddStepRow(
    choice: i,
    state: ways.any((w) => choice.options[w.option].slots.length > 1)
        ? AddRowState.severalThings
        : AddRowState.severalCards,
    ways: ways,
    problem: bad?.problem,
    problemWay: bad,
    otherValue: _otherValueOf(choice, wallet),
    asked: asked,
  );
}

/// The row the add step draws as a picture of what you add, in place of the
/// row: exactly one row, still to do, of single cards (one way of one card,
/// or several ways of one card each), with nothing else to explain (no card
/// with another value, no card of another kind just added, nothing that
/// stops the request). Null: the rows as a list.
AddStepRow? addStepPictureRow(
  DisclosurePlan plan,
  List<int> fixed, {
  List<Credential> wallet = const [],
}) {
  if (plan.wrongCredentialIssued != null) return null;
  final rows = addStepRows(plan, fixed, wallet: wallet);
  if (rows.length != 1) return null;
  final row = rows.single;
  if (row.otherValue != null) return null;
  return switch (row.state) {
    AddRowState.oneWay when row.together == null => row,
    AddRowState.severalCards => row,
    _ => null,
  };
}

/// The title of the add step.
enum AddStepTitle {
  /// "{requestor} vraagt om gegevens die je nog mist": cards to add.
  cards,

  /// The same heading, where a choice in the list has an option of several
  /// cards.
  things,

  /// "Alles is toegevoegd".
  done,

  /// "In je app staat iets anders": every row still to do has a card with
  /// another value.
  otherValue,

  /// "{requestor} vraagt om een kaartje dat je hier niet kunt toevoegen"
  /// (2.10).
  blocked,
}

/// The header and footer of the add step.
class AddStepHeader {
  final AddStepTitle title;

  /// The number of choices in the list (for [AddStepTitle.cards]).
  final int count;

  /// Whether to show the help text under the list (a row has a card with
  /// another value).
  final bool otherValueHelp;

  const AddStepHeader({
    required this.title,
    required this.count,
    required this.otherValueHelp,
  });
}

AddStepHeader addStepHeader(
  DisclosurePlan plan,
  List<int> fixed, {
  List<Credential> wallet = const [],
}) {
  final rows = addStepRows(plan, fixed, wallet: wallet);
  final blocked = blockedChoices(plan).isNotEmpty;
  final left = rows.where((r) => r.todo).toList();
  final other = left.where((r) => r.otherValue != null).length;
  final things = fixed.any(
    (i) => i < plan.choices.length && isBig(plan.choices[i]),
  );
  return AddStepHeader(
    title: blocked
        ? AddStepTitle.blocked
        : left.isNotEmpty && other == left.length
        ? AddStepTitle.otherValue
        : left.isEmpty
        ? AddStepTitle.done
        : things
        ? AddStepTitle.things
        : AddStepTitle.cards,
    count: fixed.length,
    otherValueHelp: other > 0 && !blocked,
  );
}

/// What the bottom button of the add step does.
enum NextKind {
  /// "{name} toevoegen".
  add,

  /// "{name} opnieuw toevoegen": a card that is revoked or expired.
  addAgain,

  /// "{name} opnieuw ophalen": the card in the app has another value.
  fetchAgain,

  /// "Kies wat je toevoegt": several ways ("Kies een kaartje" when the
  /// one row is drawn as a picture).
  choose,

  /// "Bekijk wat je deelt": everything is in the app.
  review,

  /// "Sluiten": the request cannot be finished (2.10).
  close,
}

class NextAction {
  final NextKind kind;

  /// The row it is for, and its way (one way).
  final int? choice;
  final AddWay? way;

  const NextAction(this.kind, {this.choice, this.way});

  /// The names of what [way] still needs, joined by the screen with " + ".
  List<String> names() => [
    for (final slot in way?.todo ?? const <DisclosureSlot>[]) addName(slot),
  ];
}

/// The bottom button of the add step: the next row's action.
NextAction nextAction(
  DisclosurePlan plan,
  List<int> fixed, {
  List<Credential> wallet = const [],
}) {
  if (blockedChoices(plan).isNotEmpty) return const NextAction(NextKind.close);
  final row = addStepRows(
    plan,
    fixed,
    wallet: wallet,
  ).firstWhereOrNull((r) => r.todo);
  if (row == null) return const NextAction(NextKind.review);
  if (row.ways.length > 1) {
    return NextAction(NextKind.choose, choice: row.choice);
  }
  final way = row.ways.single;
  return NextAction(
    row.otherValue != null
        ? NextKind.fetchAgain
        : way.problem != null
        ? NextKind.addAgain
        : NextKind.add,
    choice: row.choice,
    way: way,
  );
}

/// What the blue tag of an asked value says (2.12): the name, the first
/// three allowed values, and how many more there are.
class AskedTag {
  final String name;
  final List<AttributeValue> shown;
  final int more;

  const AskedTag(this.name, this.shown, this.more);
}

AskedTag? askedTag(Attribute attribute) {
  final values = allowedValues(attribute);
  if (values.isEmpty) return null;
  return AskedTag(
    attribute.effectiveDisplayName,
    values.length <= 3 ? values : values.take(3).toList(),
    values.length <= 3 ? 0 : values.length - 3,
  );
}

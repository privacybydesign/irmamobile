import "dart:convert";

import "package:collection/collection.dart";

import "../../../models/credential.dart";
import "../../../models/credential_store.dart";
import "../../../models/session_state.dart";
import "../../../models/session_user_interaction.dart";
import "../../../util/string.dart";

part "disclosure_plan_add_step.dart";
part "disclosure_plan_change.dart";
part "disclosure_plan_chosen.dart";

// What the disclosure screens show, worked out from the plan irmago sends
// (choices → options → slots → candidates), the user's selection, and what
// was shared before. Pure functions returning what to show (not the words:
// the screens turn these into strings), so every rule can be unit tested
// without pumping a screen.

// --- The selection -----------------------------------------------------------

/// What the user picked in a request. Absent entries fall back to the
/// defaults ([defaultOption], [defaultCards]).
class DisclosureSelection {
  /// Choice index → option index.
  final Map<int, int> option;

  /// Slot id → the hashes of the chosen cards. Keyed by slot id alone
  /// ([_selectionKey]), so a DCQL query in several options or credential sets
  /// is one selection everywhere.
  final Map<String, List<String>> cards;

  /// The optional choices that are shared.
  final Set<int> optionalOn;

  const DisclosureSelection({
    this.option = const {},
    this.cards = const {},
    this.optionalOn = const {},
  });

  DisclosureSelection withOption(int choice, int option) => DisclosureSelection(
    option: {...this.option, choice: option},
    cards: cards,
    optionalOn: optionalOn,
  );

  DisclosureSelection withCards(String slotId, List<String> hashes) =>
      DisclosureSelection(
        option: option,
        cards: {...cards, slotId: hashes},
        optionalOn: optionalOn,
      );

  DisclosureSelection withOptional(int choice, {required bool on}) =>
      DisclosureSelection(
        option: option,
        cards: cards,
        optionalOn: on
            ? {...optionalOn, choice}
            : ({...optionalOn}..remove(choice)),
      );
}

/// The key a slot's selection is kept under: its id. A query that sits in
/// two credential sets is then one choice wherever it appears (IRMA slot ids
/// carry their discon, so they never join).
String _selectionKey(DisclosureSlot slot) => slot.id;

/// When a card was last shared: with this requestor, and with anyone.
class LastShared {
  final DateTime? withRequestor;
  final DateTime? withAnyone;

  const LastShared({this.withRequestor, this.withAnyone});

  static const never = LastShared();
}

/// What was shared before, per candidate hash.
typedef SharesOf = LastShared Function(String hash);

LastShared _never(String _) => LastShared.never;

// --- Cards and slots -----------------------------------------------------------

/// Whether [candidate] can be shared for this request: irmago's verdict,
/// never derived in the app from dates or flags.
bool usable(SelectableCredentialInstance candidate) => candidate.usable;

/// Whether every slot of [option] has a usable card.
bool complete(DisclosureOption option) =>
    option.slots.every((slot) => slot.candidates.any(usable));

/// Whether [choice] is required and cannot be answered yet.
bool needsWork(DisclosureChoice choice) =>
    !choice.optional && !choice.options.any(complete);

/// Whether [choice] is big: some option needs more than one card.
bool isBig(DisclosureChoice choice) =>
    choice.options.any((o) => o.slots.length > 1);

/// Whether every required choice of [plan] can be answered.
bool canShare(DisclosurePlan plan) => !plan.choices.any(needsWork);

/// Whether every choice of [plan] is optional (and there is one at all).
bool nothingRequired(DisclosurePlan plan) =>
    plan.choices.isNotEmpty && plan.choices.every((c) => c.optional);

/// Whether Yivi can send the user to get [descriptor]: it has an issue URL.
bool _canBeAdded(CredentialDescriptor descriptor) =>
    hostOf(descriptor.issueURL) != null;

/// Whether a card of [slot]'s kind can be added (again): one of its
/// descriptors has an issue URL. irmago only offers another card of a type
/// that is not a singleton next to a usable one.
bool canAddAnother(DisclosureSlot slot) => slot.obtainable.any(_canBeAdded);

/// The descriptor to add for [slot]: the first that Yivi can add, else the
/// first (which says what is asked).
CredentialDescriptor? addableFor(DisclosureSlot slot) =>
    slot.obtainable.firstWhereOrNull(_canBeAdded) ??
    slot.obtainable.firstOrNull;

/// The name of [slot]'s kind: of its first card, else of what it offers to
/// add.
String slotName(DisclosureSlot slot) =>
    slot.candidates.firstOrNull?.name ??
    slot.obtainable.firstOrNull?.name ??
    slot.id;

/// The name of the card to add for [slot]: of what [addableFor] adds,
/// else [slotName].
String addName(DisclosureSlot slot) => addableFor(slot)?.name ?? slotName(slot);

/// The names of [slots] as one ("Paspoort + Rijbewijs"): [slotName]s, or
/// with [toAdd] the [addName]s.
String slotNames(Iterable<DisclosureSlot> slots, {bool toAdd = false}) =>
    slots.map(toAdd ? addName : slotName).join(" + ");

/// The [slotNames] of each of [options], in one line.
String optionNames(Iterable<DisclosureOption> options, {bool toAdd = false}) =>
    [for (final o in options) slotNames(o.slots, toAdd: toAdd)].join(" · ");

/// The issuer of [slot]'s kind, as for [slotName].
TrustedParty? slotIssuer(DisclosureSlot slot) =>
    slot.candidates.firstOrNull?.issuer ?? slot.obtainable.firstOrNull?.issuer;

/// The credential type id of [slot]'s cards.
String slotType(DisclosureSlot slot) =>
    slot.candidates.firstOrNull?.credentialId ??
    slot.obtainable.firstOrNull?.credentialId ??
    slot.id;

/// Why a card cannot be shared: irmago's `unusable_reason`.
enum CardProblem { revoked, expired, usedUp, notRevocable }

CardProblem? problemOf(SelectableCredentialInstance candidate) =>
    candidate.usable
    ? null
    : switch (candidate.unusableReason) {
        UnusableReason.revoked => CardProblem.revoked,
        UnusableReason.expired => CardProblem.expired,
        UnusableReason.usedUp => CardProblem.usedUp,
        UnusableReason.notRevocable => CardProblem.notRevocable,
        null => CardProblem.expired,
      };

/// The problem of a slot without a usable card that has cards: of its first
/// card. Null when it has a usable card, or none at all.
CardProblem? slotProblem(DisclosureSlot slot) => slot.candidates.any(usable)
    ? null
    : slot.candidates.map(problemOf).firstOrNull;

/// The slots of [option] still without a usable card.
List<DisclosureSlot> _todoSlots(DisclosureOption option) => [
  for (final slot in option.slots)
    if (!slot.candidates.any(usable)) slot,
];

/// Whether Yivi can get every card [option] still misses.
bool _canComplete(DisclosureOption option) =>
    _todoSlots(option).every((slot) => slot.obtainable.any(_canBeAdded));

// --- Identical cards (D3) --------------------------------------------------------

/// Cards of one slot that share exactly the same values: one row. [first] is
/// the card the row stands for.
class CandidateGroup {
  final List<SelectableCredentialInstance> cards;

  const CandidateGroup(this.cards);

  SelectableCredentialInstance get first => cards.first;
  int get count => cards.length;
  bool get usable => first.usable;
}

/// The candidates of [slot] grouped by what they share (names and the full
/// nested values), in candidate order. An unusable card never joins a usable
/// one.
List<CandidateGroup> groupsOf(DisclosureSlot slot) {
  final groups = <String, List<SelectableCredentialInstance>>{};
  for (final card in slot.candidates) {
    groups.putIfAbsent(_sharedValuesKey(card), () => []).add(card);
  }
  return [for (final cards in groups.values) CandidateGroup(cards)];
}

String _sharedValuesKey(SelectableCredentialInstance card) => jsonEncode([
  card.usable,
  card.credentialId,
  for (final a in card.attributes)
    [a.claimPath, a.displayName, a.value?.toJson()],
]);

// --- Values -------------------------------------------------------------------

/// What the required choices that cannot be answered yet offer to add: per
/// slot without a usable card, its descriptors.
List<CredentialDescriptor> missingDescriptors(DisclosurePlan? plan) => [
  for (final choice in plan?.choices ?? const <DisclosureChoice>[])
    if (needsWork(choice))
      for (final option in choice.options)
        for (final slot in option.slots)
          if (!slot.candidates.any(usable)) ...slot.obtainable,
];

/// The values [attribute] may have for the request: [Attribute.requestedValues],
/// or the one [Attribute.requestedValue] when the list is empty. Only values
/// that say something (a type alone asks for any value).
List<AttributeValue> allowedValues(Attribute attribute) => [
  for (final v
      in attribute.requestedValues.isNotEmpty
          ? attribute.requestedValues
          : [?attribute.requestedValue])
    if (v.hasConcreteValue) v,
];

/// The card picture of [instance]: the wallet card with the same hash
/// (which carries the issuer's design), or one built from the instance.
Credential sharedCardFor(
  SelectableCredentialInstance instance,
  List<Credential> wallet,
) =>
    wallet.firstWhereOrNull((c) => c.hash == instance.hash) ??
    Credential(
      credentialId: instance.credentialId,
      hash: instance.hash,
      name: instance.name,
      issuer: instance.issuer,
      image: instance.image,
      credentialInstanceIds: {instance.format: instance.hash},
      batchInstanceCountsRemaining: {
        instance.format: instance.batchInstanceCountRemaining,
      },
      attributes: instance.attributes,
      revoked: instance.revoked,
      revocationSupported: instance.revocationSupported,
      issueUrl: instance.issueUrl,
      issuanceDate: instance.issuanceDate,
      expiryDate: instance.expiryDate,
      isSingleton: instance.isSingleton,
      deprecated: instance.deprecated,
    );

/// The host of [url] without "www.", as shown under an option ("on
/// privacybydesign.foundation") and on its button ("Opens …"). Null when
/// there is no usable URL.
String? hostOf(String? url) {
  if (url == null || url.isEmpty) return null;
  final host = Uri.tryParse(url)?.host;
  if (host == null || host.isEmpty) return null;
  return host.withoutWww();
}

/// [name] for use inside a sentence ("Which email address?"): the first
/// letter lowercased when it is an ordinary capitalised word, but kept for
/// abbreviations and brand names such as "ID card", "iDIN" or "BSN", and
/// in German, where nouns keep their capital.
String inSentence(String name, {String? language}) {
  if (language == "de" || name.length < 2) return name;
  final first = name[0];
  final second = name[1];
  final ordinary =
      first != first.toLowerCase() && second == second.toLowerCase();
  return ordinary ? first.toLowerCase() + name.substring(1) : name;
}

/// The attribute of [attributes] at [claimPath], if there is one.
Attribute? attributeAt(List<Attribute> attributes, List<dynamic> claimPath) =>
    attributes.firstWhereOrNull(
      (a) => const ListEquality<dynamic>().equals(a.claimPath, claimPath),
    );

/// Whether [a] holds the same value as [b] (type and content).
bool sameValue(AttributeValue? a, AttributeValue b) =>
    a != null &&
    a.type == b.type &&
    a.string == b.string &&
    a.intValue == b.intValue &&
    a.boolValue == b.boolValue &&
    a.imagePath == b.imagePath &&
    a.base64Image == b.base64Image;

/// Whether [a] and [b] are the same party: by id, or by name when neither
/// has one (an OpenID4VP verifier without a registration).
bool sameParty(TrustedParty? a, TrustedParty b) {
  if (a == null) return false;
  if (a.id.isNotEmpty || b.id.isNotEmpty) return a.id == b.id;
  return a.name.trim().toLowerCase() == b.name.trim().toLowerCase();
}

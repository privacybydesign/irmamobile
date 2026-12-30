import "package:collection/collection.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/session_state.dart";
import "../../../providers/disclosure_selection_provider.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/credential_card/card_attribute_list.dart";
import "../../../widgets/flight/flight.dart";
import "../../../widgets/surfaces/surface_card.dart";
import "../layout/session_layout.dart";
import "../models/disclosure_plan_view.dart";
import "card_spots.dart";
import "choice_page.dart";
import "disclosure_change_page.dart" show CardHead, ChangeLinkRow;
import "disclosure_keys.dart";
import "disclosure_value_list.dart";
import "disclosure_words.dart";

/// "Welk kaartje deel je?" (2.5.1, 2.1 of round 2): a page of its own over
/// "Kies wat je deelt", for small choice [choice], or for [slot] of the
/// option in use of [choice] (a slot in a big choice, or one that takes
/// several cards). A tap only selects; the button at the bottom applies it
/// and goes back: "Kies", or "Klaar" where several can be ticked or there is
/// nothing to pick. Back discards what was picked. Another card ("＋ Ander …
/// toevoegen", one way per kind the page can add, also kinds already in the
/// app) is added in a sheet over the page ([onAdd]).
class WhichCardPage extends ConsumerStatefulWidget {
  final int sessionId;
  final int choice;
  final DisclosureSlot? slot;

  /// Adds one of [ways] in a sheet over the page.
  final void Function(List<AddWay> ways) onAdd;

  /// Back to "Kies wat je deelt": after the button applied what was picked,
  /// or by the back arrow without applying.
  final VoidCallback onDone;

  /// Where the cards are drawn: the rows' pictures are the
  /// [SpotPage.choice] places.
  final CardSpots spots;

  const WhichCardPage({
    super.key,
    required this.sessionId,
    required this.choice,
    this.slot,
    required this.onAdd,
    required this.onDone,
    required this.spots,
  });

  @override
  ConsumerState<WhichCardPage> createState() => _WhichCardPageState();
}

/// What is picked on the page before "Kies": a row (by its first card's
/// hash), "Niet delen" (null), or for several the ticked rows.
class _Pick {
  final String? hash;
  final Set<String> ticked;
  const _Pick({this.hash, this.ticked = const {}});
}

class _WhichCardPageState extends ConsumerState<WhichCardPage> {
  _Pick? _pick;

  @override
  Widget build(BuildContext context) {
    final t = context.tr;
    final palette = YiviPalette.of(context);
    final id = widget.sessionId;
    final read = choiceContextOf(ref, id, widget.choice);
    if (read == null) return const SizedBox.shrink();
    final (
      :plan,
      :choice,
      :selection,
      :sharesOf,
      :wallet,
      :requestor,
      :signing,
    ) = read;
    // The slot of the page, as the plan has it now.
    final slot = widget.slot == null
        ? null
        : choice.options
              .expand((o) => o.slots)
              .firstWhereOrNull((s) => s.id == widget.slot!.id);
    final content = slot == null
        ? rowsForChoice(widget.choice, plan, selection, sharesOf: sharesOf)
        : rowsForSlot(widget.choice, slot, plan, selection, sharesOf: sharesOf);

    // What is picked: the page's own pick, else what is in use.
    final inUse = content.rows.where((r) => r.selected).toList();
    final pick =
        _pick ??
        (content.multiple
            ? _Pick(ticked: {for (final r in inUse) r.group.first.hash})
            : inUse.isEmpty
            ? const _Pick()
            : _Pick(hash: inUse.first.group.first.hash));
    bool picked(SheetRow r) => content.multiple
        ? pick.ticked.contains(r.group.first.hash)
        : pick.hash == r.group.first.hash;
    final nothingPicked =
        content.nothingRow && pick.hash == null && !content.multiple;

    void apply() {
      final n = ref.read(disclosureSelectionProvider(id).notifier);
      if (content.multiple) {
        n.chooseCards(slot!.id, [
          for (final r in content.rows)
            if (pick.ticked.contains(r.group.first.hash)) r.group.first.hash,
        ]);
      } else if (pick.hash == null) {
        if (choice.optional) n.share(widget.choice, on: false);
      } else {
        final row = content.rows.firstWhere(
          (r) => r.group.first.hash == pick.hash,
        );
        n.chooseOption(widget.choice, row.option);
        n.chooseCards(row.slot.id, [row.group.first.hash]);
        if (choice.optional) n.share(widget.choice, on: true);
      }
      widget.onDone();
    }

    void tap(SheetRow r) => setState(() {
      if (content.multiple) {
        final next = {...pick.ticked};
        if (!next.remove(r.group.first.hash)) next.add(r.group.first.hash);
        // At least one stays picked.
        if (next.isNotEmpty) _pick = _Pick(ticked: next);
      } else {
        _pick = _Pick(hash: r.group.first.hash);
      }
    });

    void add() {
      final ways = [
        for (final s in content.addable)
          AddWay(
            choice.options.indexWhere((o) => o.slots.any((x) => x.id == s.id)),
            [s],
            const [],
          ),
      ];
      widget.onAdd(ways);
    }

    final first = content.rows.firstOrNull;
    // A choice of single values (one e-mail address of several): each row
    // is one name above one value, and its radio is in the row's middle.
    final single =
        content.rows.isNotEmpty &&
        content.rows.every((r) => r.group.first.attributes.length == 1);
    // The card and its name over rows of one kind; no line under it: the
    // gap to the first row is the separation.
    final head = content.oneKind && first != null
        ? Padding(
            padding: const EdgeInsets.fromLTRB(
              YiviSpace.x16,
              sessionRowInset,
              YiviSpace.x16,
              YiviSpace.x4,
            ),
            child: CardHead(
              // The place of the card picked on the page: after "Kies" it
              // flies from here to its place on "Kies wat je deelt".
              art: FlightSpot(
                flightKey: widget.spots.of(
                  SpotPage.choice,
                  pick.hash ?? (inUse.firstOrNull ?? first).group.first.hash,
                ),
                child: CredentialCardArt(
                  credential: sharedCardFor(first.group.first, wallet),
                  width: CardHead.artWidth,
                ),
              ),
              name: first.group.first.name,
              issuer: first.group.first.issuer.name,
            ),
          )
        : null;
    final children = <Widget>[
      if (content.nothingRow)
        PickRow(
          key: const Key("which_card_nothing"),
          radio: content.radios,
          multiple: false,
          selected: nothingPicked,
          onTap: () => setState(() => _pick = const _Pick()),
          child: const NotSharingLabel(),
        ),
      ?head,
      for (final r in content.rows)
        PickRow(
          key: Key("which_card_row_${r.group.first.hash}"),
          centred: single,
          radio: content.radios && r.problem == null,
          multiple: content.multiple,
          selected: picked(r),
          muted: r.problem != null,
          // The list's rows keep their own room above and below: 4 less
          // where a row is the first or the last thing.
          top: content.oneKind ? 10 : sessionRowInset,
          bottom: r.group.count > 1 || r.problem != null ? sessionRowInset : 10,
          onTap: r.problem != null || !content.radios ? null : () => tap(r),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!content.oneKind) ...[
                CardHead(
                  art: FlightSpot(
                    flightKey: widget.spots.of(
                      SpotPage.choice,
                      r.group.first.hash,
                    ),
                    child: CredentialCardArt(
                      credential: sharedCardFor(r.group.first, wallet),
                      width: CardHead.artWidth,
                    ),
                  ),
                  name: r.group.first.name,
                  issuer: r.group.first.issuer.name,
                ),
                const SizedBox(height: YiviSpace.x2),
              ],
              DisclosureValueList(card: r.group.first, requestor: requestor),
              if (r.group.count > 1)
                Text(
                  t("share.pick.same_values", {
                    "count": countWord(context, r.group.count),
                  }),
                  style: palette.rowSubtitle.copyWith(
                    color: palette.secondaryText,
                  ),
                ),
              if (r.problem case final p?)
                Text(
                  t(
                    signing
                        ? "share.problem.cant_use"
                        : "share.problem.cant_share",
                    {"problem": problemWord(context, p)},
                  ),
                  style: palette
                      .body(13, weight: FontWeight.w600)
                      .copyWith(color: palette.errorText),
                ),
            ],
          ),
        ),
      if (content.addable.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
          child: KeyedSubtree(
            // For tests: the type(s) it adds.
            key: Key(
              "sheet_add_${[for (final s in content.addable) slotType(s)].join("+")}",
            ),
            child: ChangeLinkRow(
              key: const Key("which_card_add"),
              label: content.addable.length == 1
                  ? t("share.pick.add_another", {
                      "another": anotherOf(
                        context,
                        slotName(content.addable.single),
                        midSentence: true,
                      ),
                      "name": slotName(content.addable.single),
                    })
                  : t("share.pick.add_card"),
              shortLabel: content.addable.length == 1
                  ? t("share.pick.add_card")
                  : null,
              disc: Icons.add_rounded,
              onTap: add,
            ),
          ),
        ),
    ];

    return ChoicePageFrame(
      titleKey: content.multiple
          ? (signing ? "share.pick.title_many_sign" : "share.pick.title_many")
          : (signing ? "share.pick.title_sign" : "share.pick.title"),
      // A slot that takes several: not "only needs one".
      lead: content.multiple
          ? null
          : t(
              choice.optional ? "share.pick.optional" : "share.pick.one_needed",
              {"requestor": requestor},
            ),
      note: content.linked
          ? Text(
              t("share.pick.linked"),
              key: const Key("which_card_linked"),
              style: palette.paragraphSmall.copyWith(color: palette.text),
            )
          : null,
      onBack: widget.onDone,
      // Always a button (2.1): "Kies" with something to pick, "Klaar" where
      // several are ticked, and "Klaar" that only goes back when there is
      // nothing to pick.
      button: !content.radios
          ? ChoiceButton(
              key: DisclosureKeys.choiceDone,
              label: t("share.change.done"),
              onTap: widget.onDone,
            )
          : ChoiceButton(
              key: Key(
                content.multiple ? "which_card_done" : "which_card_choose",
              ),
              label: t(
                content.multiple ? "share.change.done" : "share.pick.choose",
              ),
              onTap: apply,
            ),
      children: [
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (n, c) in children.indexed)
                n == 0 || c is Padding || identical(children[n - 1], head)
                    ? c
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(color: palette.divider),
                          ),
                        ),
                        child: c,
                      ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A row with a radio (or a tick) at its end, top aligned with the first
/// line, or in the middle of the row when [centred]; [muted] greys a row
/// that cannot be picked.
class PickRow extends StatelessWidget {
  final bool radio;
  final bool multiple;
  final bool selected;
  final bool muted;

  /// The radio in the middle of the row: a choice of single values, where
  /// each row is one name above one value.
  final bool centred;
  final VoidCallback? onTap;
  final Widget child;

  /// The room above and below [child].
  final double top;
  final double bottom;

  const PickRow({
    super.key,
    required this.radio,
    required this.multiple,
    required this.selected,
    this.muted = false,
    this.centred = false,
    required this.onTap,
    required this.child,
    this.top = sessionRowInset,
    this.bottom = sessionRowInset,
  });

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: EdgeInsets.fromLTRB(YiviSpace.x16, top, YiviSpace.x16, bottom),
      child: Row(
        crossAxisAlignment: centred
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        spacing: YiviSpace.x12,
        children: [
          Expanded(
            child: Opacity(
              opacity: muted ? CardHead.mutedOpacity : 1,
              child: AttributeRowsInOneStop(child: child),
            ),
          ),
          if (radio)
            Padding(
              padding: EdgeInsets.only(top: centred ? 0 : 2),
              child: _Radio(selected: selected, tick: multiple),
            ),
        ],
      ),
    );
    // An option that cannot be picked says so.
    if (onTap == null) {
      return radio
          ? MergeSemantics(child: Semantics(enabled: false, child: row))
          : row;
    }
    // One of several (a radio button) or any number (a checkbox); without a
    // mark, a button.
    // One stop, with the card and its values.
    return MergeSemantics(
      child: Semantics(
        button: !radio,
        selected: radio ? null : selected,
        checked: radio ? selected : null,
        inMutuallyExclusiveGroup: radio && !multiple,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: row,
        ),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  final bool selected;
  final bool tick;
  const _Radio({required this.selected, required this.tick});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    if (tick) {
      return Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? palette.link : null,
          border: selected
              ? null
              : Border.all(color: palette.faint, width: 1.5),
        ),
        child: selected
            ? Icon(Icons.check_rounded, size: 15, color: palette.onLink)
            : null,
      );
    }
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? palette.link : palette.faint,
          width: selected ? 6.5 : 1.5,
        ),
      ),
    );
  }
}

/// "Niet delen": the row of a choice page that shares nothing of it.
class NotSharingLabel extends StatelessWidget {
  const NotSharingLabel({super.key});

  @override
  Widget build(BuildContext context) => Text(
    context.tr("share.change.not_sharing"),
    style: CardHead.nameStyle(YiviPalette.of(context), naturalHeight: true),
  );
}

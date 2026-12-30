import "package:collection/collection.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/session_state.dart";
import "../../../providers/disclosure_selection_provider.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/flight/flight.dart";
import "../../../widgets/surfaces/surface_card.dart";
import "../models/disclosure_plan_view.dart";
import "card_spots.dart";
import "choice_page.dart";
import "disclosure_change_page.dart" show CardHead, ChangeLinkRow;
import "disclosure_keys.dart";
import "disclosure_value_list.dart";
import "which_card_page.dart" show NotSharingLabel, PickRow;

/// "Welke combinatie deel je?" (2.5.2, 2.1 of round 2) for [choice]: a page
/// of its own over "Kies wat je deelt", one block per option, complete ones
/// first, each written out card by card. An option that can still be
/// completed has "Toevoegen" instead of a radio, which adds its cards in a
/// sheet over the page ([onAdd]). A tap selects; "Kies" applies and goes
/// back ("Klaar" only goes back when there are not two to pick from); back
/// discards.
class WhichCombinationPage extends ConsumerStatefulWidget {
  final int sessionId;
  final int choice;

  /// Adds [way] in a sheet over the page.
  final void Function(AddWay way) onAdd;

  /// Back to "Kies wat je deelt": after "Kies" applied what was picked, or
  /// by the back arrow without applying.
  final VoidCallback onDone;

  /// Where the cards are drawn: the pictures of the picked option are the
  /// [SpotPage.choice] places.
  final CardSpots spots;

  const WhichCombinationPage({
    super.key,
    required this.sessionId,
    required this.choice,
    required this.onAdd,
    required this.onDone,
    required this.spots,
  });

  @override
  ConsumerState<WhichCombinationPage> createState() =>
      _WhichCombinationPageState();
}

class _WhichCombinationPageState extends ConsumerState<WhichCombinationPage> {
  /// The option picked on the page; -1: "Niet delen"; null: what is in use.
  int? _pick;

  @override
  Widget build(BuildContext context) {
    final t = context.tr;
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
    final content = combinationBlocks(
      widget.choice,
      plan,
      selection,
      sharesOf: sharesOf,
    );
    final inUse =
        content.blocks.firstWhereOrNull((b) => b.selected)?.option ?? -1;
    final pick = _pick ?? inUse;

    void apply() {
      final n = ref.read(disclosureSelectionProvider(id).notifier);
      if (pick < 0) {
        n.share(widget.choice, on: false);
      } else {
        n.chooseOption(widget.choice, pick);
        if (choice.optional) n.share(widget.choice, on: true);
      }
      widget.onDone();
    }

    final blocks = <Widget>[
      if (content.nothingRow)
        SurfaceCard(
          child: PickRow(
            key: const Key("combination_nothing"),
            radio: true,
            multiple: false,
            selected: pick < 0,
            onTap: () => setState(() => _pick = -1),
            child: const NotSharingLabel(),
          ),
        ),
      for (final b in content.blocks)
        SurfaceCard(
          child: _OptionBlock(
            key: Key("combination_option_${b.option}"),
            option: choice.options[b.option],
            block: b,
            selected: b.complete && pick == b.option,
            radio: b.complete,
            selection: selection,
            requestor: requestor,
            wallet: wallet,
            // The cards of the picked option are its places: after "Kies"
            // they fly from here to theirs on "Kies wat je deelt".
            spots: pick == b.option ? widget.spots : null,
            onTap: b.complete ? () => setState(() => _pick = b.option) : null,
            onAdd: b.complete
                ? null
                : () {
                    final way = addWays(
                      choice,
                    ).firstWhereOrNull((w) => w.option == b.option);
                    if (way != null) widget.onAdd(way);
                  },
          ),
        ),
    ];

    return ChoicePageFrame(
      titleKey: signing
          ? "share.combination.title_sign"
          : "share.combination.title",
      lead: t(
        choice.optional ? "share.pick.optional" : "share.pick.one_needed",
        {"requestor": requestor},
      ),
      onBack: widget.onDone,
      // Always a button (2.1): "Kies" with two to pick from, else "Klaar",
      // which only goes back.
      button: content.choose
          ? ChoiceButton(
              key: const Key("combination_choose"),
              label: t("share.pick.choose"),
              onTap: apply,
            )
          : ChoiceButton(
              key: DisclosureKeys.choiceDone,
              label: t("share.change.done"),
              onTap: widget.onDone,
            ),
      children: [
        for (final (n, b) in blocks.indexed) ...[
          if (n > 0) const SizedBox(height: YiviSpace.x8),
          b,
        ],
      ],
    );
  }
}

/// One option: its names joined with " + " and the radio, then per slot the
/// card head (picture, name, issuer) and the values of its card; missing
/// cards faded, with "Nog toevoegen" and "Toevoegen".
class _OptionBlock extends StatelessWidget {
  final DisclosureOption option;
  final CombinationBlock block;
  final bool selected;
  final bool radio;
  final DisclosureSelection selection;
  final String requestor;
  final List<Credential> wallet;
  final CardSpots? spots;
  final VoidCallback? onTap;
  final VoidCallback? onAdd;

  const _OptionBlock({
    super.key,
    required this.option,
    required this.block,
    required this.selected,
    required this.radio,
    required this.selection,
    required this.requestor,
    required this.wallet,
    this.spots,
    required this.onTap,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final t = context.tr;
    final names = [for (final s in option.slots) addName(s)];
    return PickRow(
      radio: radio,
      multiple: false,
      selected: selected,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text(
            names.join(" + "),
            style: palette
                .display(15, weight: FontWeight.w700)
                .copyWith(color: palette.text),
          ),
          for (final s in option.slots)
            if (chosenCards(s, selection).firstOrNull case final card?)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CardHead(
                    art: FlightSpot.maybe(
                      spots?.of(SpotPage.choice, card.hash),
                      CredentialCardArt(
                        credential: sharedCardFor(card, wallet),
                        width: CardHead.artWidth,
                      ),
                    ),
                    name: card.name,
                    issuer: card.issuer.name,
                  ),
                  DisclosureValueList(card: card, requestor: requestor),
                ],
              )
            else if (addableFor(s) case final d?)
              CardHead(
                art: CardHead.missingArt(d),
                name: d.name,
                issuer: d.issuer.name,
                muted: true,
              ),
          if (!block.complete) ...[
            Text(
              t("share.combination.still_add", {
                "names": [for (final s in block.missing) addName(s)].join(", "),
              }),
              style: palette.rowSubtitle.copyWith(color: palette.secondaryText),
            ),
            ChangeLinkRow(
              key: Key("combination_add_${block.option}"),
              label: t("share.combination.add"),
              disc: Icons.add_rounded,
              onTap: onAdd,
            ),
          ],
        ],
      ),
    );
  }
}

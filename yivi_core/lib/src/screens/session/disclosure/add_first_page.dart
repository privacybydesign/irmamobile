import "package:collection/collection.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential_store.dart";
import "../../../models/requestor_trust.dart";
import "../../../models/session_state.dart";
import "../../../providers/wallet_cards_provider.dart";
import "../../../theme/yivi_edges.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/after_frame.dart";
import "../../../util/angle.dart";
import "../../../util/i18n.dart";
import "../../../util/pushed_routes.dart";
import "../../../widgets/bars/action_bar.dart";
import "../../../widgets/bars/compact_bar.dart";
import "../../../widgets/credential_card/add_plus_badge.dart";
import "../../../widgets/credential_card/attribute_list/value_tag.dart";
import "../../../widgets/credential_card/card_art/card_art_support.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/credential_card/card_fan.dart";
import "../../../widgets/credential_card/card_tile.dart";
import "../../../widgets/credential_card/credential_type_thumbnail.dart";
import "../../../widgets/flight/flight.dart";
import "../../../widgets/surfaces/surface_card.dart";
import "../../../widgets/text/balanced_text.dart";
import "../../../widgets/text/section_header.dart";
import "../layout/session_layout.dart";
import "../models/disclosure_plan_view.dart";
import "../requestor/party_hero.dart";
import "card_spots.dart";
import "disclosure_change_page.dart";
import "disclosure_keys.dart";
import "disclosure_words.dart";
import "flow_bar.dart";
import "party_page_frame.dart";

part "add_first_picture.dart";
part "add_first_row.dart";
part "add_first_words.dart";

/// "Eerst toevoegen" (2.1): who asks at the top ([PartyHero]: "{party}
/// vraagt om gegevens die je nog mist"), then the required choices that
/// could not be answered when the request opened ([fixed]). One card to add
/// is drawn: its picture in a white block, the card names under it
/// ([addStepPictureRow]); more are rows, one each, with what to add; done
/// rows stay, with a check. The bottom button does the next open row's
/// action, and once everything is in, "Bekijk wat je deelt" ([onReview]).
/// When a required card cannot be added from Yivi, only what stops the
/// request is shown and the button closes it (2.10).
class AddFirstPage extends ConsumerStatefulWidget {
  final SessionState session;
  final List<int> fixed;
  final VoidCallback onDismiss;

  /// Ends the session without asking ("Sluiten", "Niet delen").
  final VoidCallback onClose;

  /// "Bekijk wat je deelt".
  final VoidCallback onReview;

  /// Adds for choice [choice]: [way] when there is one, else the picker.
  final void Function(int choice, AddWay? way) onAdd;

  /// Per choice, where its row's picture is: an added card lands there.
  final GlobalKey Function(int choice) landingKey;

  /// Where each card in the app is drawn, for the flights between pages.
  final CardSpots spots;

  /// The pages pushed over this one (the requestor's), taken away when the
  /// request ends.
  final PushedRoutes? routes;

  const AddFirstPage({
    super.key,
    required this.session,
    required this.fixed,
    required this.onDismiss,
    required this.onClose,
    required this.onReview,
    required this.onAdd,
    required this.landingKey,
    required this.spots,
    this.routes,
  });

  @override
  ConsumerState<AddFirstPage> createState() => _AddFirstPageState();
}

class _AddFirstPageState extends ConsumerState<AddFirstPage>
    with HeaderUnderBarState {
  /// The header's heading (the party's name); once it has scrolled under
  /// the bar ([headerUnder]), the bar shows the party.
  @override
  final headerKey = GlobalKey(debugLabel: "add_step_header");

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final t = context.tr;
    final session = widget.session;
    final fixed = widget.fixed;
    final plan = session.disclosurePlan ?? DisclosurePlan(choices: const []);
    final wallet = ref.watch(walletCardsProvider);
    final requestor = session.requestor.name;
    final signing = session.type == SessionType.signature;
    final sign = signing ? "_sign" : "";
    final rows = addStepRows(plan, fixed, wallet: wallet);
    final drawn = <String>{};
    final header = addStepHeader(plan, fixed, wallet: wallet);
    final next = nextAction(plan, fixed, wallet: wallet);
    final picture = addStepPictureRow(plan, fixed, wallet: wallet);
    final blocked = header.title == AddStepTitle.blocked;
    final unknown = requestorTrustOf(session.requestor).risky;
    final split = useRequestSplit(context);
    if (!split) afterFrame(checkHeader);

    final params = {"requestor": requestor};
    // What blocks it: several cards, one to renew, or one to add.
    final blockedBy = rows.length > 1
        ? _Blocked.many
        : rows.singleOrNull?.problem != null
        ? _Blocked.renew
        : _Blocked.one;
    // What a screen reader hears for the heading: who asks, and for what.
    final heading = switch (header.title) {
      AddStepTitle.cards ||
      AddStepTitle.things => t("share.addstep.heading", params),
      AddStepTitle.blocked => t(switch (blockedBy) {
        _Blocked.many => "share.blocked.heading_many",
        _Blocked.renew => "share.blocked.heading_renew",
        _Blocked.one => "share.blocked.heading_add",
      }, params),
      _ => null,
    };
    // Above the rows: what to do with them, or what is the matter.
    final section = switch (header.title) {
      AddStepTitle.cards || AddStepTitle.things => t(
        // One card: one row left, and no way to fill it takes two.
        rows.where((r) => r.todo).length == 1 &&
                rows
                    .firstWhere((r) => r.todo)
                    .ways
                    .every((w) => w.todo.length == 1)
            ? "share.addstep.section_one"
            : "share.addstep.section_many",
      ),
      AddStepTitle.done => t("share.addstep.title_done"),
      AddStepTitle.otherValue => t("share.addstep.other_title"),
      AddStepTitle.blocked => t(switch (blockedBy) {
        _Blocked.many => "share.blocked.section_many",
        _Blocked.renew => "share.blocked.section_renew",
        _Blocked.one => "share.blocked.section_one",
      }),
    };
    final sentence = switch (header.title) {
      AddStepTitle.otherValue => t("share.addstep.other_lead", params),
      AddStepTitle.done => t("share.addstep.lead_done$sign", params),
      _ => null,
    };
    // Above the button, only when it cannot share: that nothing is shared.
    final blockedLine = blocked ? t("share.blocked.line$sign") : null;
    final names = next.names().join(" + ");
    final label = switch (next.kind) {
      NextKind.add => t("share.addstep.add", {"name": names}),
      NextKind.addAgain => t("share.addstep.add_again", {"name": names}),
      NextKind.fetchAgain => t("share.addstep.fetch_again", {"name": names}),
      // The one row drawn as a picture: choose one of its cards.
      NextKind.choose when picture != null => t("share.addstep.choose_one"),
      NextKind.choose => t("share.addstep.choose"),
      NextKind.review => t("share.addstep.review$sign"),
      NextKind.close => t("share.button.close"),
    };
    // When the names make it too long for one line.
    final shortLabel = switch (next.kind) {
      NextKind.add => t("share.addstep.add_short"),
      NextKind.addAgain => t("share.addstep.add_again_short"),
      NextKind.fetchAgain => t("share.addstep.fetch_again_short"),
      _ => null,
    };
    void go() => switch (next.kind) {
      NextKind.review => widget.onReview(),
      NextKind.close => widget.onClose(),
      NextKind.choose => widget.onAdd(next.choice!, null),
      _ => widget.onAdd(next.choice!, next.way),
    };
    void addFor(AddStepRow row) =>
        widget.onAdd(row.choice, row.ways.length == 1 ? row.ways.single : null);

    final wrong = plan.wrongCredentialIssued;
    void openTrust() => openPartyPage(
      context,
      session,
      cards: const [],
      onClose: widget.onClose,
      routes: widget.routes,
    );

    final barContent = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (blockedLine != null)
          Semantics(
            liveRegion: true,
            child: Text(
              blockedLine,
              key: DisclosureKeys.addStepLine,
              textAlign: TextAlign.center,
              style: palette.paragraphTight.copyWith(
                color: palette.secondaryText,
              ),
            ),
          ),
        KeyedSubtree(
          key: DisclosureKeys.next,
          // Nothing can be done here: closing is not the main action.
          child: ActionBar.primary(
            key: null,
            label: label,
            shortLabel: shortLabel,
            onTap: go,
            neutral: next.kind == NextKind.close,
          ),
        ),
      ],
    );
    final top = PartyHero(
      headingBoxKey: headerKey,
      requestor: session.requestor,
      // Everything is added: what comes next is sharing.
      sentence: header.title == AddStepTitle.done
          ? t(signing ? "share.hero.sign" : "share.hero.share")
          : t("share.hero.missing"),
      semanticsHeading: heading,
      lead: sentence,
      onInfo: openTrust,
      headingKey: DisclosureKeys.title,
      sentenceKey: DisclosureKeys.lead,
      lineKey: DisclosureKeys.partyLine,
    );

    Key rowKey(AddStepRow row) => Key(
      row.state == AddRowState.done
          ? "add_step_done_${row.choice}"
          : "add_step_row_${row.choice}",
    );
    final blockedSlot = rows.singleOrNull?.blockedSlot;
    final blockedCard = blockedSlot == null ? null : addableFor(blockedSlot);
    final pictured = picture == null ? null : _picturedCards(picture);
    final sectionLabel = SectionHeader(
      section,
      key: DisclosureKeys.addSection,
      top: 0,
    );
    final List<Widget> content;
    if (blocked && rows.length == 1 && blockedCard != null) {
      // One card that cannot be added: drawn, greyed, with why.
      final row = rows.single;
      content = [
        sectionLabel,
        _BlockedPicture(
          key: rowKey(row),
          card: blockedCard,
          name: addName(blockedSlot!),
          reason: [
            _blockedReason(context, row, blockedCard.issuer.name),
            t("share.blocked.reopen"),
          ].join(" "),
        ),
      ];
    } else if (picture != null && pictured != null && pictured.isNotEmpty) {
      final words = _wordsOf(context, plan, picture);
      content = [
        sectionLabel,
        _AddPicture(
          key: rowKey(picture),
          cards: pictured,
          words: words,
          landingKey: widget.landingKey(picture.choice),
          onTap: () => addFor(picture),
        ),
      ];
    } else {
      content = [
        sectionLabel,
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (n, row) in rows.indexed)
                _AddRow(
                  key: rowKey(row),
                  plan: plan,
                  row: row,
                  line: n > 0,
                  landingKey: widget.landingKey(row.choice),
                  spots: widget.spots,
                  drawn: drawn,
                  onTap: !row.todo ? null : () => addFor(row),
                ),
            ],
          ),
        ),
        if (blocked)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              YiviSpace.x12,
              14,
              YiviSpace.x12,
              0,
            ),
            child: BalancedText(
              t("share.blocked.reopen"),
              textKey: DisclosureKeys.addReopen,
              style: palette.paragraphSnug.copyWith(
                color: palette.secondaryText,
              ),
            ),
          ),
        if (header.otherValueHelp)
          _Help(
            key: DisclosureKeys.addStepHelp,
            text: t("share.addstep.other_help$sign"),
          ),
        if (wrong != null)
          _Help(
            key: DisclosureKeys.addStepWrongKind,
            text: t("share.offer.wrong_kind", {
              "name": wrong.name,
              "requestor": requestor,
            }),
          ),
      ];
    }

    // Held sideways, and on a tablet: who asks and the button in the panel
    // at the left; the picture or the rows at the right (5.6).
    return PartyPageFrame(
      session: session,
      onDismiss: widget.onDismiss,
      unknown: unknown,
      header: top,
      bar: FlowBar.slot(context, content: barContent, panel: split),
      content: content,
      contentKey: DisclosureKeys.addStep,
      scrolledPast: headerUnder,
      watchHeader: watchHeader,
    );
  }
}

/// What blocks the add step: several cards, one card to renew, or one
/// card to add.
enum _Blocked { many, renew, one }

class _Help extends StatelessWidget {
  final String text;
  const _Help({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(YiviSpace.x4, 14, YiviSpace.x4, 0),
      child: Text(
        text,
        style: palette
            .body(14.5)
            .copyWith(height: 21 / 14.5, color: palette.text),
      ),
    );
  }
}

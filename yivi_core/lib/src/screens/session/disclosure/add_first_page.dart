import "package:collection/collection.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential_store.dart";
import "../../../models/requestor_trust.dart";
import "../../../models/session_state.dart";
import "../../../providers/wallet_cards_provider.dart";
import "../../../theme/yivi_corners.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/after_frame.dart";
import "../../../util/i18n.dart";
import "../../../util/pushed_routes.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/bars/compact_bar.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/buttons/press_scale.dart";
import "../../../widgets/credential_card/add_plus_badge.dart";
import "../../../widgets/credential_card/card_art/card_art_support.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/credential_card/card_tile.dart";
import "../../../widgets/credential_card/credential_type_thumbnail.dart";
import "../../../widgets/flight/flight.dart";
import "../../../widgets/layout/fill_scroll_view.dart";
import "../../../widgets/text/balanced_text.dart";
import "../../../widgets/text/section_header.dart";
import "../layout/session_layout.dart";
import "../layout/session_scaffold.dart";
import "../models/disclosure_plan_view.dart";
import "../models/technical_details.dart";
import "../requestor/party_hero.dart";
import "../requestor/requestor_card.dart";
import "../requestor/requestor_trust_page.dart";
import "card_spots.dart";
import "disclosure_keys.dart";
import "disclosure_words.dart";
import "flow_bar.dart";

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

class _AddFirstPageState extends ConsumerState<AddFirstPage> {
  /// The header's heading (the party's name), and whether it has
  /// scrolled under the bar (the bar then shows the party).
  final _headerKey = GlobalKey(debugLabel: "add_step_header");
  final _scrolledPast = ValueNotifier(false);

  @override
  void dispose() {
    _scrolledPast.dispose();
    super.dispose();
  }

  void _checkHeader() {
    if (!mounted) return;
    _scrolledPast.value = headerUnderBar(context, _headerKey) ?? false;
  }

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
    final layout = SessionLayout.of(context);
    if (!layout.split) afterFrame(_checkHeader);

    final params = {"requestor": requestor};
    // What a screen reader hears for the heading: who asks, and for what.
    final heading = switch (header.title) {
      AddStepTitle.cards ||
      AddStepTitle.things => t("share.addstep.heading", params),
      AddStepTitle.blocked => t(
        rows.length > 1
            ? "share.blocked.heading_many"
            : rows.singleOrNull?.problem != null
            ? "share.blocked.heading_renew"
            : "share.blocked.heading_add",
        params,
      ),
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
      AddStepTitle.blocked => t(
        rows.length > 1
            ? "share.blocked.section_many"
            : rows.singleOrNull?.problem != null
            ? "share.blocked.section_renew"
            : "share.blocked.section_one",
      ),
    };
    final sentence = switch (header.title) {
      AddStepTitle.otherValue => t("share.addstep.other_lead", params),
      AddStepTitle.done => t("share.addstep.lead_done$sign", params),
      _ => null,
    };
    // Above the button, only when it cannot share: that nothing is shared.
    final blockedLine = blocked ? t("share.blocked.line$sign") : null;
    final names = next.names(plan).join(" + ");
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
    void openTrust() => pushRequestorTrustPage(
      context: context,
      requestor: session.requestor,
      logoHeroTag: requestorLogoHeroTag(session.requestor),
      onDontShare: widget.onClose,
      technicalDetails: technicalDetailsOf(session, const [], t),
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
              style: palette.paragraph.copyWith(
                height: 20 / 15,
                color: palette.secondaryText,
              ),
            ),
          ),
        KeyedSubtree(
          key: DisclosureKeys.next,
          // Nothing can be done here: closing is not the main action.
          child: next.kind == NextKind.close
              ? PillButton(
                  label: label,
                  style: PillStyle.neutral,
                  size: PillSize.large,
                  onPressed: go,
                )
              : PrimaryPillButton(
                  label: label,
                  shortLabel: shortLabel,
                  onPressed: go,
                ),
        ),
      ],
    );
    final top = PartyHero(
      headingBoxKey: _headerKey,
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
          name: addableFor(blockedSlot!)?.name ?? slotName(blockedSlot),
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
        DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: YiviCorners.cardRadius,
          ),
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
              style: palette.paragraph.copyWith(
                height: 21 / 15,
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
    if (layout.split) {
      return SessionScaffold(
        barTitle: PartyBarTitle(requestor: session.requestor),
        onDismiss: widget.onDismiss,
        wide: true,
        scrollsUnderBars: true,
        cornerClose: true,
        body: TrustWash(
          on: unknown,
          washKey: DisclosureKeys.trustWash,
          height: TrustWash.sidewaysHeight,
          fill: true,
          child: SidewaysLayout(
            panel: SessionPanel(
              key: DisclosureKeys.panel,
              top: top,
              action: FlowBar.slot(context, content: barContent, panel: true),
            ),
            content: SessionPanelContent(
              key: DisclosureKeys.addStep,
              scrollKey: DisclosureKeys.scrollView,
              children: content,
            ),
          ),
        ),
      );
    }

    return SessionScaffold(
      barTitle: PartyBarTitle(requestor: session.requestor),
      onDismiss: widget.onDismiss,
      scrollsUnderBars: true,
      bottomNavigationBar: FlowBar.slot(context, content: barContent),
      edgeColor: unknown ? palette.errorSurface : null,
      barTitleVisibility: _scrolledPast,
      body: TrustWash(
        on: unknown,
        washKey: DisclosureKeys.trustWash,
        fill: true,
        child: Builder(
          builder: (context) {
            final insets = BarInsets.of(context);
            return NotificationListener<ScrollNotification>(
              onNotification: (_) {
                _checkHeader();
                return false;
              },
              child: FillScrollView(
                key: DisclosureKeys.addStep,
                scrollKey: DisclosureKeys.scrollView,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  YiviSpace.pageSide + insets.left,
                  PartyHero.top(insets),
                  YiviSpace.pageSide + insets.right,
                  YiviSpace.pageSide + insets.bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [top, const SizedBox(height: 18), ...content],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The cards of [row] to draw in its picture: its one card, or up to three
/// of the cards it offers, the first in front.
List<CredentialDescriptor> _picturedCards(AddStepRow row) => [
  for (final w in row.ways.take(3)) ?addableFor(w.todo.first),
];

/// Why a card cannot be added: it cannot be renewed, or Yivi cannot add it
/// (get it from its issuer first).
String _blockedReason(BuildContext context, AddStepRow row, String issuer) {
  final t = context.tr;
  return row.problem != null
      ? t("share.blocked.cant_renew", {
          "problem": problemWord(context, row.problem!),
          "issuer": issuer,
        })
      : issuer.isEmpty
      ? t("share.blocked.cant_add_unknown")
      : t("share.blocked.cant_add", {"issuer": issuer});
}

/// What a row of the add step says: its title (the card names), the line
/// under it and its tone, and the blue tags of what is asked.
class _Words {
  final String title;
  final String? sub;
  final _Tone tone;
  final List<String> asked;

  const _Words(this.title, this.sub, this.tone, this.asked);
}

_Words _wordsOf(BuildContext context, DisclosurePlan plan, AddStepRow row) {
  final t = context.tr;
  final choice = plan.choices[row.choice];
  String orList(List<String> xs) => joinOr(context, xs);
  String name(DisclosureSlot s) => addableFor(s)?.name ?? slotName(s);

  final String title;
  String? sub;
  var tone = _Tone.plain;
  final asked = <String>[];
  switch (row.state) {
    case AddRowState.done:
      final option = choice.options[row.doneOption!];
      title = [for (final s in option.slots) slotName(s)].join(" + ");
      sub = t("share.addstep.added");
      tone = _Tone.ok;
    case AddRowState.blocked:
      final slot = row.blockedSlot;
      final d = slot == null ? null : addableFor(slot);
      title = slot == null ? "" : name(slot);
      final issuer = d?.issuer.name ?? "";
      // Under the name, what to do: the block under the rows says to open
      // the request again.
      sub = row.problem != null || issuer.isEmpty
          ? _blockedReason(context, row, issuer)
          : t("share.blocked.get_first", {"issuer": issuer});
    case AddRowState.oneWay:
      final way = row.ways.single;
      final option = choice.options[way.option];
      title = [for (final s in option.slots) name(s)].join(" + ");
      if (row.otherValue case final o?) {
        sub = t("share.addstep.in_app", {
          "name": o.have.effectiveDisplayName,
          "value": localizedAttributeText(context, o.have.value) ?? "",
        });
        tone = _Tone.bad;
        asked.add(askedText(context, o.asked));
      } else if (row.problem case final p?) {
        sub = t("share.problem.add_again", {
          "problem": problemWord(context, p),
        });
        tone = _Tone.bad;
      } else if (row.together case (final have, final total)) {
        sub = t("share.addstep.together", {"have": "$have", "total": "$total"});
      } else {
        sub = addableFor(way.todo.first)?.issuer.name;
      }
    case AddRowState.severalCards:
      title = orList([for (final w in row.ways) name(w.todo.first)]);
      if (row.problemWay case final w?) {
        sub = t("share.problem.one_of_bad", {
          "name": name(w.todo.first),
          "problem": inSentenceOf(context, problemWord(context, w.problem!)),
        });
        tone = _Tone.bad;
      } else if (row.otherValue case final o?) {
        sub = t("share.addstep.in_app", {
          "name": o.have.effectiveDisplayName,
          "value": localizedAttributeText(context, o.have.value) ?? "",
        });
        tone = _Tone.bad;
        asked.add(askedText(context, o.asked));
      } else {
        sub = t("share.addstep.one_enough");
      }
    case AddRowState.severalThings:
      title = t("share.addstep.ways", {
        "count": countWord(context, row.ways.length),
      });
      sub = [
        for (final w in row.ways)
          [for (final s in choice.options[w.option].slots) name(s)].join(" + "),
      ].join(" · ");
  }
  if (row.otherValue == null) {
    for (final a in row.asked) {
      asked.add(askedText(context, a));
    }
  }
  return _Words(title, sub, tone, [
    for (final a in asked)
      if (a.isNotEmpty) a,
  ]);
}

/// The style of the line under a card's name.
TextStyle _subStyle(YiviPalette palette, _Tone tone, double size) => palette
    .body(size, weight: tone == _Tone.plain ? FontWeight.w400 : FontWeight.w600)
    .copyWith(
      color: switch (tone) {
        _Tone.plain => palette.secondaryText,
        _Tone.ok => palette.successTextInk,
        _Tone.bad => palette.errorText,
      },
    );

/// One row of the add step.
class _AddRow extends StatelessWidget {
  final DisclosurePlan plan;
  final AddStepRow row;
  final bool line;
  final GlobalKey landingKey;
  final CardSpots spots;
  final Set<String> drawn;
  final VoidCallback? onTap;

  const _AddRow({
    super.key,
    required this.plan,
    required this.row,
    required this.line,
    required this.landingKey,
    required this.spots,
    required this.drawn,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final choice = plan.choices[row.choice];
    final words = _wordsOf(context, plan, row);

    // The pictures per state.
    final List<Widget> arts;
    switch (row.state) {
      case AddRowState.done:
        final option = choice.options[row.doneOption!];
        arts = [
          for (final s in option.slots)
            if (s.candidates.firstWhereOrNull(usable) case final c?)
              _OwnedArt(card: c, spot: spots.firstOf("add", c.hash, drawn)),
        ];
      case AddRowState.blocked:
        final slot = row.blockedSlot;
        final d = slot == null ? null : addableFor(slot);
        arts = [
          if (d != null)
            _Greyed(
              child: CredentialTypeThumbnail(
                descriptor: d,
                width: CardTile.miniWidth,
              ),
            ),
        ];
      case AddRowState.oneWay:
        final way = row.ways.single;
        final option = choice.options[way.option];
        arts = [
          for (final s in option.slots)
            if (way.todo.contains(s))
              if (addableFor(s) case final d?)
                _TypeArt(descriptor: d)
              else
                _Blank()
            else if (s.candidates.firstWhereOrNull(usable) case final c?)
              _OwnedArt(card: c, spot: spots.firstOf("add", c.hash, drawn)),
        ];
      case AddRowState.severalCards || AddRowState.severalThings:
        arts = [
          for (final w in row.ways.take(3))
            if (addableFor(w.todo.first) case final d?) _TypeArt(descriptor: d),
        ];
    }

    final sub = words.sub;
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 78),
      child: Container(
        decoration: line
            ? BoxDecoration(
                border: Border(top: BorderSide(color: palette.divider)),
              )
            : null,
        padding: const EdgeInsets.fromLTRB(YiviSpace.x16, 14, 14, 14),
        child: Row(
          spacing: 14,
          children: [
            _Fan(
              arts: arts,
              landingKey: landingKey,
              badge: row.state == AddRowState.blocked
                  ? _Badge.blocked
                  : row.todo
                  ? _Badge.plus
                  : null,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: YiviSpace.x2,
                children: [
                  Text(
                    words.title,
                    style: palette
                        .display(15, weight: FontWeight.w600)
                        .copyWith(height: 20 / 15, color: palette.text),
                  ),
                  if (sub != null && sub.isNotEmpty)
                    Text(
                      sub,
                      style: _subStyle(
                        palette,
                        words.tone,
                        13,
                      ).copyWith(height: 18 / 13),
                    ),
                  for (final a in words.asked) _AskedTagChip(text: a),
                ],
              ),
            ),
            if (row.state == AddRowState.done)
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: palette.successInk,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: palette.surface,
                ),
              )
            else if (row.todo)
              Icon(Icons.chevron_right_rounded, size: 22, color: palette.faint),
          ],
        ),
      ),
    );
    if (onTap == null) return content;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: content,
      ),
    );
  }
}

enum _Tone { plain, ok, bad }

/// The one card to add, drawn in a white block: the card drawn empty (its
/// name, its labels and a dashed slot where each value will come), or with
/// a choice up to three of them fanned, the first upright in front; a plus
/// on the front card's corner; under it the card names and one line (the
/// issuer, or "Kies er één om toe te voegen."). The whole block is one
/// button, named by the card names, and does what the row did. An added
/// card lands on the front card ([landingKey]).
class _AddPicture extends StatelessWidget {
  final List<CredentialDescriptor> cards;
  final _Words words;
  final GlobalKey landingKey;
  final VoidCallback onTap;

  const _AddPicture({
    super.key,
    required this.cards,
    required this.words,
    required this.landingKey,
    required this.onTap,
  });

  /// Where each card of the fan lies in its 256 by 160 box, and its turn
  /// (degrees): the first in front, the second at the left, the third at
  /// the right.
  static const _fan = [
    (Offset(52, 22), 0.0),
    (Offset(4, 40), -12.0),
    (Offset(100, 40), 12.0),
  ];

  /// The width of the one card, and of each card of a fan.
  static const _single = 190.0, _fanned = 152.0;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final fanned = cards.length > 1;
    final width = fanned ? _fanned : _single;
    Widget card(CredentialDescriptor d, {required bool front}) => DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: CredentialCardArt.radiusFor(width),
        boxShadow: [
          front
              ? const BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                )
              : const BoxShadow(
                  color: Color(0x29000000),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
        ],
      ),
      child: CredentialTypeCard(descriptor: d, width: width),
    );
    final front = FlightSpot(
      flightKey: landingKey,
      child: card(cards.first, front: true),
    );
    const plus = AddPlusBadge();
    final Widget picture;
    if (!fanned) {
      picture = SizedBox(
        width: _single,
        height: CredentialTypeThumbnail.heightOf(_single),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            front,
            const Positioned(
              right: -AddPlusBadge.overhang,
              bottom: -AddPlusBadge.overhang,
              child: plus,
            ),
          ],
        ),
      );
    } else {
      final shown = cards.take(3).toList();
      picture = SizedBox(
        width: 256,
        height: 160,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = shown.length - 1; i > 0; i--)
              Positioned(
                left: _fan[i].$1.dx,
                top: _fan[i].$1.dy,
                child: Transform.rotate(
                  angle: _fan[i].$2 * 3.14159265 / 180,
                  child: card(shown[i], front: false),
                ),
              ),
            Positioned(left: _fan[0].$1.dx, top: _fan[0].$1.dy, child: front),
            const Positioned(left: 190, top: 104, child: plus),
          ],
        ),
      );
    }

    final sub = words.sub;
    return Semantics(
      button: true,
      label: words.title,
      excludeSemantics: true,
      child: PressScale(
        scale: PressScale.card,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: _WhiteBlock(
            padding: const EdgeInsets.fromLTRB(
              YiviSpace.x16,
              26,
              YiviSpace.x16,
              22,
            ),
            children: [
              Center(
                child: KeyedSubtree(
                  key: DisclosureKeys.addPicture,
                  child: picture,
                ),
              ),
              SizedBox(height: fanned ? 26 : 14),
              _Caption(words.title),
              if (sub != null && sub.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    YiviSpace.x12,
                    YiviSpace.x2,
                    YiviSpace.x12,
                    0,
                  ),
                  child: Text(
                    sub,
                    textAlign: TextAlign.center,
                    style: _subStyle(
                      palette,
                      words.tone,
                      13.5,
                    ).copyWith(height: 19 / 13.5),
                  ),
                ),
              for (final a in words.asked)
                Center(child: _AskedTagChip(text: a)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A required card that Yivi cannot add or renew, alone: drawn empty and
/// greyed with a "not possible" badge, its name and issuer under it, then
/// a hairline and why, with what to do ([reason]). Cannot be tapped.
class _BlockedPicture extends StatelessWidget {
  final CredentialDescriptor card;
  final String name;
  final String reason;

  const _BlockedPicture({
    super.key,
    required this.card,
    required this.name,
    required this.reason,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final issuer = card.issuer.name;
    return _WhiteBlock(
      padding: const EdgeInsets.fromLTRB(YiviSpace.x16, 26, YiviSpace.x16, 20),
      children: [
        Center(
          child: SizedBox(
            key: DisclosureKeys.addPicture,
            width: _AddPicture._single,
            height: CredentialTypeThumbnail.heightOf(_AddPicture._single),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                _Greyed(
                  child: CredentialTypeCard(
                    descriptor: card,
                    width: _AddPicture._single,
                  ),
                ),
                const Positioned(
                  right: -12,
                  bottom: -12,
                  child: _BlockedBadge(size: 36),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        _Caption(name),
        if (issuer.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              YiviSpace.x12,
              YiviSpace.x2,
              YiviSpace.x12,
              0,
            ),
            child: Text(
              issuer,
              textAlign: TextAlign.center,
              style: palette
                  .body(13.5)
                  .copyWith(height: 19 / 13.5, color: palette.secondaryText),
            ),
          ),
        Container(
          margin: const EdgeInsets.only(top: YiviSpace.x16),
          padding: const EdgeInsets.fromLTRB(YiviSpace.x8, 14, YiviSpace.x8, 0),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: palette.divider)),
          ),
          child: BalancedText(
            reason,
            style: palette.paragraph.copyWith(
              height: 21 / 15,
              color: palette.text,
            ),
          ),
        ),
      ],
    );
  }
}

/// The card names under a picture: centred, 15/20, semibold.
class _Caption extends StatelessWidget {
  final String text;
  const _Caption(this.text);

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x12),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: palette
            .display(15, weight: FontWeight.w600)
            .copyWith(height: 20 / 15, color: palette.text),
      ),
    );
  }
}

/// The white block the picture is drawn in, as wide as the rows' block.
class _WhiteBlock extends StatelessWidget {
  final EdgeInsets padding;
  final List<Widget> children;

  const _WhiteBlock({required this.padding, required this.children});

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: YiviPalette.of(context).surface,
      borderRadius: YiviCorners.cardRadius,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

/// "Not possible": a grey disc with a white ring and a barred circle, on a
/// card that cannot be added.
class _BlockedBadge extends StatelessWidget {
  final double size;
  const _BlockedBadge({required this.size});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.secondaryText,
        shape: BoxShape.circle,
        border: Border.all(color: palette.surface, width: 2),
      ),
      child: Icon(
        Icons.block_rounded,
        size: size * 0.55,
        color: palette.surface,
      ),
    );
  }
}

/// A card that cannot be added: three quarters desaturated, at 70%.
class _Greyed extends StatelessWidget {
  final Widget child;
  const _Greyed({required this.child});

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: 0.7,
    child: ColorFiltered(
      colorFilter: const ColorFilter.matrix(<double>[
        0.40945, 0.5364, 0.05415, 0, 0, //
        0.15945, 0.7864, 0.05415, 0, 0, //
        0.15945, 0.5364, 0.30415, 0, 0, //
        0, 0, 0, 1, 0,
      ]),
      child: child,
    ),
  );
}

/// The blue tag of what is asked of a value.
class _AskedTagChip extends StatelessWidget {
  final String text;
  const _AskedTagChip({required this.text});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Container(
      key: const Key("add_step_asked"),
      margin: const EdgeInsets.only(top: YiviSpace.x4),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: palette.infoSurface,
        borderRadius: YiviCorners.chipRadius,
      ),
      child: Text(
        text,
        style: palette
            .body(12.5, weight: FontWeight.w600)
            .copyWith(height: 18 / 12.5, color: palette.link),
      ),
    );
  }
}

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

/// A card to add: its type's picture, drawn empty, solid.
class _TypeArt extends StatelessWidget {
  final CredentialDescriptor descriptor;
  const _TypeArt({required this.descriptor});

  @override
  Widget build(BuildContext context) => CredentialTypeThumbnail(
    descriptor: descriptor,
    width: CardTile.miniWidth,
  );
}

/// A card in the app: its picture, solid.
class _OwnedArt extends ConsumerWidget {
  final SelectableCredentialInstance card;
  final GlobalKey? spot;
  const _OwnedArt({required this.card, required this.spot});

  @override
  Widget build(BuildContext context, WidgetRef ref) => FlightSpot.maybe(
    spot,
    CredentialCardArt(
      credential: sharedCardFor(card, ref.watch(walletCardsProvider)),
      width: CardTile.miniWidth,
    ),
  );
}

class _Blank extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: CardTile.miniWidth, height: 37);
}

/// The badge on a row's pictures: a plus (to add), or "not possible".
enum _Badge { plus, blocked }

/// Up to three pictures, fanned, with a [badge] on the corner. The first
/// is the place an added card lands ([landingKey]): the card itself, at its
/// own size, not the fan's box around it.
class _Fan extends StatelessWidget {
  final List<Widget> arts;
  final GlobalKey landingKey;
  final _Badge? badge;
  const _Fan({
    required this.arts,
    required this.landingKey,
    required this.badge,
  });

  static const _turns = [
    [0.0],
    [-7.0, 7.0],
    [-7.0, 0.0, 7.0],
  ];

  @override
  Widget build(BuildContext context) {
    final shown = arts.take(3).toList();
    final turns = shown.isEmpty ? const <double>[] : _turns[shown.length - 1];
    return SizedBox(
      width: 66,
      height: 46,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (i, art) in shown.indexed)
            Positioned(
              left: i * 4.0,
              top: 4 + i.toDouble(),
              child: Transform.rotate(
                angle: turns[i] * 3.14159265 / 180,
                child: i == 0
                    ? FlightSpot(flightKey: landingKey, child: art)
                    : art,
              ),
            ),
          // Nothing to draw yet: the place is the fan's first card's.
          if (shown.isEmpty)
            Positioned(
              left: 0,
              top: 4,
              child: FlightSpot(flightKey: landingKey, child: _Blank()),
            ),
          if (badge == _Badge.plus)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 22,
                height: 22,
                decoration: const BoxDecoration(
                  color: AddPlusBadge.disc,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.add_rounded,
                  size: 16,
                  color: AddPlusBadge.plus,
                ),
              ),
            )
          else if (badge == _Badge.blocked)
            const Positioned(
              right: -2,
              bottom: -2,
              child: _BlockedBadge(size: 22),
            ),
        ],
      ),
    );
  }
}

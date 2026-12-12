import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/credential_store.dart";
import "../../../models/session_state.dart";
import "../../../providers/session_state_provider.dart";
import "../../../providers/session_user_choices_provider.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/credential_card/credential_type_thumbnail.dart";
import "../../../widgets/flight/flight.dart";
import "../../../widgets/sheet/sheet.dart";
import "../../../widgets/sheet/sheet_actions.dart";
import "../../../widgets/sheet/sheet_heading.dart";
import "../../../widgets/surfaces/inset_group.dart";
import "../../../widgets/surfaces/list_row.dart";
import "../../add_data/add_data_details_content.dart";
import "../issue_flow/issue_flow_controller.dart";
import "../issue_flow/issue_sheet.dart";
import "../models/disclosure_plan_view.dart";
import "../models/issuance_view_model.dart";
import "disclosure_keys.dart";
import "disclosure_words.dart";

/// Adds cards for choice [choice] of request [sessionId] in one sheet (2.5.3,
/// 2.5.4): straight on [way] when there is one way, else first "Kies wat je
/// toevoegt" with [ways]. A way of several cards adds them one after the
/// other ("kaartje 1 van 2"). The added card flies to [landing] (or where
/// [landingOf] says) as the sheet goes. [onAdded]: a card was added; the
/// sheet closes after it. [onLanding]: the added card is about to fly to its
/// place, so the page it lands on can come into view now (a page over it
/// goes), not only once the sheet is gone.
Future<void> showAddSheet({
  required BuildContext context,
  required int sessionId,
  required int choice,
  required List<AddWay> ways,
  AddWay? way,
  GlobalKey? landing,
  AddedLanding? Function(Credential card)? landingOf,
  GlobalKey? liftFrom,
  VoidCallback? onAdded,
  VoidCallback? onLanding,
}) => showSheet<void>(
  context: context,
  motion: way != null ? SheetMotion.issue : SheetMotion.share,
  builder: (_) => AddSheet(
    key: const Key("add_sheet"),
    sessionId: sessionId,
    choice: choice,
    ways: ways,
    way: way,
    landing: landing,
    landingOf: landingOf,
    liftFrom: liftFrom,
    onAdded: onAdded,
    onLanding: onLanding,
  ),
);

/// Where an added card lands: the places hidden until it does ([keys]: the
/// one it lands on is not always known yet), and where it is ([to]).
typedef AddedLanding = ({List<GlobalKey> keys, FlightTarget to});

class AddSheet extends ConsumerStatefulWidget {
  final int sessionId;
  final int choice;
  final List<AddWay> ways;
  final AddWay? way;
  final GlobalKey? landing;

  /// Instead of [landing]: where the added card lands, found once it is
  /// added (its place on a page that drew it only then).
  final AddedLanding? Function(Credential card)? landingOf;

  /// A card was added (also one with another value than asked).
  final VoidCallback? onAdded;

  /// See [showAddSheet].
  final VoidCallback? onLanding;

  /// The picture the sheet opened from (a row of the add step): it rises
  /// into the first page's picture.
  final GlobalKey? liftFrom;

  const AddSheet({
    super.key,
    required this.sessionId,
    required this.choice,
    required this.ways,
    this.way,
    this.landing,
    this.liftFrom,
    this.landingOf,
    this.onAdded,
    this.onLanding,
  });

  @override
  ConsumerState<AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends ConsumerState<AddSheet> {
  late final _config = IssueFlowConfig(
    requestId: widget.sessionId,
    start: widget.way == null ? null : _descriptors(widget.way!).firstOrNull,
  );
  final _keys = IssueSheetKeys();
  final _title = GlobalKey(debugLabel: "add_picker_title");

  List<AddWay> get _ways => widget.ways;

  /// The cards of the way being added, in order.
  late List<CredentialDescriptor> _queue = widget.way == null
      ? const []
      : _descriptors(widget.way!);

  IssueFlowController get _flow =>
      ref.read(issueFlowProvider(_config).notifier);

  SessionState? get _request =>
      ref.read(sessionStateProvider(widget.sessionId)).value;

  String get _requestor => _request?.requestor.name ?? "";

  bool get _signing => _request?.type == SessionType.signature;

  static List<CredentialDescriptor> _descriptors(AddWay way) => [
    for (final s in way.todo) ?addableFor(s),
  ];

  @override
  void initState() {
    super.initState();
    final from = widget.liftFrom;
    final d = _queue.firstOrNull;
    if (from != null && d != null) _rise(from, d);
  }

  /// A way picked: its first card's details slide in, as any next page;
  /// no picture flies there from the row.
  void _pick(AddWay way) {
    setState(() => _queue = _descriptors(way));
    if (_queue.isEmpty) return;
    _flow.open(_queue.first);
  }

  /// How long the picture takes to rise into the card of the details.
  static const _riseDuration = Duration(milliseconds: 620);

  /// How long the sheet stays when a card is carried out of it: about as
  /// long as the card takes to be picked up (the first fifth of
  /// [Flight.carryLong]), so it leaves the sheet before the sheet goes.
  static const _sheetStays = Duration(milliseconds: 180);

  /// The picture at [from] rises into the card at the top of the details
  /// of [d] as its page comes in (2.8).
  void _rise(GlobalKey from, CredentialDescriptor d) {
    final hero = _keys.heroOf(d.credentialId);
    Flight.hide([hero]);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final flew = Flight.start(
        context,
        from: from,
        to: Flight.boxOf(hero),
        keys: FlightKey.carry(startOpacity: 0.6),
        duration: _riseDuration,
        lift: Flight.liftCarried,
        shadow: Flight.shadowCarried,
        // It lands as the card at the top of the details: the same card,
        // with its labels and empty slots, at the width it has there.
        radius: CredentialCardArt.radiusFor(AddDataDetailsContent.heroWidth),
        hide: [hero],
        copy: (context, frame) =>
            CredentialTypeCard(descriptor: d, width: frame.size.width),
        onLanded: () => Flight.show([hero]),
      );
      if (!flew) Flight.show([hero]);
    });
  }

  /// After [added], the card of the way still to add.
  CredentialDescriptor? _nextOf(List<Credential> added) {
    final ids = {for (final c in added) c.credentialId};
    final at = _queue.indexWhere((d) => ids.contains(d.credentialId));
    return at >= 0 && at + 1 < _queue.length ? _queue[at + 1] : null;
  }

  /// Where [d] stands in the way being added, when it has several cards.
  CardOfSet? _cardOfSet(CredentialDescriptor d) {
    final n = _queue.indexWhere((q) => q.credentialId == d.credentialId);
    return _queue.length > 1 && n >= 0
        ? (n: n + 1, total: _queue.length)
        : null;
  }

  void _beforeAdd(CredentialDescriptor d) {
    final plan = _request?.disclosurePlan;
    if (plan == null || widget.choice >= plan.choices.length) return;
    if (plan.choices[widget.choice].optional) {
      ref
          .read(disclosureSelectionProvider(widget.sessionId).notifier)
          .share(widget.choice, on: true);
    }
  }

  SheetAction _successAction(List<Credential> cards) {
    final next = _nextOf(cards);
    if (next != null) {
      return SheetAction(
        key: const Key("sheet_together_next"),
        label: context.tr("share.sheet.together_add_next", {
          "next": inSentenceAt(context, next.name),
        }),
        onTap: () => setState(() {
          _flow
            ..reset()
            ..open(next);
        }),
      );
    }
    // Back to the request, named after who asks.
    return SheetAction(
      key: const Key("sheet_back_to_request"),
      label: context.tr("issuance.success_feedback.back_to", {
        "requestor": _requestor,
      }),
      // A name too long for one line: without it.
      shortLabel: context.tr("issuance.success_feedback.back_to_request"),
      onTap: _finish,
    );
  }

  String _successText(List<Credential> cards) {
    final next = _nextOf(cards);
    final params = {
      "name": cards.firstOrNull?.name ?? "",
      "count": "${cards.length}",
      "requestor": _requestor,
    };
    if (next != null) {
      return context.tr("share.sheet.together_added", {
        ...params,
        "next": inSentenceAt(context, next.name),
      });
    }
    final count = _queue.length > 1 ? _queue.length : cards.length;
    return context.tr(
      "share.sheet.added_${count > 1 ? "many" : "one"}${_signing ? "_sign" : ""}",
      {...params, "count": "$count"},
    );
  }

  /// A card added with another value than is asked: the sheet closes at
  /// once and the add step shows what is in the app (2.1).
  bool _onSucceeded(List<Credential> cards) {
    widget.onAdded?.call();
    final missing = missingDescriptors(_request?.disclosurePlan);
    if (issuanceMismatches(cards, missing).isEmpty) return false;
    closeIssueSheet(context, ref, _config);
    return true;
  }

  /// "Verder met delen": the new card flies to its row as the sheet goes.
  Future<void> _finish() async {
    final cards = ref.read(issueFlowProvider(_config)).added ?? const [];
    final card = cards.lastOrNull;
    if (card != null) widget.onLanding?.call();
    final key = widget.landing;
    final landing = card == null
        ? null
        : widget.landingOf?.call(card) ??
              (key == null ? null : (keys: [key], to: Flight.boxOf(key)));
    if (card != null && landing != null) {
      final from = _keys.added(cards)[cards.length - 1];
      final flew = Flight.start(
        context,
        from: from,
        to: landing.to,
        keys: Flight.carryKeys(startTurn: -0.035),
        duration: Flight.carryLong,
        lift: Flight.liftCarried,
        shadow: Flight.shadowCarried,
        radius: Flight.carriedRadius,
        // The card it is carried from too: it goes with its copy, not
        // also down with the sheet.
        hide: [...landing.keys, from],
        // Onto the page under the sheet: under its bars, as its content.
        clip: (overlay) {
          for (final key in landing.keys) {
            if (Flight.contentOf(key)(overlay) case final box?) return box;
          }
          return null;
        },
        copyKey: const Key("sheet_flight_card"),
        copy: (context, frame) =>
            CredentialCardArt(credential: card, width: frame.size.width),
      );
      if (flew && mounted) {
        Sheet.of(context).delayClose(_sheetStays);
      }
    }
    if (mounted) closeIssueSheet(context, ref, _config);
  }

  @override
  Widget build(BuildContext context) {
    final flow = ref.watch(issueFlowProvider(_config));
    final session = ref.watch(sessionStateProvider(widget.sessionId)).value;
    if (session == null) return const SizedBox.shrink();
    return IssueSheet(
      config: _config,
      keys: _keys,
      host: IssueSheetHost(
        request: session,
        cardOfSet: _cardOfSet,
        stopText: () =>
            context.tr("share.sheet.stop_text", {"requestor": _requestor}),
        beforeAdd: _beforeAdd,
        successAction: _successAction,
        successLink: (cards) => _nextOf(cards) == null
            ? null
            : (
                key: const Key("sheet_together_later"),
                label: context.tr("share.sheet.later"),
                onTap: () => closeIssueSheet(context, ref, _config),
              ),
        successText: _successText,
        onSucceeded: _onSucceeded,
        hasOtherChoices: _ways.length > 1,
      ),
      rootKey: "pick",
      root: flow.direct && flow.adding != null
          ? const SizedBox.shrink()
          : _picker(session),
    );
  }

  Widget _picker(SessionState session) {
    final t = context.tr;
    final plan = session.disclosurePlan;
    final choice = plan != null && widget.choice < plan.choices.length
        ? plan.choices[widget.choice]
        : null;
    final title = t("share.addpicker.title");
    return SheetPage.scroll(
      title: SheetTitle(title, reveal: SheetTitleReveal.under(_title)),
      // As high as its rows when it opens the sheet.
      fit: true,
      // The rows from edge to edge, as the add data sheet's list.
      padding: const EdgeInsets.only(bottom: YiviSpace.x24),
      child: Column(
        key: DisclosureKeys.addPicker,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
            child: SheetHeading(
              title: title,
              titleKey: _title,
              lead: t("share.sheet.subtitle_one", {"requestor": _requestor}),
            ),
          ),
          const SizedBox(height: YiviSpace.x16),
          InsetGroup(
            fullWidth: true,
            dividerIndent: _WayRow.dividerIndent,
            children: [
              for (final way in _ways)
                KeyedSubtree(
                  // For tests: the types this way adds, and the option
                  // (two ways can add the same type).
                  key: Key(
                    "sheet_add_${[for (final d in _descriptors(way)) d.credentialId].join("+")}#${way.option}",
                  ),
                  child: _WayRow(
                    key: DisclosureKeys.addPickerRow(way.option),
                    way: way,
                    names: [
                      for (final s
                          in choice?.options[way.option].slots ?? way.todo)
                        if (way.todo.contains(s))
                          addableFor(s)?.name ?? slotName(s),
                    ],
                    onTap: () => _pick(way),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One way in "Kies wat je toevoegt", as a row of the add data sheet's list
/// ([AddDataRow]): the card it still needs in full colour (several fanned,
/// the first in front), their names, who gives them, and a chevron.
class _WayRow extends StatelessWidget {
  final AddWay way;
  final List<String> names;
  final VoidCallback onTap;

  const _WayRow({
    super.key,
    required this.way,
    required this.names,
    required this.onTap,
  });

  /// Where a divider between rows starts: past the card, as in the add
  /// data sheet.
  static const dividerIndent =
      ListRow.side + CredentialTypeThumbnail.defaultWidth + ListRow.gap;

  /// How far each card behind the first one peeks out, right and up.
  static const _peek = Offset(4, -3);

  @override
  Widget build(BuildContext context) {
    final t = context.tr;
    final todo = [for (final s in way.todo) ?addableFor(s)];
    final issuers = {for (final d in todo) d.issuer.name}.join(", ");
    final sub = way.owned.isNotEmpty
        ? t("share.addpicker.with_owned", {
            "names": joinAnd(context, [for (final s in way.owned) slotName(s)]),
          })
        : todo.length > 1
        ? t("share.addpicker.cards", {
            "count": countWord(context, todo.length),
            "issuers": issuers,
          })
        : issuers;
    final fan = todo.take(3).toList();
    // The fan fits where one card goes, so the rows line up.
    final width =
        CredentialTypeThumbnail.defaultWidth - _peek.dx * (fan.length - 1);
    return ListRow(
      leading: SizedBox(
        width: CredentialTypeThumbnail.defaultWidth,
        height: CredentialTypeThumbnail.heightOf(
          CredentialTypeThumbnail.defaultWidth,
        ),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.centerLeft,
          children: [
            for (final (i, d) in fan.indexed.toList().reversed)
              Transform.translate(
                offset: _peek * i.toDouble(),
                child: CredentialTypeThumbnail(descriptor: d, width: width),
              ),
          ],
        ),
      ),
      title: names.join(" + "),
      titleWeight: FontWeight.w600,
      subtitle: sub.isEmpty ? null : sub,
      subtitleMaxLines: 2,
      onTap: onTap,
    );
  }
}

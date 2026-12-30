import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/credential_store.dart";
import "../../../models/session_state.dart";
import "../../../providers/issuance_launcher.dart";
import "../../../routing/navigation.dart";
import "../../../util/after_frame.dart";
import "../../../util/i18n.dart";
import "../../../widgets/feedback/dialog.dart";
import "../../../widgets/sheet/sheet.dart";
import "../../../widgets/sheet/sheet_actions.dart";
import "../../embedded_issuance_flows/documents/document_flow.dart";
import "../../embedded_issuance_flows/widgets/contact_sheet_step.dart";
import "../../error/session_error_screen.dart";
import "../../error/tx_code_lockout_screen.dart";
import "../../need_help/support_party.dart";
import "../disclosure/disclosure_words.dart";
import "../models/issuance_view_model.dart";
import "../models/session_view.dart";
import "issue_flow_controller.dart";
import "issue_flow_pages.dart";

/// Sends the user to the issuer of a credential type: its website, or the
/// app's own flow for the types Yivi issues itself (e-mail, phone,
/// documents). A provider, so tests can see where the sheet sends the user.
final issuerOpenerProvider =
    Provider<Future<void> Function(CredentialDescriptor descriptor)>(
      (ref) =>
          (d) => ref
              .read(issuanceLauncherProvider)
              .open(d.credentialId, d.issueURL),
    );

/// Where a card stands in a way of several cards a request only accepts
/// together: card [n] of [total].
typedef CardOfSet = ({int n, int total});

/// "Kaartje 1 van 2".
String cardOfSetText(BuildContext context, CardOfSet set) => context.tr(
  "share.sheet.card_of_set",
  {"n": "${set.n}", "total": "${set.total}"},
);

/// A choice on "Success" besides its way on, as a link
/// ([IssueSheetHost.successLink]).
typedef IssueSuccessLink = ({String label, VoidCallback onTap, Key key});

/// "Success" that leads on (securing the app after a card): the added card
/// as one row at the top, then [title], [text] and why ([reasons]), with
/// [action] as the page's way on and [later] as the quiet one
/// ([IssueSheetHost.successOffer]).
typedef IssueSuccessOffer = ({
  String title,
  String text,
  List<(IconData, String)> reasons,
  SheetAction action,
  SheetAction later,
});

/// What differs per sheet that adds a card, and needs the sheet's context:
/// the Change sheet of a request adds a card for that request, Add data and
/// the lock screen's scanner add one on their own
/// ([IssueSheetHost.standalone]). Made in the sheet's build.
final class IssueSheetHost {
  /// The request the card is added for, or null when there is none.
  final SessionState? request;

  /// Where [CredentialDescriptor] d stands in a way of several cards the
  /// request only accepts together ("Kaartje 1 van 2"); null on its own.
  final CardOfSet? Function(CredentialDescriptor d)? cardOfSet;

  /// The text of "Stop adding {name}?".
  final String Function() stopText;

  /// Called on "Add", before the issuer is contacted.
  final void Function(CredentialDescriptor d)? beforeAdd;

  /// The way on from "Success" (in the bar, or at the bottom of a phone
  /// held upright), for the added cards.
  final SheetAction Function(List<Credential> cards) successAction;

  /// Another choice on "Success" ("Add more", "Later"), as a link under
  /// what is now in the app.
  final IssueSuccessLink? Function(List<Credential> cards)? successLink;

  /// The text under "Success", for the added cards.
  final String Function(List<Credential> cards) successText;

  /// Instead of the usual "Success": an offer to go on with, for the added
  /// cards; null for none.
  final IssueSuccessOffer? Function(List<Credential> cards)? successOffer;

  /// There is something else to choose than the card being added: the
  /// website step then offers "Choose something else".
  final bool hasOtherChoices;

  /// The issuance in the sheet succeeded. True: the host took over;
  /// "Success" is not shown.
  final bool Function(List<Credential> cards)? onSucceeded;

  /// A session taken without a type picked first ended without being
  /// added: declined, dismissed, or an error was closed.
  final VoidCallback? onSessionEnded;

  /// Where a session the sheet can't show is pushed full screen; the
  /// sheet's own context when null. The lock screen's scanner sheet lives
  /// where the router isn't.
  final BuildContext Function()? routeContext;

  const IssueSheetHost({
    this.cardOfSet,
    required this.stopText,
    required this.successAction,
    required this.successText,
    this.request,
    this.beforeAdd,
    this.successLink,
    this.successOffer,
    this.hasOtherChoices = false,
    this.onSucceeded,
    this.onSessionEnded,
    this.routeContext,
  });

  /// A sheet that adds a card on its own (Add data, the scanner over the
  /// lock screen): no request under it, and
  /// "Done" on "Success" calls [onDone].
  factory IssueSheetHost.standalone(
    BuildContext context, {
    required VoidCallback onDone,
    IssueSuccessLink? Function(List<Credential> cards)? successLink,
    IssueSuccessOffer? Function(List<Credential> cards)? successOffer,
    bool Function(List<Credential> cards)? onSucceeded,
    VoidCallback? onSessionEnded,
    BuildContext Function()? routeContext,
  }) => IssueSheetHost(
    stopText: () => context.tr("data.add.stop_text"),
    successText: (cards) => context.tr(
      cards.length > 1
          ? "issuance.success_feedback.added_many"
          : "issuance.success_feedback.added_one",
      {"name": cards.firstOrNull?.name ?? "", "count": "${cards.length}"},
    ),
    successAction: (cards) => SheetAction(
      key: const Key("sheet_done"),
      label: context.tr("ui.done"),
      onTap: onDone,
    ),
    successLink: successLink,
    successOffer: successOffer,
    onSucceeded: onSucceeded,
    onSessionEnded: onSessionEnded,
    routeContext: routeContext,
  );
}

/// The keys of a sheet's flow: where the pictures and headings of its
/// pages are, for the flights between them and the titles in the bar. The
/// sheet's state owns them.
class IssueSheetKeys {
  /// The hero tag of the issuer's logo on [page] ("details": the issuer
  /// card on the details; "issuance": on the question) and on the issuer's
  /// page opened from there: it flies between them as that page comes and
  /// goes. Each sheet's own, so it never flies to a page outside the sheet,
  /// and each page's own, so it does not fly between the details and the
  /// question.
  Object issuerLogo(String page) => ("issuer_logo", page, this);

  final _titles = <String, GlobalKey>{};

  /// The big heading of [page]: the bar's title shows once it has scrolled
  /// under the bar. [page] names the page and what it is about (the card,
  /// the session): two pages of one kind can be in the sheet at once.
  GlobalKey title(String page) =>
      _titles[page] ??= GlobalKey(debugLabel: "issue_title_$page");

  final _fans = <(int, int), List<GlobalKey>>{};
  final _fanned = <int>{};

  /// Where each of the [count] cards offered by [sessionId] is drawn in the
  /// offer's fan, to fly from into "Success".
  List<GlobalKey> fan(int sessionId, int count) =>
      _fans[(sessionId, count)] ??= [
        for (var i = 0; i < count; i++)
          GlobalKey(debugLabel: "sheet_fan_${sessionId}_$i"),
      ];

  final _issuerLogos = <int, GlobalKey>{};

  /// On the issuer's logo on the fan of [sessionId]'s offer: it flies from
  /// there to the PIN that confirms adding.
  GlobalKey offerLogo(int sessionId) => _issuerLogos[sessionId] ??= GlobalKey(
    debugLabel: "sheet_offer_logo_$sessionId",
  );

  /// Whether the offer of [sessionId] is shown for the first time: its
  /// cards fan out then, not again when its page comes back.
  bool firstFan(int sessionId) => _fanned.add(sessionId);

  List<Credential>? _addedFor;
  List<GlobalKey> _added = const [];

  /// Where each of the added [cards] is drawn on "Success", to fly from.
  List<GlobalKey> added(List<Credential>? cards) {
    if (cards != null && !identical(cards, _addedFor)) {
      _addedFor = cards;
      _added = [
        for (final (i, _) in cards.indexed)
          GlobalKey(debugLabel: "sheet_added_$i"),
      ];
    }
    return _added;
  }
}

/// Closes a sheet that adds a card ([config]) on the page it is on, from
/// the sheet's own state; what is left running ends once it has gone.
void closeIssueSheet(
  BuildContext context,
  WidgetRef ref,
  IssueFlowConfig config,
) {
  ref.read(issueFlowProvider(config).notifier).startClosing();
  Navigator.of(context).pop();
}

/// Adding a card inside a sheet, in three steps: 1 its details (as on the
/// add-data page), 2 proving it (Yivi's own e-mail, phone or document steps, or the issuer's website,
/// from which the user comes back to the sheet), and 3 the issuance itself
/// ("Do you want to add this data?", the PIN if irmago asks, then
/// "Success"). Once adding has started, closing the sheet asks first.
///
/// The sheet's own [root] page (under the key [rootKey]) comes first, then
/// the flow's pages ([issueFlowPages]). Opened on one card, the flow's
/// first page takes the root's place.
class IssueSheet extends StatelessWidget {
  final IssueFlowConfig config;
  final IssueSheetHost host;
  final IssueSheetKeys keys;
  final String rootKey;
  final Widget? root;

  const IssueSheet({
    super.key,
    required this.config,
    required this.host,
    required this.keys,
    required this.rootKey,
    required this.root,
  });

  @override
  Widget build(BuildContext context) => IssueFlowScope(
    config: config,
    host: host,
    keys: keys,
    builder: (context, flow) => flow._sheet(rootKey: rootKey, root: root),
  );
}

/// Adding a card in a sheet: follows the sheet's [IssueFlowController] and
/// does for it what needs the sheet's context. [builder] puts the flow's
/// pages ([issueFlowPages]) in the sheet; [IssueSheet] for most sheets.
class IssueFlowScope extends ConsumerStatefulWidget {
  final IssueFlowConfig config;
  final IssueSheetHost host;
  final IssueSheetKeys keys;
  final Widget Function(BuildContext context, IssueSheetFlow flow) builder;

  const IssueFlowScope({
    super.key,
    required this.config,
    required this.host,
    required this.keys,
    required this.builder,
  });

  @override
  ConsumerState<IssueFlowScope> createState() => IssueSheetFlow();
}

/// The flow of one sheet as its pages use it: where it is ([now]), and
/// what needs the sheet (asking before adding stops, pages over the sheet,
/// closing it).
class IssueSheetFlow extends ConsumerState<IssueFlowScope>
    implements IssueFlowHost {
  IssueFlowConfig get config => widget.config;
  IssueSheetHost get host => widget.host;
  IssueSheetKeys get keys => widget.keys;

  late final ProviderSubscription<IssueFlowState> _sub;

  /// The sheet's flow.
  late final IssueFlowController controller;

  /// Where the flow is now.
  IssueFlowState get now => _sub.read();

  @override
  void initState() {
    super.initState();
    _sub = ref.listenManual(issueFlowProvider(config), (_, _) {});
    controller = ref.read(issueFlowProvider(config).notifier)..bind(this);
    // On step 2 at once, without the details: its page is there already,
    // what it needs follows.
    if (config.start case final d? when config.skipDetails) {
      afterFrame(() {
        if (!mounted) return;
        host.beforeAdd?.call(d);
        if (!controller.prepare(d)) close();
      });
    }
  }

  @override
  void dispose() {
    controller.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(issueFlowProvider(config));
    return widget.builder(context, this);
  }

  // ---------- what the flow asks of the sheet ----------

  @override
  bool onSucceeded(List<Credential> cards) =>
      mounted && (host.onSucceeded?.call(cards) ?? false);

  @override
  void onSessionEnded() {
    if (mounted) host.onSessionEnded?.call();
  }

  @override
  Future<void> showOverSheet(SessionView view) async {
    if (!mounted) return;
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (context) => switch (view) {
          SessionFailed(:final error, :final state) => SessionErrorScreen(
            // The error as Go sent it (it may have none); else why the
            // state could not be shown.
            error: state?.status == SessionStatus.error ? state!.error : error,
            onTapClose: () => Navigator.of(context).pop(),
            organisation: SupportParty.resolve(state?.requestor, null),
          ),
          _ => TxCodeLockoutScreen(
            onTapClose: () => Navigator.of(context).pop(),
          ),
        },
      ),
    );
  }

  @override
  void handOver(int sessionId) {
    if (!mounted) return;
    (host.routeContext?.call() ?? context).pushSessionScreen(
      SessionRouteParams(
        sessionId: sessionId,
        hasUnderlyingSession: host.request != null,
      ),
    );
  }

  // ---------- the steps ----------

  /// The line that says how adding [d] goes (Yivi's own steps or the
  /// issuer's website), if it has one.
  String? howIntroOf(BuildContext context, CredentialDescriptor d) =>
      switch (issuePlanOf(d, embeddedFlowOf(d.credentialId)).howIntroKey) {
        final key? => context.tr(key),
        null => null,
      };

  /// "Add" on the details: Yivi's own e-mail, phone or document steps in the
  /// sheet, or the issuer's website with the sheet waiting for what comes
  /// back. Either way the issuance then shows in the sheet.
  void add(CredentialDescriptor d) {
    host.beforeAdd?.call(d);
    controller.add(d);
  }

  /// "Open website" on the website page: the sheet waits for what comes
  /// back from the issuer.
  Future<void> openWebsite(CredentialDescriptor d) async {
    controller.websiteOpened();
    await ref.read(issuerOpenerProvider)(d);
  }

  /// Back from the website page to the details. Once the website was
  /// opened, adding has started: it asks first, and stopping ends the wait.
  Future<void> leaveWebsite() async {
    if (now.websiteOpened) {
      final stop = await confirmStop(closing: false);
      // Stopped, adding has ended and the details show; not asked (nothing
      // was started), only the page goes.
      if (!stop || !mounted || now.stack.lastOrNull is! WebsiteStep) return;
    }
    controller.back();
  }

  /// "Choose something else" on the website step: adding stops (after
  /// asking, once the website was opened) and the sheet's root page shows.
  Future<void> chooseOther() async {
    if (now.websiteOpened && !await confirmStop(closing: false)) return;
    if (!mounted) return;
    controller.chooseOther();
  }

  /// Back from the details to the root page, leaving nothing behind. When
  /// the details are the sheet's first page, the sheet closes instead.
  void leave() {
    if (now.openedOnCard) {
      // Asked already where it had to be (or nothing was started yet).
      close();
      return;
    }
    controller.leave();
  }

  /// Closes the sheet on the page it is on; what is left running ends once
  /// it has gone.
  @override
  void close() => closeIssueSheet(context, ref, config);

  /// Adding has started ([IssueFlowState.started]): closing asks first.
  /// Without the details the sheet opens on the step that proves the card,
  /// and nothing has happened on it yet: not until a code was sent, the
  /// document's instruction was left, or the website was opened.
  bool _started({required bool watch}) {
    final s = now;
    if (!s.started || !s.skipDetails || s.hasSession || s.pinShown) {
      return s.started;
    }
    if (s.contact case final contact?) {
      return ContactSheetStep.atCode(ref, contact, watch: watch);
    }
    if (s.document case final type?) {
      final provider = documentFlowProvider(type);
      return (watch ? ref.watch(provider) : ref.read(provider)).stack.length >
          1;
    }
    return s.websiteOpened;
  }

  /// "Stop adding {name}?" before a started adding is left. When the sheet
  /// is [closing] it stays on its page while it goes, and the adding ends
  /// once it has gone.
  Future<bool> confirmStop({bool closing = true}) async {
    final d = now.adding;
    if (!_started(watch: false)) return true;
    final stop = await showConfirmDialog(
      context,
      cardKey: const Key("sheet_stop_dialog"),
      // Without a type picked first (a scanned QR) there is no name.
      titleKey: d == null ? "issuance.stop.title" : "share.sheet.stop_title",
      titleParams: d == null ? null : {"name": inSentenceOf(context, d.name)},
      messageKey: d == null ? "issuance.stop.text" : null,
      message: d == null ? null : host.stopText(),
      confirmKey: "share.sheet.stop_confirm",
      cancelKey: "share.sheet.keep_going",
      destructive: true,
      confirmButtonKey: const Key("sheet_stop_confirm"),
      cancelButtonKey: const Key("sheet_stop_keep"),
    );
    if (stop && closing) {
      controller.startClosing();
    } else if (stop) {
      controller.stopAdding();
    }
    return stop;
  }

  /// Back in the sheet: one step back, or from the details to the root page
  /// ([IssueFlowController.back]). An opened website asks first, and the
  /// details of a sheet opened on them close it.
  void back() {
    final s = now;
    switch (s.stack.lastOrNull) {
      case WebsiteStep(opened: true):
        leaveWebsite();
        return;
      case DetailsStep() when s.openedOnCard:
        leave();
        return;
      case _:
    }
    controller.back();
  }

  // ---------- the sheet ----------

  /// The pages while the sheet closes: it keeps those it had until it has
  /// gone, instead of going back to an earlier one on the way out.
  List<Widget>? _shownPages;

  Widget _sheet({required String rootKey, required Widget? root}) {
    // Popped, however (its close button, a drag, a tap outside, Done): the
    // sheet keeps its pages while it goes.
    final route = ModalRoute.of(context);
    if (route != null && !route.isActive && !controller.closing) {
      controller.startClosing();
    }
    final closing = controller.closing;
    final s = now;
    return SheetConfirmDismiss(
      ask: _started(watch: true),
      confirm: confirmStop,
      // On a phone held upright the close button stays at the top right on
      // every page of adding. Sideways the way on is in the bar, in the
      // close button's place, with the progress.
      child: SheetKeepsClose(
        child: SheetPages(
          onBack: back,
          pages: closing && _shownPages != null
              ? _shownPages!
              : _shownPages = [
                  if (root != null && (!s.openedOnCard || s.adding == null))
                    KeyedSubtree(key: ValueKey(rootKey), child: root),
                  ...issueFlowPages(this),
                ],
        ),
      ),
    );
  }
}

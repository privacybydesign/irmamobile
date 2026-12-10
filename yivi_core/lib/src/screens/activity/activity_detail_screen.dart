import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../models/log_entry.dart";
import "../../providers/wallet_cards_provider.dart";
import "../../theme/yivi_palette.dart";
import "../../util/adaptive_layout.dart";
import "../../util/after_frame.dart";
import "../../widgets/bars/app_bar.dart";
import "../../widgets/bars/compact_bar.dart";
import "../../widgets/layout/two_pane.dart";
import "../session/requestor/party_header.dart";
import "activity_entry.dart";
import "widgets/activity_detail_parts.dart";

class ActivityDetailsScreenArgs {
  final LogInfo logEntry;

  ActivityDetailsScreenArgs({required this.logEntry});
}

/// The details of one log entry, as an ordinary page: it slides in from
/// the side with a back button, and the back swipe closes it.
class ActivityDetailsScreen extends StatelessWidget {
  final LogInfo logEntry;

  ActivityDetailsScreen({required ActivityDetailsScreenArgs args})
    : logEntry = args.logEntry;

  @override
  Widget build(BuildContext context) => ActivityDetailPage(
    key: const Key("activity_detail_screen"),
    log: logEntry,
  );
}

/// A log entry's details on a page of their own (from the Activity tab, or
/// from a card's details). The hero header runs up under the bar, its band
/// coming in with the first scroll as on any page; as a large title on iOS,
/// once the party's name has gone under the bar the bar shows the party.
class ActivityDetailPage extends ConsumerStatefulWidget {
  final LogInfo log;
  final Widget leading;
  final List<Widget> actions;

  const ActivityDetailPage({
    super.key,
    required this.log,
    this.leading = const YiviBackButton(),
    this.actions = const [],
  });

  @override
  ConsumerState<ActivityDetailPage> createState() => _ActivityDetailPageState();
}

class _ActivityDetailPageState extends ConsumerState<ActivityDetailPage> {
  final _scroll = ScrollController();

  /// Whether the party's name has scrolled under the bar: the bar then
  /// shows the party.
  final _nameUnderBar = ValueNotifier(false);

  final _nameKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // Measured after the frame: during the scroll notification the name
    // still has the position of the previous frame.
    _scroll.addListener(() => afterFrame(_checkName));
  }

  void _checkName() {
    if (!mounted) return;
    final under = headerUnderBar(context, _nameKey);
    if (under != null) _nameUnderBar.value = under;
  }

  @override
  void dispose() {
    _scroll.dispose();
    _nameUnderBar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final padding = MediaQuery.paddingOf(context);
    final wallet = ref.watch(walletCardsProvider);
    final entry = ActivityEntry.fromLog(widget.log, wallet: wallet);
    // The name can move (rotation, text size): check again after this
    // layout.
    afterFrame(_checkName);

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: palette.background,
      appBar: YiviAppBar(
        // The party, as the share screen's bar shows it but with only its
        // name; without one in the log, what happened and when.
        title: switch (entry.party.trusted) {
          final party? => PartyBarTitle(requestor: party, showTrust: false),
          null => ActivityBarTitle(entry: entry),
        },
        titleVisibility: _nameUnderBar,
        leading: widget.leading,
        actions: widget.actions,
      ),
      body: ListView(
        controller: _scroll,
        // Short or long, it scrolls (and bounces), as any page.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: padding.bottom + 32),
        children: [
          ActivityDetailBody(
            entry: entry,
            top: padding.top + YiviAppBar.contentTop,
            nameKey: _nameKey,
          ),
        ],
      ),
    );
  }
}

/// The detail pane of the activity tab in the tablet layout: the same
/// content.
class ActivityDetailPane extends ConsumerWidget {
  final LogInfo logEntry;

  const ActivityDetailPane({super.key, required this.logEntry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletCardsProvider);
    final entry = ActivityEntry.fromLog(logEntry, wallet: wallet);
    final padding = paneContentPadding(context);
    return ListView(
      key: Key("activity_detail_pane_${entry.key}"),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(bottom: padding.bottom),
      children: [
        ActivityDetailBody(
          entry: entry,
          top: padding.top,
          maxWidth: 560,
          compactHeader: usePhoneLandscape(context),
        ),
      ],
    );
  }
}

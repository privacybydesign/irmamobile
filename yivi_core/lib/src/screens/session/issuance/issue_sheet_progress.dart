import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_space.dart";
import "../../../util/after_frame.dart";
import "../../../util/i18n.dart";
import "../../../widgets/feedback/progress_part.dart";
import "../../../widgets/sheet/sheet.dart";

/// Where a card stands in a way of several cards a request only accepts
/// together: card [n] of [total].
typedef CardOfSet = ({int n, int total});

/// Where adding a card stands, right above the way on of each of its pages:
/// a short part per step ([total]: the details, the steps that prove it,
/// adding it), filled up to [step], and "Step n of N". It sits in the
/// page's bottom ([SheetPage.bottom]), which stays put while the pages
/// change, so it does not jump; a page without a button keeps the button's
/// room.
///
/// In a sheet's pages every page's progress shows one step: the step of the
/// page that is coming on top. So as soon as a page is pushed or popped the
/// parts fill on or empty back (420 ms), on the bar that stays put.
class IssueSheetProgress extends StatefulWidget {
  /// The step on screen, from 1 to [total]. The ones up to it are filled.
  final int step;

  /// How many steps the flow has: 3 for a website, 4 for an e-mail address
  /// or phone number (the address and the code), 5 for a document (6 with a
  /// face check).
  final int total;

  const IssueSheetProgress({super.key, required this.step, required this.total})
    : assert(step >= 1 && step <= total);

  /// The progress at the last step, adding the card; none for an issuance
  /// without steps before it ([total] 0).
  static IssueSheetProgress? lastStep(int total) =>
      total == 0 ? null : IssueSheetProgress(step: total, total: total);

  @override
  State<IssueSheetProgress> createState() => _IssueSheetProgressState();
}

class _IssueSheetProgressState extends State<IssueSheetProgress> {
  /// The step the parts show, shared by the progress of every page of the
  /// sheet; or this one's own outside sheet pages.
  ValueNotifier<int>? _shown;
  ValueNotifier<int>? _own;
  ValueListenable<Object?>? _coming;
  Object? _pageKey;

  /// A part's width: narrower for a long flow (a document with a face
  /// check), so it fits a sheet's left column held sideways.
  double get _partWidth => widget.total > 4 ? 18 : 28;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final page = SheetPages.maybeOf(context);
    final memory = page?.memory;
    final coming = page?.coming;
    if (memory == null || coming == null) {
      // Starts empty, so the first part fills as it comes in.
      _shown ??= _own = ValueNotifier(widget.step - 1);
      _follow();
      return;
    }
    _shown =
        memory.putIfAbsent("issue_sheet_progress", () => ValueNotifier(0))
            as ValueNotifier<int>;
    _pageKey = page?.key;
    if (_coming != coming) {
      _coming?.removeListener(_follow);
      _coming = coming..addListener(_follow);
    }
    _follow();
  }

  @override
  void didUpdateWidget(IssueSheetProgress old) {
    super.didUpdateWidget(old);
    if (old.step != widget.step) _follow();
  }

  /// This page is (coming) on top: the parts show its step.
  void _follow() {
    final coming = _coming;
    if (coming != null && coming.value != _pageKey) return;
    final shown = _shown!;
    if (shown.value == widget.step) return;
    // After this frame: not while the pages build.
    afterFrame(() {
      shown.value = widget.step;
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  void dispose() {
    _coming?.removeListener(_follow);
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final total = widget.total;
    final params = {"step": "$step", "total": "$total"};
    final label = context.tr("share.step_count", params);
    return Semantics(
      // The step and the total, for a test to find.
      key: ValueKey(("issue_sheet_progress", step, total)),
      // Read out when the step changes.
      liveRegion: true,
      label: label,
      excludeSemantics: true,
      child: Row(
        key: const Key("issue_sheet_progress_parts"),
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: YiviSpace.x12,
        children: [
          ValueListenableBuilder(
            valueListenable: _shown!,
            builder: (context, shown, _) => Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                for (var i = 1; i <= total; i++)
                  ProgressPart(width: _partWidth, filled: i <= shown),
              ],
            ),
          ),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ProgressPart.lineStyle(context),
            ),
          ),
        ],
      ),
    );
  }
}

import "dart:math" as math;

import "package:flutter/scheduler.dart";
import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_motion.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/after_frame.dart";
import "../../../util/i18n.dart";
import "../../../util/scroll_to.dart";
import "../../../widgets/buttons/press_scale.dart";
import "../../../widgets/credential_card/card_attribute_list.dart";
import "../disclosure/disclosure_keys.dart";

/// The rows counted by a [MoreCue] above it: the shared values. Rows
/// elsewhere on the page (a card you receive) are not counted.
class MoreCueRows extends StatelessWidget {
  final Widget child;

  const MoreCueRows({super.key, required this.child});

  @override
  Widget build(BuildContext context) => child;
}

/// A list longer than the room above the button: over the content
/// ([child], a scroll view driven by [controller]), just above the button's
/// band, a pill says how many shared values ([MoreCueRows]) still start
/// below what is seen ("Nog 4 gegevens ↓"). The content itself is cut off
/// straight at the band; nothing fades. A tap on the pill scrolls a screen
/// on, less about 320 pt so the last row seen stays in sight, and to the
/// end when no value would be left below; with less motion it jumps.
///
/// It is not there when everything fits, nor at the end of the list, nor
/// when no value is left below. The count changes as the list scrolls,
/// without being announced.
class MoreCue extends StatefulWidget {
  final ScrollController controller;

  /// How far up from the bottom of this the room above the button ends:
  /// the top of the button's band.
  final double bottom;

  final Widget child;

  const MoreCue({
    super.key,
    required this.controller,
    required this.bottom,
    required this.child,
  });

  /// How far above [bottom] the pill sits.
  static const double _pillGap = YiviSpace.x12;

  /// A row whose top is less than this above the room's end is not seen
  /// yet.
  static const double _seen = 26;

  /// Within this of the end the list is at its end.
  static const double _end = 56;

  /// How much of a screen the pill keeps in sight when it scrolls on.
  static const double _keep = 320;

  @override
  State<MoreCue> createState() => _MoreCueState();
}

class _MoreCueState extends State<MoreCue> {
  /// The marked rows, found once per layout of the list.
  var _rows = <Element>[];

  /// Whether the list is longer than the screen and not at its end, and how
  /// many shared values start below what is seen.
  var _shown = false;
  var _left = 0;

  @override
  void initState() {
    super.initState();
    afterFrame(_refresh);
  }

  @override
  void didUpdateWidget(MoreCue old) {
    super.didUpdateWidget(old);
    afterFrame(_refresh);
  }

  /// Now, or after this frame when the notification comes while it is
  /// built or laid out.
  void _soon(VoidCallback f) =>
      SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks
      ? afterFrame(f)
      : f();

  void _refresh() {
    _collect();
    _measure();
  }

  void _collect() {
    final rows = <Element>[];
    void visit(Element e, bool counted) {
      final widget = e.widget;
      final inside = counted || widget is MoreCueRows;
      if (inside && widget is AttributeRowMark) {
        rows.add(e);
        return;
      }
      e.visitChildren((c) => visit(c, inside));
    }

    (context as Element).visitChildren((c) => visit(c, false));
    _rows = rows;
  }

  void _measure() {
    if (!mounted || !widget.controller.hasClients) return;
    final position = widget.controller.position;
    if (!position.hasContentDimensions || !position.hasViewportDimension) {
      return;
    }
    final shown =
        position.maxScrollExtent > 0.5 && position.extentAfter > MoreCue._end;
    var left = 0;
    final limit = _limit();
    if (shown && limit != null) {
      for (final row in _rows) {
        final r = row.renderObject;
        if (r is! RenderBox || !r.attached || !r.hasSize) continue;
        if (r.localToGlobal(Offset.zero).dy > limit) left++;
      }
    }
    if (shown != _shown || left != _left) {
      setState(() {
        _shown = shown;
        _left = left;
      });
    }
  }

  /// Where the room above the button ends, on the screen: a row that
  /// starts below this is not seen yet. Null before the first layout.
  double? _limit() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset(0, box.size.height - widget.bottom)).dy -
        MoreCue._seen;
  }

  void _more() {
    final position = widget.controller.position;
    final step = math.max(
      position.viewportDimension - MoreCue._keep,
      position.viewportDimension / 2,
    );
    var to = math.min(position.pixels + step, position.maxScrollExtent);
    // The last tap: once no value would start below what is seen, the pill
    // is gone, so this one goes all the way to the end.
    final limit = _limit();
    if (limit != null) {
      final by = to - position.pixels;
      final more = _rows.any((row) {
        final r = row.renderObject;
        return r is RenderBox &&
            r.attached &&
            r.hasSize &&
            r.localToGlobal(Offset.zero).dy - by > limit;
      });
      if (!more) to = position.maxScrollExtent;
    }
    scrollToOrJump(
      context,
      position,
      to,
      duration: YiviMotion.page,
      curve: YiviMotion.ease,
    );
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) {
        if (n.depth == 0) _soon(_refresh);
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.depth == 0) _soon(_measure);
          return false;
        },
        child: Stack(
          children: [
            // Not positioned: as high as the child, which fills the room
            // unless it is a card's list ([SessionCard]).
            widget.child,
            if (_shown && _left > 0)
              Positioned(
                left: 0,
                right: 0,
                bottom: widget.bottom + MoreCue._pillGap,
                child: Center(
                  child: _Pill(count: _left, onTap: _more),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Nog 4 gegevens ↓": white (in the dark a step lighter than the cards it
/// floats over), in the link colour, with a soft shadow. Its
/// text grows at most to [maxTextScale], so at the largest text it stays a
/// small pill above the button.
class _Pill extends StatelessWidget {
  static const maxTextScale = 1.5;

  final int count;
  final VoidCallback onTap;

  const _Pill({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final one = count == 1;
    final params = {"count": "$count"};
    final text = context.tr(
      one ? "share.overview.more_one" : "share.overview.more",
      params,
    );
    return Semantics(
      button: true,
      label: context.tr(
        one ? "share.overview.more_label_one" : "share.overview.more_label",
        params,
      ),
      excludeSemantics: true,
      container: true,
      onTap: onTap,
      child: PressScale(
        child: GestureDetector(
          key: DisclosureKeys.more,
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: YiviSpace.minTap),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: palette.isDark ? YiviPalette.dark.tint : palette.surface,
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x2E000000),
                  blurRadius: 12,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: maxTextScale,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: YiviSpace.x8,
                children: [
                  Flexible(
                    child: Text(
                      text,
                      textAlign: TextAlign.center,
                      style: palette
                          .body(14.5, weight: FontWeight.w600)
                          .copyWith(height: 20 / 14.5, color: palette.link),
                    ),
                  ),
                  Icon(
                    Icons.arrow_downward_rounded,
                    size: 14,
                    color: palette.link,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

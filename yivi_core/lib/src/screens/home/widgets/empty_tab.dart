import "dart:math";

import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../widgets/bars/title_scroll_edge.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/layout/tab_layout.dart";
import "../../data/empty_data_pictures.dart";

/// A home tab with nothing in it yet (Data, Activity, Notifications):
/// without the tab's title, its picture, a heading and a sentence, at the
/// same place on each of them. The picture stands on the middle of the
/// room between the bar at the top and the tab bar, the words hang under
/// it, so a longer sentence moves nothing. It scrolls when it does not
/// fit (large text). On a wide screen it has the whole width beside the
/// rail, under the narrow bar ([ColumnTitleBar]): picture and words
/// together in the middle of the room, side by side on a phone held
/// sideways ([EmptyTabWords]).
class EmptyTab extends StatelessWidget {
  /// The picture and its words, an [EmptyTabWords] with [picture].
  final Widget words;
  final EmptyPictureKind picture;

  /// Whether it scrolls when it fits too, so a pull refreshes.
  final bool alwaysScrolls;

  const EmptyTab({
    super.key,
    required this.picture,
    required this.words,
    this.alwaysScrolls = false,
  });

  @override
  Widget build(BuildContext context) {
    if (isWideWindow(context)) return _wide(context);
    final insets = MediaQuery.paddingOf(context);
    final top = insets.top + TitleScrollEdge.barHeight;
    final bottom = insets.bottom + bottomBarSpace(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = max(
          YiviSpace.x16,
          (constraints.maxWidth - mediumContentMaxWidth) / 2,
        );
        final room = max(0.0, constraints.maxHeight - top - bottom);
        final pictureHeight = EmptyDataPicture.sizeOf(picture).height;
        return SingleChildScrollView(
          physics: alwaysScrolls ? const AlwaysScrollableScrollPhysics() : null,
          padding: EdgeInsets.fromLTRB(
            side,
            top + max(YiviSpace.x16, room / 2 - pictureHeight),
            side,
            bottom + YiviSpace.x16,
          ),
          child: Center(child: words),
        );
      },
    );
  }

  Widget _wide(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    final padding = EdgeInsets.fromLTRB(
      max(insets.left, YiviSpace.x16),
      insets.top + ColumnTitleBar.bottom + YiviSpace.x16,
      max(insets.right, YiviSpace.x16),
      insets.bottom + bottomBarSpace(context),
    );
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: alwaysScrolls ? const AlwaysScrollableScrollPhysics() : null,
        padding: padding,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: max(0.0, constraints.maxHeight - padding.vertical),
          ),
          child: Center(child: words),
        ),
      ),
    );
  }
}

/// The picture of an empty tab, its heading and its sentence, centred,
/// and [below] under them. On a phone held sideways, which is low, the
/// words stand beside the picture, at their start.
class EmptyTabWords extends StatelessWidget {
  final EmptyPictureKind picture;
  final String title;
  final String text;
  final Widget? below;

  const EmptyTabWords({
    super.key,
    required this.picture,
    required this.title,
    required this.text,
    this.below,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final beside = usePhoneLandscape(context);
    final align = beside ? TextAlign.start : TextAlign.center;
    final words = [
      Semantics(
        header: true,
        container: true,
        child: Text(
          title,
          textAlign: align,
          style: palette
              .display(22, weight: FontWeight.w700)
              .copyWith(height: 28 / 22, color: palette.text),
        ),
      ),
      const SizedBox(height: YiviSpace.x8),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Text(
          text,
          textAlign: align,
          style: palette.paragraph.copyWith(
            color: palette.secondaryText,
            height: 22 / 15,
          ),
        ),
      ),
      if (below case final below?) ...[
        const SizedBox(height: YiviSpace.x4),
        // Beside the picture its words start where the others do: out by
        // the room a link keeps around its words.
        if (beside)
          Transform.translate(
            offset: Offset(
              Directionality.of(context) == TextDirection.rtl
                  ? TextLink.sideRoom
                  : -TextLink.sideRoom,
              0,
            ),
            child: below,
          )
        else
          below,
      ],
    ];
    if (beside) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        spacing: YiviSpace.x32,
        children: [
          EmptyDataPicture(picture),
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: words,
              ),
            ),
          ),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EmptyDataPicture(picture),
          const SizedBox(height: 20),
          ...words,
        ],
      ),
    );
  }
}

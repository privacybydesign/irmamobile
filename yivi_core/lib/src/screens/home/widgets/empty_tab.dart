import "dart:math";

import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../widgets/bars/title_scroll_edge.dart";
import "../../../widgets/layout/tab_layout.dart";
import "../../data/empty_data_pictures.dart";

/// A home tab with nothing in it yet (Data, Activity, Notifications):
/// without the tab's title, its picture, a heading and a sentence, at the
/// same place on each of them. The picture stands on the middle of the
/// room between the bar at the top and the tab bar, the words hang under
/// it, so a longer sentence moves nothing. It scrolls when it does not
/// fit (large text).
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
}

/// The picture of an empty tab, its heading and its sentence, centred,
/// and [below] under them.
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EmptyDataPicture(picture),
          const SizedBox(height: 20),
          Semantics(
            header: true,
            child: Text(
              title,
              textAlign: TextAlign.center,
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
              textAlign: TextAlign.center,
              style: palette.paragraph.copyWith(
                color: palette.secondaryText,
                height: 22 / 15,
              ),
            ),
          ),
          if (below case final below?) ...[
            const SizedBox(height: YiviSpace.x4),
            below,
          ],
        ],
      ),
    );
  }
}

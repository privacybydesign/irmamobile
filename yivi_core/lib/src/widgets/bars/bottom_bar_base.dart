import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "floating_bar_placement.dart";

class BottomBarBase extends StatelessWidget {
  final Widget child;

  /// The lowest button is a plain text one, which sits lower (see
  /// [FloatingBarPlacement.buttonBottom]).
  final bool endsWithTextButton;

  const BottomBarBase({
    super.key,
    required this.child,
    this.endsWithTextButton = false,
  });

  /// The room in the band above what it holds.
  static const double top = YiviSpace.x8;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);

    // Floats over the page (with `extendBody`): the content scrolls
    // underneath and is cut off straight at the band's top edge. Nothing
    // fades: the band is solid behind everything it shows.
    final palette = YiviPalette.of(context);
    return ColoredBox(
      color: palette.background,
      child: Padding(
        padding: .only(
          top: top,
          left: YiviSpace.x16 + padding.left,
          right: YiviSpace.x16 + padding.right,
          // The same place on every screen (see buttonBottom).
          bottom: FloatingBarPlacement.buttonPadding(
            context,
            text: endsWithTextButton,
          ),
        ),
        child: child,
      ),
    );
  }
}

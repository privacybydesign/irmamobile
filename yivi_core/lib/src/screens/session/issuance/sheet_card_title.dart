import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";

/// The card in the middle of an add sheet's bar ([SheetTitle.widget]), once
/// the page has scrolled: its [picture] (30 wide) and its [name].
class SheetCardTitle extends StatelessWidget {
  final Widget picture;
  final String name;

  const SheetCardTitle({super.key, required this.picture, required this.name});

  /// The picture's width.
  static const double pictureWidth = 30;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Semantics(
      label: name,
      excludeSemantics: true,
      child: Row(
        key: const Key("sheet_card_title"),
        mainAxisSize: MainAxisSize.min,
        spacing: YiviSpace.x8,
        children: [
          SizedBox(width: pictureWidth, child: picture),
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: palette
                  .display(15, weight: FontWeight.w600)
                  .copyWith(color: palette.text),
            ),
          ),
        ],
      ),
    );
  }
}

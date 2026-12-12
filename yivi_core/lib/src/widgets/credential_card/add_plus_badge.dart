import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";

/// The large plus on the corner of a card that is not in the app yet (the
/// share screen's card to add, the details of a card to add): a white disc
/// of 36 with a soft shadow and a blue plus, in both themes. [small]: the
/// plus of 22 on a small card (a row of the add step).
class AddPlusBadge extends StatelessWidget {
  final double size;
  final double iconSize;
  final List<BoxShadow> shadows;

  const AddPlusBadge({super.key})
    : size = 36,
      iconSize = 22,
      shadows = const [
        BoxShadow(color: Color(0x1A000000), spreadRadius: 1),
        BoxShadow(
          color: Color(0x2E000000),
          blurRadius: 8,
          offset: Offset(0, 3),
        ),
      ];

  const AddPlusBadge.small({super.key})
    : size = 22,
      iconSize = 16,
      shadows = const [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 3,
          offset: Offset(0, 1),
        ),
      ];

  /// How far it reaches past the card's right and bottom edges.
  static const double overhang = 12;

  /// The disc and the plus of a plus on a card's corner: white with the
  /// light theme's blue (8.4:1) also in dark mode, where the dark surface
  /// with the light blue barely stood out from the card.
  static const Color disc = Colors.white;
  static final Color plus = YiviPalette.light.link;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: disc,
        shape: BoxShape.circle,
        boxShadow: shadows,
      ),
      child: Icon(Icons.add_rounded, size: iconSize, color: plus),
    );
  }
}

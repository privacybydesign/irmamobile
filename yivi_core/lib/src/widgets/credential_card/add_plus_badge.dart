import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";

/// The large plus on the corner of a card that is not in the app yet (the
/// share screen's card to add, the details of a card to add): a white disc
/// of 36 with a soft shadow and a blue plus.
class AddPlusBadge extends StatelessWidget {
  const AddPlusBadge({super.key});

  /// How far it reaches past the card's right and bottom edges.
  static const double overhang = 12;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: palette.surface,
        shape: BoxShape.circle,
        boxShadow: const [
          BoxShadow(color: Color(0x1A000000), spreadRadius: 1),
          BoxShadow(
            color: Color(0x2E000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Icon(Icons.add_rounded, size: 22, color: palette.link),
    );
  }
}

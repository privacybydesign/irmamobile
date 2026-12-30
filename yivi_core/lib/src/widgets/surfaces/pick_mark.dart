import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";

/// The round mark at the end of something to pick: a radio for one of
/// several, or with [tick] a round checkbox where several can be picked.
class PickMark extends StatelessWidget {
  final bool selected;
  final bool tick;

  const PickMark({super.key, required this.selected, this.tick = false});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    if (tick) {
      return Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? palette.link : null,
          border: selected
              ? null
              : Border.all(color: palette.faint, width: 1.5),
        ),
        child: selected
            ? Icon(Icons.check_rounded, size: 15, color: palette.onLink)
            : null,
      );
    }
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? palette.link : palette.faint,
          width: selected ? 6.5 : 1.5,
        ),
      ),
    );
  }
}

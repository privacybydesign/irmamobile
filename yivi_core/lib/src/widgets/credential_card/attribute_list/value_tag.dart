import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";

/// What a [ValueTag] says about a value: it is exactly what was asked
/// (green, with a check), or it is what is asked (blue).
enum ValueTagTone { match, asked }

/// A tag next to a value: "Exactly what they ask", "Asked: {value}",
/// "Asked". 24 high, round, one line: a text too long for the room ends
/// in "…".
class ValueTag extends StatelessWidget {
  final String text;
  final ValueTagTone tone;

  const ValueTag({super.key, required this.text, required this.tone});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final (fill, ink) = switch (tone) {
      ValueTagTone.match => (palette.successSurface, palette.successTextInk),
      ValueTagTone.asked => (palette.infoSurface, palette.link),
    };
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          if (tone == ValueTagTone.match)
            Icon(Icons.check_rounded, size: 13, color: ink),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: palette
                  .body(12, weight: FontWeight.w600)
                  .copyWith(color: ink),
            ),
          ),
        ],
      ),
    );
  }
}

import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/text_fit.dart";

/// The look of a link that is a line of its own: blue text, and right after
/// it a [chevron] when it takes you somewhere. As wide as its text; a long
/// text wraps. The row around it handles the tap.
class LinkText extends StatelessWidget {
  final String label;

  /// Shown instead of [label] when that does not fit on one line.
  final String? shortLabel;
  final bool chevron;

  const LinkText(this.label, {super.key, this.shortLabel, this.chevron = true});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final style = palette
        .body(15, weight: FontWeight.w600)
        .copyWith(color: palette.link);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: YiviSpace.x8,
      children: [
        Flexible(
          child: shortLabel == null
              ? Text(label, style: style)
              : LayoutBuilder(
                  builder: (context, constraints) => Text(
                    labelThatFits(
                      context,
                      full: label,
                      short: shortLabel,
                      style: style,
                      width: constraints.maxWidth,
                    ),
                    style: style,
                  ),
                ),
        ),
        if (chevron)
          Icon(Icons.chevron_right_rounded, size: 18, color: palette.link),
      ],
    );
  }
}

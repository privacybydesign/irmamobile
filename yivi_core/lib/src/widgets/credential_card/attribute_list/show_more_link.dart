import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../surfaces/row_highlight.dart";
import "../attribute_groups/attribute_value_formatting.dart";

/// "Show the rest" in a list of values: the same link under the age and
/// under a table. [label] in the link colour, 14 semibold, and a chevron
/// that turns while [expanded]. The whole width is the tap target; it
/// lights up [bleed] past its sides, out to the card's edges.
class ShowMoreLink extends StatelessWidget {
  final String label;
  final bool expanded;
  final VoidCallback onTap;
  final EdgeInsets bleed;

  const ShowMoreLink({
    super.key,
    required this.label,
    required this.expanded,
    required this.onTap,
    this.bleed = EdgeInsets.zero,
  });

  static const double _minHeight = YiviSpace.minTap;

  @override
  Widget build(BuildContext context) {
    final link = YiviPalette.of(context).link;
    return Semantics(
      button: true,
      expanded: expanded,
      child: RowInk(
        onTap: onTap,
        bleed: bleed,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: _minHeight),
          child: Row(
            mainAxisSize: .min,
            spacing: YiviSpace.x4,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: attributeLabelStyle(
                    context,
                  ).copyWith(fontWeight: FontWeight.w600, color: link),
                ),
              ),
              ExcludeSemantics(
                child: RotatedBox(
                  quarterTurns: expanded ? 2 : 0,
                  child: SizedBox.square(
                    dimension: 16,
                    child: CustomPaint(painter: _ChevronPainter(color: link)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChevronPainter extends CustomPainter {
  final Color color;
  _ChevronPainter({required this.color});

  static const _grid = 24.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _grid);
    canvas.drawPath(
      Path()
        ..moveTo(6, 9)
        ..lineTo(12, 15)
        ..lineTo(18, 9),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ChevronPainter oldDelegate) => oldDelegate.color != color;
}

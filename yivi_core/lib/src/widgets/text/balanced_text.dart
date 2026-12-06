import "package:material_ui/material_ui.dart";

/// [text], centred, with its lines balanced as CSS's `text-wrap: balance`
/// does: as many lines as it needs at the full width, each about as long
/// as the others, instead of a long first line and a short last one. Never
/// cut off.
class BalancedText extends StatelessWidget {
  final String text;
  final TextStyle style;

  /// The key of the [Text] itself.
  final Key? textKey;

  const BalancedText(this.text, {super.key, required this.style, this.textKey});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final plain = Text(
        text,
        key: textKey,
        textAlign: TextAlign.center,
        style: style,
      );
      final max = constraints.maxWidth;
      if (!max.isFinite || text.isEmpty) return plain;
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textAlign: TextAlign.center,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
      );
      int lines(double width) {
        painter.layout(maxWidth: width);
        return painter.computeLineMetrics().length;
      }

      final count = lines(max);
      if (count < 2) {
        painter.dispose();
        return plain;
      }
      // The narrowest width that still needs no more lines.
      var low = max / count;
      var high = max;
      for (var i = 0; i < 12 && high - low > 1; i++) {
        final mid = (low + high) / 2;
        if (lines(mid) > count) {
          low = mid;
        } else {
          high = mid;
        }
      }
      painter.dispose();
      return Center(
        heightFactor: 1,
        child: SizedBox(width: (high + 1).clamp(0.0, max), child: plain),
      );
    },
  );
}

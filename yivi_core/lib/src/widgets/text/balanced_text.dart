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

  /// The largest text scale it follows (a large heading at the largest
  /// accessibility sizes); none when null.
  final double? maxScale;

  /// Never break inside a word: a word longer than the line makes the text
  /// smaller, as far as it has to.
  final bool keepWords;

  const BalancedText(
    this.text, {
    super.key,
    required this.style,
    this.textKey,
    this.maxScale,
    this.keepWords = false,
  });

  /// The scale [text] is drawn at in [width]: the screen's, at most
  /// [maxScale], and with [keepWords] small enough for its longest word.
  TextScaler _scaler(BuildContext context, TextStyle full, double width) {
    var scaler = MediaQuery.textScalerOf(context);
    if (maxScale case final max?) scaler = scaler.clamp(maxScaleFactor: max);
    if (!keepWords || !width.isFinite) return scaler;
    final size = full.fontSize ?? 14;
    final longest = _longestWord(context, full, scaler);
    if (longest <= width) return scaler;
    final factor = scaler.scale(size) / size * width / longest;
    return TextScaler.linear(factor * 0.98);
  }

  /// How wide the widest word of [text] is at [scaler].
  double _longestWord(BuildContext context, TextStyle full, TextScaler scaler) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: scaler,
      locale: Localizations.maybeLocaleOf(context),
    );
    var longest = 0.0;
    for (final word in text.split(RegExp(r"\s+"))) {
      painter
        ..text = TextSpan(text: word, style: full)
        ..layout();
      if (painter.width > longest) longest = painter.width;
    }
    painter.dispose();
    return longest;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final max = constraints.maxWidth;
      final full = DefaultTextStyle.of(context).style.merge(style);
      final scaler = _scaler(context, full, max);
      final plain = Text(
        text,
        key: textKey,
        textAlign: TextAlign.center,
        textScaler: scaler,
        style: style,
      );
      if (!max.isFinite || text.isEmpty) return plain;
      final painter = TextPainter(
        text: TextSpan(text: text, style: full),
        textAlign: TextAlign.center,
        textDirection: Directionality.of(context),
        textScaler: scaler,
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
      // The narrowest width that still needs no more lines, and with
      // [keepWords] still holds its widest word.
      var low = max / count;
      if (keepWords) {
        final word = _longestWord(context, full, scaler) + 1;
        if (word > low) low = word < max ? word : max;
      }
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

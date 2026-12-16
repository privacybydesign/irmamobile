import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../theme/yivi_tone.dart";
import "../../util/adaptive_layout.dart";
import "../../util/test_detection.dart";
import "../layout/centred_max_width.dart";

/// The middle of a status screen (an error, a warning, "update required"):
/// a large tinted disc with an icon or picture, a heading, a message, an
/// optional note and anything below that, centred and scrollable.
class StatusBody extends StatelessWidget {
  final String title;
  final String? message;

  /// Small grey text under the message, e.g. "If this happens again, …".
  final String? note;

  /// Shown in the disc; [picture] replaces the icon.
  final IconData? icon;
  final Widget? picture;
  final YiviTone tone;

  /// Overrides the disc colour that [tone] picks, e.g. white behind a logo.
  final Color? discColor;

  /// In the disc's place, without a disc around it: a picture that is its
  /// own shape (an error's badge).
  final Widget? art;

  /// Shown under the note, e.g. a link or a technical details block.
  final Widget? footer;

  const StatusBody({
    super.key,
    required this.title,
    this.message,
    this.note,
    this.icon,
    this.picture,
    this.tone = YiviTone.neutral,
    this.discColor,
    this.art,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final hasDisc = icon != null || picture != null || art != null;
    final disc =
        art ??
        (hasDisc
            ? _Disc(
                tone: tone,
                color: discColor,
                child:
                    picture ??
                    Icon(icon, size: 64, color: palette.tone(tone).$2),
              )
            : null);

    return LayoutBuilder(
      builder: (context, constraints) {
        // Wider than high (a phone or tablet held sideways): the disc on the
        // left, what happened on the right, as the enrollment's pages.
        final sideways =
            hasDisc &&
            constraints.maxWidth > constraints.maxHeight &&
            constraints.maxWidth >= readableColumnWidth;
        final insets =
            const EdgeInsets.fromLTRB(
              YiviSpace.x32,
              YiviSpace.x24,
              YiviSpace.x32,
              YiviSpace.x32,
            ) +
            MediaQuery.paddingOf(context);
        if (!sideways) {
          return Center(
            child: SingleChildScrollView(
              // Below and above the floating bars, scrolling underneath them.
              padding: insets,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (disc != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: YiviSpace.x32),
                        child: disc,
                      ),
                    ..._texts(palette, TextAlign.center),
                  ],
                ),
              ),
            ),
          );
        }
        return Padding(
          padding: EdgeInsets.only(left: insets.left, right: insets.right),
          child: CentredMaxWidth(
            maxWidth: wideColumnsMaxWidth,
            child: Row(
              spacing: YiviSpace.x48,
              children: [
                Expanded(child: Center(child: disc)),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.only(
                      top: insets.top,
                      bottom: insets.bottom,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: _texts(palette, TextAlign.start),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _texts(YiviPalette palette, TextAlign align) => [
    Semantics(
      header: true,
      child: Text(title, textAlign: align, style: palette.titleResult),
    ),
    if ((message ?? "").isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(top: YiviSpace.x12),
        child: Text(message!, textAlign: align, style: palette.lead),
      ),
    if ((note ?? "").isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(top: YiviSpace.x12),
        child: Text(
          note!,
          textAlign: align,
          style: palette.paragraphSmall.copyWith(
            height: 20 / 14,
            color: palette.secondaryText,
          ),
        ),
      ),
    if (footer != null)
      Padding(
        padding: const EdgeInsets.only(top: YiviSpace.x24),
        child: footer,
      ),
  ];
}

/// A 140 pt disc in the tone's soft colour, with a slow pulse ring behind it.
/// The ring pulses three times and then rests, so the screen settles (and
/// tests can wait for it); it stays still when the platform asks for less
/// motion and during integration tests.
class _Disc extends StatefulWidget {
  final YiviTone tone;
  final Color? color;
  final Widget child;

  const _Disc({required this.tone, this.color, required this.child});

  @override
  State<_Disc> createState() => _DiscState();
}

class _DiscState extends State<_Disc> with SingleTickerProviderStateMixin {
  static const double _size = 140;

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (motionStill(context)) {
      _pulse.stop();
    } else if (!_started) {
      _started = true;
      _pulse.repeat(count: 3);
    }
  }

  var _started = false;

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fill = widget.color ?? YiviPalette.of(context).tone(widget.tone).$1;
    final still = motionStill(context);
    return SizedBox.square(
      dimension: _size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (!still)
            Positioned.fill(
              child: ExcludeSemantics(
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (context, _) {
                    // At rest (before, between and after the pulses) the
                    // ring is fully transparent.
                    final t = Curves.easeOut.transform(_pulse.value);
                    return Transform.scale(
                      scale: 1 + 0.45 * t,
                      child: Opacity(
                        opacity: 0.55 * (1 - t),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: fill,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
              child: Center(child: widget.child),
            ),
          ),
        ],
      ),
    );
  }
}

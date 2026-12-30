import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../theme/yivi_tone.dart";
import "../../util/adaptive_layout.dart";
import "../../util/test_detection.dart";
import "../bars/action_bar.dart";
import "../buttons/button_row.dart";
import "../layout/centred_max_width.dart";

/// The box of a status screen's picture: the disc, or an error's badge.
const double statusPictureSize = 140;

/// How long one ripple out of that picture takes, and how many there are
/// before it rests.
const Duration statusRipple = Duration(milliseconds: 2400);
const int statusRipples = 3;

/// The middle of a status screen (an error, a warning, "update required"):
/// a large tinted disc with an icon or picture, a heading, a message, an
/// optional note and anything below that, centred and scrollable. On a wide
/// window the screen's buttons follow under the text ([StatusBodyActions]).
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
    final tablet = isTabletWindow(context);
    final actions = StatusBodyActions.of(context);
    final hasDisc = icon != null || picture != null || art != null;
    final phoneDisc =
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
    // On a tablet the disc (or the badge) is half as large again, all of
    // it at once: the ring, the icon or picture and the room around it.
    final disc = tablet && phoneDisc != null
        ? SizedBox.square(
            dimension: _tabletDiscSize,
            child: FittedBox(child: phoneDisc),
          )
        : phoneDisc;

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
                // A tablet held upright: one narrower column in the middle,
                // the buttons under the text.
                constraints: BoxConstraints(
                  maxWidth: tablet ? _tabletColumnWidth : _phoneColumnWidth,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (disc != null)
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: tablet ? YiviSpace.x48 : YiviSpace.x32,
                        ),
                        child: disc,
                      ),
                    ..._texts(palette, TextAlign.center, tablet: tablet),
                    if (actions != null)
                      _buttons(actions, tablet: tablet, centred: true),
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
                      children: [
                        ..._texts(palette, TextAlign.start, tablet: tablet),
                        if (actions != null)
                          _buttons(actions, tablet: tablet, centred: false),
                      ],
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

  /// The disc and the badge on a tablet.
  static const double _tabletDiscSize = 1.5 * statusPictureSize;

  /// The most the text is wide on a phone (or a small window).
  static const double _phoneColumnWidth = 480;

  /// The column of a tablet held upright.
  static const double _tabletColumnWidth = 440;

  /// Together the buttons under the text are at most this wide.
  static const double _buttonsMaxWidth = 360;

  /// The status screen's buttons under the text, instead of in the bar at
  /// the bottom: the main one alone, or two side by side as the bar puts
  /// them on a low screen, the main one at the end.
  Widget _buttons(
    ActionBar bar, {
    required bool tablet,
    required bool centred,
  }) {
    if (bar.actions.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: tablet ? 36 : YiviSpace.x24),
      child: Align(
        alignment: centred
            ? Alignment.center
            : AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _buttonsMaxWidth),
          child: KeyedSubtree(
            key: bar.key,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (bar.above case final above?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: YiviSpace.x12),
                    child: above,
                  ),
                if (bar.actions.length < 2)
                  bar.actions.single
                else
                  ButtonRow(actions: bar.actions, gap: YiviSpace.x12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _texts(
    YiviPalette palette,
    TextAlign align, {
    required bool tablet,
  }) => [
    Semantics(
      header: true,
      container: true,
      child: Text(
        title,
        textAlign: align,
        style: tablet
            ? palette.titleResult.copyWith(fontSize: 28, height: 34 / 28)
            : palette.titleResult,
      ),
    ),
    if ((message ?? "").isNotEmpty)
      Padding(
        padding: EdgeInsets.only(top: tablet ? 14 : YiviSpace.x12),
        child: Text(message!, textAlign: align, style: palette.lead),
      ),
    if ((note ?? "").isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(top: YiviSpace.x12),
        child: Text(
          note!,
          textAlign: align,
          style: palette.paragraphSmallSnug.copyWith(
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

/// The buttons a [StatusScreen] hands its [StatusBody] on a wide window (a
/// tablet, a phone held sideways), to stand under the text rather than in
/// the bar at the bottom. Without a [bar] they stay in the bar.
class StatusBodyActions extends InheritedWidget {
  final ActionBar? bar;

  const StatusBodyActions({super.key, required this.bar, required super.child});

  static ActionBar? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StatusBodyActions>()?.bar;

  @override
  bool updateShouldNotify(StatusBodyActions old) => old.bar != bar;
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
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: statusRipple,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (motionStill(context)) {
      _pulse.stop();
    } else if (!_started) {
      _started = true;
      _pulse.repeat(count: statusRipples);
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
      dimension: statusPictureSize,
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

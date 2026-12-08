import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/laid_out_box.dart";
import "app_bar.dart";
import "scroll_edge.dart";

/// Where the top bar's buttons end, from the top of the safe area: 16 above
/// the 44 pt buttons of an `YiviAppBar`, and the buttons.
const double _barButtonsBottom = 16 + 44;

/// How far under the bottom of a bar's band [headerUnderBar] counts a
/// heading as under the bar: the bar takes over its title while the last
/// of it is still going under the band. A sheet's bar does the same.
const double headerUnderBarBelowBand =
    _barButtonsBottom - YiviAppBar.toolbarHeight;

/// Whether the bottom of the header at [headerKey] has scrolled up under
/// the top bar; null while the header is not laid out. Measured from the
/// header itself, not a fixed offset: it grows when a long name wraps.
///
/// With [part] less than 1: whether that part of the header has (a big
/// picture, whose bar version is wanted before all of it is gone). With [at]:
/// whether the point that far down the header has (the top of a name).
bool? headerUnderBar(
  BuildContext context,
  GlobalKey headerKey, {
  double part = 1,
  double? at,
}) {
  final box = headerKey.currentContext.laidOutBox;
  if (box == null) return null;
  final bottom = box.localToGlobal(Offset(0, at ?? box.size.height * part)).dy;
  return bottom < MediaQuery.paddingOf(context).top + _barButtonsBottom;
}

/// The compact bar of a detail page while [shown] (the header has scrolled
/// under the top bar): it drops in from just above and fades in. [bar] gets
/// how far it is in, from 0 to 1, for its opacity.
class CompactBarDropIn extends StatelessWidget {
  final ValueListenable<bool> shown;
  final Widget Function(double t) bar;

  /// The bar takes taps once it is all the way in (a party's bar, which
  /// opens the party's page); otherwise it never does.
  final bool interactive;

  const CompactBarDropIn({
    super.key,
    required this.shown,
    required this.bar,
    this.interactive = false,
  });

  @override
  Widget build(BuildContext context) => ShownTween(
    shown: shown,
    builder: (t) => t == 0
        ? const SizedBox.shrink()
        : IgnorePointer(
            ignoring: !interactive || t < 1,
            child: Transform.translate(
              offset: Offset(0, (1 - t) * -8),
              child: bar(t),
            ),
          ),
  );
}

/// What a detail page is about, in its top bar once its header has
/// scrolled away: a 32 pt [leading] picture, the [title] and a [subtitle]
/// line, each on one line. Straight on the bar's band (see
/// [HeaderEdgeBand]), as a sheet's title: no pill of its own.
class CompactBar extends StatelessWidget {
  final Widget leading;
  final String title;
  final InlineSpan subtitle;
  final double opacity;

  const CompactBar({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    this.opacity = 1,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: SizedBox(
        height: 44,
        child: Row(
          spacing: YiviSpace.x8,
          children: [
            leading,
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: palette.display(14).copyWith(color: palette.text),
                  ),
                  Text.rich(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: palette
                        .body(12)
                        .copyWith(color: palette.secondaryText),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

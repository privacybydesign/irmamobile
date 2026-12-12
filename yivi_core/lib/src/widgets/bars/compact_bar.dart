import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/laid_out_box.dart";
import "../buttons/pill_buttons.dart";
import "app_bar.dart";
import "scroll_edge.dart";

/// Where the top bar's buttons end, from the top of the safe area: 16 above
/// the 44 pt buttons of an `YiviAppBar`, and the buttons.
const double _barButtonsBottom = 16 + YiviIconButton.size;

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

/// A page whose header ([headerKey]) goes under the top bar as it scrolls,
/// and whose bar then takes over its title ([headerUnder]).
/// [watchHeader] checks on each scroll of its child; [checkHeader] checks
/// now.
mixin HeaderUnderBarState<T extends StatefulWidget> on State<T> {
  /// On the header; its bottom is what goes under the bar.
  GlobalKey get headerKey;

  /// Whether the header has scrolled under the bar ([headerUnderBar]).
  final headerUnder = ValueNotifier(false);

  void checkHeader() {
    if (!mounted) return;
    headerUnder.value = headerUnderBar(context, headerKey) ?? false;
  }

  /// [child], checking the header at each scroll in it; with
  /// [ownScrollOnly] only at those of its own scroll view, not of one
  /// nested in it.
  Widget watchHeader({required Widget child, bool ownScrollOnly = false}) =>
      NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (!ownScrollOnly || n.depth == 0) checkHeader();
          return false;
        },
        child: child,
      );

  @override
  void dispose() {
    headerUnder.dispose();
    super.dispose();
  }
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

  const CompactBar({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return SizedBox(
      height: YiviIconButton.size,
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
                  style: palette.caption.copyWith(color: palette.secondaryText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

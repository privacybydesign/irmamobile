import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/layout/two_pane.dart";

/// A page the More tab opens (Instellingen, Veelgestelde vragen): in the
/// tab's detail pane ([embedded]) with its title on the page, else on a
/// page of its own under an app bar with the title. [children] scroll under
/// the floating app bar.
class MoreSubpage extends StatelessWidget {
  final bool embedded;
  final String titleKey;

  /// Whether the bar shows [titleKey]; off for pages that say what they
  /// are in a title of their own.
  final bool barTitle;

  /// The bar's title in place of [titleKey], shown while [barTitleShown]:
  /// the page's own title, once that has scrolled under the bar.
  final String? barTitleText;
  final ValueListenable<bool>? barTitleShown;

  /// The room above [children] on a page of its own.
  final double top;
  final ScrollController? controller;
  final ScrollPhysics? physics;

  /// On a page of its own, the scroll view fills the page's height.
  final bool fillHeight;
  final List<Widget> children;

  const MoreSubpage({
    super.key,
    required this.embedded,
    required this.titleKey,
    this.barTitle = true,
    this.barTitleText,
    this.barTitleShown,
    required this.top,
    this.controller,
    this.physics,
    this.fillHeight = false,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final scroll = SingleChildScrollView(
      controller: controller,
      physics: physics,
      padding: embedded
          ? PaneTitle.pagePadding(context)
          : EdgeInsets.fromLTRB(
              YiviSpace.x16,
              top,
              YiviSpace.x16,
              YiviSpace.x48,
            ),
      // Inside the scroll view, so the content starts below the floating
      // app bar and scrolls underneath it.
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [if (embedded) PaneTitle(titleKey), ...children],
        ),
      ),
    );
    if (embedded) return scroll;
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: YiviPalette.of(context).background,
      appBar: YiviAppBar(
        titleTranslationKey: barTitleText == null ? titleKey : null,
        titleString: barTitleText,
        titleVisibility:
            barTitleShown ??
            (barTitle ? null : const AlwaysStoppedAnimation(false)),
      ),
      body: fillHeight
          ? SizedBox(height: double.infinity, child: scroll)
          : scroll,
    );
  }
}

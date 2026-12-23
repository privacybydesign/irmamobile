import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/i18n.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/layout/centred_max_width.dart";
import "../../../widgets/layout/column_page.dart";
import "../../../widgets/layout/column_stack.dart";

/// A page the More tab opens (Instellingen, Veelgestelde vragen): in the
/// tab's detail pane ([embedded]) or its column stack with its title on
/// the page ([TitledColumnPage]), else on a page of its own under an app bar with the title. [children] scroll under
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
    // In the pane, or as a page of the tab's column stack: under the
    // column's own bar, which shows the title once the page's has gone
    // under it.
    if (embedded || ColumnStack.maybeOf(context) != null) {
      return TitledColumnPage(
        title: barTitleText ?? context.tr(titleKey),
        // A page with a title of its own has no other.
        showTitle: barTitle,
        controller: controller,
        physics: physics,
        children: children,
      );
    }
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
    final scroll = SingleChildScrollView(
      controller: controller,
      physics: physics,
      padding: EdgeInsets.fromLTRB(
        YiviSpace.x16,
        top,
        YiviSpace.x16,
        YiviSpace.x48,
      ),
      // Inside the scroll view, so the content starts below the floating
      // app bar and scrolls underneath it.
      child: SafeArea(
        // On a tablet a page of its own (Hulp nodig? from an error) is a
        // readable column in the middle of the window.
        child: isTabletWindow(context)
            ? CentredMaxWidth(maxWidth: readableColumnWidth, child: column)
            : column,
      ),
    );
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

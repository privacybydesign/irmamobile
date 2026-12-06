import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/buttons/close_button.dart";

class SessionScaffold extends StatelessWidget {
  final Widget? body, bottomNavigationBar;

  /// The bar's title (a translation key); none when null.
  final String? appBarTitle;

  /// A widget as the bar's title, in place of [appBarTitle] (the party, on
  /// a request's add step and overview).
  final Widget? barTitle;
  final VoidCallback? onDismiss;

  /// The body spans the whole width, for the two-column sideways layouts
  /// that centre themselves.
  final bool wide;

  /// The body pads its own scrolling content for the floating bars (with
  /// [BarInsets]), so it scrolls underneath them. Otherwise the body is
  /// kept between the bars.
  final bool scrollsUnderBars;

  /// For a body that starts with a large title:
  /// the bar's title shows only while this is true.
  final ValueListenable<bool>? barTitleVisibility;

  /// A compact bar ([CompactBar]) in place of the title (see
  /// [YiviAppBar.startBar]).
  final Widget? startBar;

  /// Landscape with a panel at the left: the close button in the corner, 16
  /// inside the safe area, and no scroll edge band (see
  /// [YiviAppBar.edgeActions]).
  final bool cornerClose;

  /// The scroll edge band under the bar once content scrolls under it; off
  /// for the share page in columns, where only the buttons float over it.
  final bool scrollEdge;

  /// For a page whose header only appears once you scroll (the requestor's
  /// pill, a small title): the band comes and goes with it instead
  /// ([YiviAppBar.edgeShown]), also where [scrollEdge] is off.
  final ValueListenable<bool>? edgeShown;

  /// See [YiviAppBar.edgeColor].
  final Color? edgeColor;

  /// At the top left, in place of nothing (a back button).
  final Widget? leading;

  const SessionScaffold({
    super.key,
    this.onDismiss,
    this.bottomNavigationBar,
    this.body,
    this.appBarTitle,
    this.barTitle,
    this.wide = false,
    this.scrollsUnderBars = false,
    this.barTitleVisibility,
    this.startBar,
    this.cornerClose = false,
    this.scrollEdge = true,
    this.edgeShown,
    this.edgeColor,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      extendBody: true,
      backgroundColor: YiviPalette.of(context).background,
      // A wide body lays its bar out itself (the landscape result screens
      // put their button at the right).
      bottomNavigationBar: bottomNavigationBar == null
          ? null
          : wide
          ? bottomNavigationBar
          : _centred(bottomNavigationBar!),
      body: body == null ? null : _keepClear(wide ? body! : _centred(body!)),
      appBar: YiviAppBar(
        title: barTitle,
        titleTranslationKey: barTitle == null ? appBarTitle : null,
        titleString: barTitle == null && appBarTitle == null ? "" : null,
        titleVisibility: barTitleVisibility,
        startBar: startBar,
        edgeActions: cornerClose,
        edge: (scrollEdge || edgeShown != null) && !cornerClose,
        edgeShown: edgeShown,
        edgeColor: edgeColor,
        leading: leading,
        actions: [
          if (onDismiss != null)
            YiviCloseButton(key: const Key("session_close"), onTap: onDismiss),
        ],
      ),
    );
  }

  Widget _keepClear(Widget body) =>
      scrollsUnderBars ? body : SafeArea(child: body);

  /// Keeps the session content in a readable column on tablets.
  static Widget _centred(Widget child) => LayoutBuilder(
    builder: (context, constraints) {
      final side = constraints.maxWidth.isFinite
          ? ((constraints.maxWidth - _maxContentWidth) / 2).clamp(0.0, 1e9)
          : 0.0;
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: side),
        child: child,
      );
    },
  );

  static const double _maxContentWidth = 720;
}

import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/buttons/close_button.dart";
import "session_layout.dart";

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
  /// [BarInsetsBuilder]), so it scrolls underneath them. Otherwise the body is
  /// kept between the bars.
  final bool scrollsUnderBars;

  /// For a body that starts with a large title:
  /// the bar's title shows only while this is true.
  final ValueListenable<bool>? barTitleVisibility;

  /// Landscape with a panel at the left: the close button in the corner, 16
  /// inside the safe area, and no scroll edge band (see
  /// [YiviAppBar.edgeActions]).
  final bool cornerClose;

  /// For a page whose header only appears once you scroll (the requestor's
  /// pill, a small title): the band comes and goes with it instead
  /// ([YiviAppBar.edgeShown]).
  final ValueListenable<bool>? edgeShown;

  /// See [YiviAppBar.edgeColor].
  final Color? edgeColor;

  /// At the top left, in place of nothing (a back button).
  final Widget? leading;

  /// No colour of its own: what is behind shows through (the right column
  /// of a request held sideways, over the held column's red wash).
  final bool transparent;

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
    this.cornerClose = false,
    this.edgeShown,
    this.edgeColor,
    this.leading,
    this.transparent = false,
  });

  /// A phone held sideways: [panel] at the left, [content] scrolling at the
  /// right ([SidewaysLayout]), the close button in the corner.
  SessionScaffold.split({
    super.key,
    this.onDismiss,
    this.leading,
    required Widget panel,
    required Widget content,
  }) : body = SidewaysLayout(panel: panel, content: content),
       wide = true,
       scrollsUnderBars = true,
       cornerClose = true,
       bottomNavigationBar = null,
       appBarTitle = null,
       barTitle = null,
       barTitleVisibility = null,
       edgeShown = null,
       edgeColor = null,
       transparent = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      extendBody: true,
      backgroundColor: transparent
          ? Colors.transparent
          : YiviPalette.of(context).background,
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
        edgeActions: cornerClose,
        edge: !cornerClose,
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

  /// Keeps the session content in a readable column on tablets: a
  /// request's one column there ([useSessionColumn]), with the page's own
  /// side padding around it.
  static Widget _centred(Widget child) => LayoutBuilder(
    builder: (context, constraints) {
      final most = useSessionColumn(context)
          ? sessionColumnWidth + 2 * YiviSpace.pageSide
          : _maxContentWidth;
      final side = constraints.maxWidth.isFinite
          ? ((constraints.maxWidth - most) / 2).clamp(0.0, 1e9)
          : 0.0;
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: side),
        child: child,
      );
    },
  );

  static const double _maxContentWidth = 720;
}

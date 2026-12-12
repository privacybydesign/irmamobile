import "package:material_ui/material_ui.dart";

import "../../../../theme/yivi_palette.dart";
import "../../../../util/i18n.dart";
import "../../../../widgets/bars/floating_bar_placement.dart";
import "../../../../widgets/buttons/pill_buttons.dart";
import "../../../../widgets/sheet/sheet.dart";
import "../../../../widgets/sheet/sheet_actions.dart";
import "../../../../widgets/sheet/sheet_layout.dart";

/// Button look in the document flow screens: 56 high pills, 16 bold.
enum DocumentFlowButtonStyle {
  /// The faceted red pill.
  primary,

  /// A plain text pill of the same height, for Cancel and the other choices.
  secondary,
}

/// A button of a document flow screen: what [DocumentFlowFooter] turns into
/// the sheet's own buttons.
@immutable
class DocumentFlowButton {
  const DocumentFlowButton({
    required this.labelKey,
    required this.onPressed,
    this.style = DocumentFlowButtonStyle.primary,
    this.key,
  });

  /// The keys of the two button positions; integration tests find the
  /// buttons by them.
  static const primaryKey = Key("bottom_bar_primary");
  static const secondaryKey = Key("bottom_bar_secondary");

  final String labelKey;
  final VoidCallback? onPressed;
  final DocumentFlowButtonStyle style;

  /// The key of the button it becomes.
  final Key? key;
}

/// The buttons of a document flow screen, as the sheet's own: on a phone
/// held upright a [SheetActionRow] where every sheet page has its buttons,
/// so Start sits where "Add" did on the page before; elsewhere the way on
/// goes in the sheet's bar ([SheetSlotAction]) and the other choice is a
/// link.
class DocumentFlowFooter extends StatelessWidget {
  const DocumentFlowFooter({required this.buttons, super.key});

  final List<DocumentFlowButton> buttons;

  @override
  Widget build(BuildContext context) {
    final actions = sheetActions(context, buttons);
    // Upright, in the page's own bottom bar (it puts them there).
    if (SheetSlotAction.atBottom(context)) return actions;
    if (!Sheet.actionInBar(context)) return SheetBottomBar(child: actions);
    // The way on is in the bar; the other choice, if any, a link at the
    // bottom.
    return Padding(
      padding: EdgeInsets.only(
        bottom: FloatingBarPlacement.buttonBottom(context),
      ),
      child: actions,
    );
  }

  /// [buttons] as the buttons of a step in a
  /// sheet: on a phone held upright the way on and the way back side by
  /// side, in the bottom bar of the sheet page ([SheetSlotAction.atBottom]),
  /// which stays put while the steps change; elsewhere the way on in the
  /// sheet's bar ([SheetSlotAction]) and the way back as a link. Without a
  /// bar: also for the left column of a sheet held sideways ([SheetSplit]).
  static Widget sheetActions(
    BuildContext context,
    List<DocumentFlowButton> buttons,
  ) {
    final primary = buttons.where((b) => b.style == .primary).firstOrNull;
    final secondary = buttons.where((b) => b.style != .primary).firstOrNull;
    String? label(DocumentFlowButton? b) =>
        b == null ? null : context.tr(b.labelKey);
    SheetAction? asAction(DocumentFlowButton? b) => b == null
        ? null
        : SheetAction(key: b.key, label: label(b)!, onTap: b.onPressed);
    if (SheetSlotAction.atBottom(context)) {
      return SheetSlotAction(
        action: asAction(primary),
        secondary: asAction(secondary),
      );
    }
    if (Sheet.actionInBar(context)) {
      return SheetSlotAction(
        action: asAction(primary),
        child: secondary == null
            ? const SizedBox.shrink()
            : Center(
                heightFactor: 1,
                child: TextLink(
                  key: secondary.key,
                  label: label(secondary)!,
                  onPressed: secondary.onPressed,
                ),
              ),
      );
    }
    return SheetActionRow(
      primaryKey: primary?.key,
      primaryLabel: label(primary),
      onPrimary: primary?.onPressed,
      secondaryKey: secondary?.key,
      secondaryLabel: label(secondary),
      onSecondary: secondary?.onPressed,
    );
  }
}

/// Title above a line of text on the document flow screens: the display face
/// of the redesign, in the colours of the app brightness (the same on a
/// sheet as on a page).
TextStyle documentFlowTitleStyle(YiviPalette palette) =>
    YiviPalette.forBrightness(palette.brightness).titleStep;

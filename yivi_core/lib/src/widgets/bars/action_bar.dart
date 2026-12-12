import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../buttons/pill_buttons.dart";
import "../feedback/spinner.dart";
import "bottom_bar_base.dart";

/// The buttons at the bottom of a page: one look everywhere. It floats
/// over the page with a fade above it, keeps clear of the home indicator
/// and the sides, and stacks its [actions] (the main one first) upright,
/// or puts them in a row when the screen is low (a phone held sideways).
/// [above] is a reason or a note over the buttons. Labels arrive
/// translated.
class ActionBar extends StatelessWidget {
  final List<Widget> actions;
  final Widget? above;

  const ActionBar({super.key, required this.actions, this.above});

  /// One main button: the red one, or a dark red one when it [danger]ously
  /// deletes something.
  ActionBar.single({
    super.key,
    required String label,
    required VoidCallback? onTap,
    bool danger = false,
  }) : above = null,
       actions = [primary(label: label, onTap: onTap, danger: danger)];

  /// The main button of a bar: red; dark red when it [danger]ously
  /// deletes something; neutral grey when going on is a risk ([neutral],
  /// with a [ButtonReason] above). [shortLabel] stands in for a [label]
  /// that does not fit; with [busy] a spinner turns in front of it.
  static Widget primary({
    required String label,
    required VoidCallback? onTap,
    bool danger = false,
    bool neutral = false,
    String? shortLabel,
    bool busy = false,
    Key? key = const Key("bottom_bar_primary"),
  }) => danger || neutral
      ? PillButton(
          key: key,
          label: label,
          onPressed: onTap,
          style: danger ? PillStyle.dangerFilled : PillStyle.neutral,
          size: PillSize.large,
        )
      : PrimaryPillButton(
          key: key,
          label: label,
          shortLabel: shortLabel,
          onPressed: onTap,
          leading: busy ? const Spinner.onButton() : null,
        );

  /// A plain text button under (or, sideways, before) the main one.
  static Widget secondary({
    required String label,
    required VoidCallback? onTap,
  }) => PillButton(
    key: const Key("bottom_bar_secondary"),
    label: label,
    onPressed: onTap,
    style: PillStyle.text,
    size: PillSize.large,
  );

  /// Lower than this, the buttons go in a row.
  static const double _rowBelow = 450;

  @override
  Widget build(BuildContext context) {
    final upright = MediaQuery.sizeOf(context).height > _rowBelow;
    final last = actions.lastOrNull;
    final endsWithText =
        upright &&
        (last is TextLink ||
            (last is PillButton && last.style == PillStyle.text));
    final buttons = upright || actions.length < 2
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: YiviSpace.x8,
            children: actions,
          )
        : Row(
            spacing: YiviSpace.x4,
            children: [for (final a in actions.reversed) Expanded(child: a)],
          );
    return BottomBarBase(
      // "Cancel" under the main button sits low, as on iOS.
      endsWithTextButton: endsWithText,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (above case final above?)
            Padding(
              padding: const EdgeInsets.only(bottom: YiviSpace.x12),
              child: above,
            ),
          // A bar of one button ends where every bar does.
          Padding(
            padding: const EdgeInsets.only(top: YiviSpace.x4),
            child: buttons,
          ),
        ],
      ),
    );
  }
}

/// Why the main button below is what it is (a party Yivi does not know, a
/// value that differs from what was asked): red and semibold, 20 high per
/// line; [size] 15 on a page, 14 in a sheet.
class ButtonReason extends StatelessWidget {
  final String text;

  /// The key of the text itself.
  final Key? textKey;
  final TextAlign textAlign;
  final double size;

  const ButtonReason(
    this.text, {
    super.key,
    this.textKey,
    this.textAlign = TextAlign.center,
    this.size = 15,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Text(
      text,
      key: textKey,
      textAlign: textAlign,
      style: palette
          .body(size, weight: FontWeight.w600)
          .copyWith(height: 20 / size, color: palette.errorText),
    );
  }
}

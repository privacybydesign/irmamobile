import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";

/// The app's one spinner. Its stroke follows its size, so a small one on a
/// button and a large one on a page look the same.
class Spinner extends StatelessWidget {
  /// The spinner's side; null fills the box it is given, 36 when unbounded.
  final double? size;

  /// The theme's progress colour unless given.
  final Color? color;

  /// A faint ring behind the arc, for a spinner that stands alone.
  final bool track;

  /// In the colour of the label of the button it is on.
  final bool _onButton;

  const Spinner({super.key, this.size, this.color, this.track = false})
    : _onButton = false;

  /// For on a pill button, in its label's colour: white on the red, the
  /// grey of the label on a button that is busy (and so not pressable),
  /// where white vanished into the light fill.
  const Spinner.onButton({super.key, this.size = 18})
    : color = null,
      track = false,
      _onButton = true;

  /// The stroke for a spinner [size] wide.
  static double _strokeFor(double size) => size < 16
      ? 2
      : size < 24
      ? 3
      : 3.5;

  @override
  Widget build(BuildContext context) {
    final spinner = CircularProgressIndicator(
      strokeWidth: _strokeFor(size ?? 36),
      color:
          color ??
          (_onButton
              ? ButtonLabelColor.maybeOf(context) ?? const Color(0xFFFFFFFF)
              : null),
      backgroundColor: track ? YiviPalette.of(context).outline : null,
    );
    final side = size;
    return side == null
        ? spinner
        : SizedBox.square(dimension: side, child: spinner);
  }
}

/// The colour of a button's label, for a [Spinner.onButton] beside it.
class ButtonLabelColor extends InheritedWidget {
  final Color color;

  const ButtonLabelColor({
    super.key,
    required this.color,
    required super.child,
  });

  static Color? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ButtonLabelColor>()?.color;

  @override
  bool updateShouldNotify(ButtonLabelColor oldWidget) =>
      color != oldWidget.color;
}

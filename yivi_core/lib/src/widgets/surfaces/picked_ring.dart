import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";

/// The red ring around the picked one of a few things (an e-mail card to
/// secure the app with, a card of the row on card details, the card open
/// beside the grid): a line of [width], [gap] off its [child], following the
/// child's corners ([radius]).
///
/// It is painted outside the child and takes no room, picked or not, so
/// nothing moves when another one is picked: the place around it leaves
/// [reach] free.
class PickedRing extends StatelessWidget {
  /// The room between the child and the line, and the line.
  static const gap = 3.0;
  static const width = 2.0;

  /// How far out of the child the ring comes.
  static const reach = gap + width;

  final bool selected;

  /// The corners of [child].
  final BorderRadius radius;
  final Widget child;

  const PickedRing({
    super.key,
    required this.selected,
    required this.radius,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          width: width,
          // The line from [gap] to [reach] out: 1 is right against the
          // child, every 2 more is one line further out.
          strokeAlign: BorderSide.strokeAlignOutside + 2 * gap / width,
          color: selected
              ? YiviPalette.of(context).primary
              : Colors.transparent,
        ),
      ),
    ),
    child: child,
  );
}

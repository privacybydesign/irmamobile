import "package:material_ui/material_ui.dart";

/// [child], still laid out, animated and holding its state while it is not
/// [visible]: only its room is there then, no picture, touch or words.
class HoldsRoom extends StatelessWidget {
  final bool visible;
  final Widget child;

  const HoldsRoom({super.key, this.visible = false, required this.child});

  @override
  Widget build(BuildContext context) => Visibility(
    visible: visible,
    maintainSize: true,
    maintainAnimation: true,
    maintainState: true,
    child: child,
  );
}

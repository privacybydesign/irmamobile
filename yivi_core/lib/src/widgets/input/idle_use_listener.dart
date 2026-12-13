import "package:material_ui/material_ui.dart";

/// Tells [onUse] about every pointer that goes down anywhere under it,
/// without taking part in the gesture arena, and about scrolling with a mouse
/// wheel or a trackpad, which moves no pointer down.
class IdleUseListener extends StatelessWidget {
  final VoidCallback onUse;
  final Widget child;

  const IdleUseListener({super.key, required this.onUse, required this.child});

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => onUse(),
    onPointerSignal: (_) => onUse(),
    onPointerPanZoomStart: (_) => onUse(),
    child: child,
  );
}

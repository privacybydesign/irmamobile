import "package:material_ui/material_ui.dart";

/// [actions] (the main one first) side by side, equally wide, the main one
/// at the end.
class ButtonRow extends StatelessWidget {
  final List<Widget> actions;
  final double gap;

  const ButtonRow({super.key, required this.actions, required this.gap});

  @override
  Widget build(BuildContext context) => Row(
    spacing: gap,
    children: [for (final a in actions.reversed) Expanded(child: a)],
  );
}

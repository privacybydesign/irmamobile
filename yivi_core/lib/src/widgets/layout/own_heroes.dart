import "package:material_ui/material_ui.dart";

/// Lets heroes fly between the pages of the [Navigator] in [child]: one
/// inside a route gets no hero controller of its own.
///
/// The controller is one for as long as this is there. Made anew on every
/// build, a rebuild between a page coming in and the frame after it would
/// take the navigator from the controller that is about to start the flight,
/// and nothing would fly.
class OwnHeroes extends StatefulWidget {
  final Widget child;

  const OwnHeroes({super.key, required this.child});

  @override
  State<OwnHeroes> createState() => _OwnHeroesState();
}

class _OwnHeroesState extends State<OwnHeroes> {
  final _heroes = MaterialApp.createMaterialHeroController();

  @override
  void dispose() {
    _heroes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      HeroControllerScope(controller: _heroes, child: widget.child);
}

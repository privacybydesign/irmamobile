import "package:flutter/widgets.dart";

/// The setting "Card movement" (Settings): when it is off, cards no longer
/// move between places. They are simply where they belong: no flights from
/// one screen to the next, no card opening out of the Data tab, no cards
/// flying into the requestor's logo after sharing. Set from the stored
/// preference by the app ([cardMovementEffectProvider]).
abstract final class CardMovement {
  /// The cards stand still.
  static final ValueNotifier<bool> off = ValueNotifier(false);

  /// Whether cards stand still in [context]: the setting is off, or the
  /// system asks for less motion.
  static bool stillIn(BuildContext context) =>
      off.value || MediaQuery.disableAnimationsOf(context);
}

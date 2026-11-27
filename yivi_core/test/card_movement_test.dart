import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/providers/app_effects.dart";
import "package:yivi_core/src/providers/preferences_provider.dart";
import "package:yivi_core/src/widgets/flight/card_movement.dart";

import "support/onboarding_v2_harness.dart";

void main() {
  test("the Card movement setting switches cards still and back", () async {
    final preferences = await freshPreferences();
    final container = ProviderContainer(
      overrides: [preferencesProvider.overrideWithValue(preferences)],
    );
    addTearDown(container.dispose);
    addTearDown(() => CardMovement.off.value = false);

    // On by default: cards move.
    expect(preferences.cardMovement.value, isTrue);
    container.read(cardMovementEffectProvider);
    await Future<void>.delayed(Duration.zero);
    expect(CardMovement.off.value, isFalse);

    await preferences.cardMovement.set(false);
    await Future<void>.delayed(Duration.zero);
    expect(CardMovement.off.value, isTrue);

    await preferences.cardMovement.set(true);
    await Future<void>.delayed(Duration.zero);
    expect(CardMovement.off.value, isFalse);
  });
}

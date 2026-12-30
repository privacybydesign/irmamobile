import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/providers/pane_selection_provider.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/providers/wallet_hold_provider.dart";

import "helpers/credential_factory.dart";

void main() {
  final old = testCredential(type: "pbdf.pbdf.email", hash: "old", name: "E");
  final fresh = testCredential(
    type: "pbdf.pbdf.ticket",
    hash: "new",
    name: "T",
  );

  test("a card added during a hold stays out until the release", () {
    var wallet = [old];
    final container = ProviderContainer(
      overrides: [walletCardsProvider.overrideWith((ref) => wallet)],
    );
    addTearDown(container.dispose);

    container.read(walletHoldProvider.notifier).hold();
    wallet = [fresh, old];
    container.invalidate(walletCardsProvider);
    final shownAtHold = container.read(walletHoldProvider);
    expect(withoutHeldCards(wallet, shownAtHold), [old]);
    // The detail pane does not open it either.
    expect(container.read(dataPaneCardProvider), "old");

    container.read(walletHoldProvider.notifier).release();
    expect(
      withoutHeldCards(wallet, container.read(walletHoldProvider)),
      wallet,
    );
    expect(container.read(dataPaneCardProvider), "new");
  });
}

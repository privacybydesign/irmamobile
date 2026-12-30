import "package:flutter_riverpod/flutter_riverpod.dart";

import "../models/credential.dart";
import "wallet_cards_provider.dart";

/// Keeps cards that are being added in a sheet out of the Data tab behind
/// it: from the moment adding is confirmed until the sheet goes, when the
/// new card flies from "Success" into the list. The state is the cards
/// that were in the app when the hold began (their hashes); null: nothing
/// is held.
class WalletHold extends Notifier<Set<String>?> {
  @override
  Set<String>? build() => null;

  /// Holds back every card that is not in the app now.
  void hold() =>
      state = {for (final c in ref.read(walletCardsProvider)) c.hash};

  /// Shows every card again.
  void release() {
    if (ref.mounted && state != null) state = null;
  }
}

final walletHoldProvider = NotifierProvider<WalletHold, Set<String>?>(
  WalletHold.new,
);

/// [cards] without the ones held back: only those in [shownAtHold], the
/// state of [WalletHold].
List<Credential> withoutHeldCards(
  List<Credential> cards,
  Set<String>? shownAtHold,
) => shownAtHold == null
    ? cards
    : [...cards.where((c) => shownAtHold.contains(c.hash))];

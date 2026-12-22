/// The date a card expires on. Whether that is past or near is not decided
/// here: irmago says so on the card (`Credential.expired`, `expiresSoon`).
class CardExpiryDate {
  final DateTime? dateTime;

  CardExpiryDate(this.dateTime);

  static CardExpiryDate fromUnix(int secondsSinceEpoch) {
    return CardExpiryDate(
      DateTime.fromMillisecondsSinceEpoch(secondsSinceEpoch * 1000),
    );
  }
}

import "package:flutter_test/flutter_test.dart";
import "package:vcmrtd/vcmrtd.dart";
import "package:yivi_core/src/models/mrz.dart";

ScannedIdCardMrz _card({
  String documentNumber = "AB1234567",
  DocumentType documentType = DocumentType.identityCard,
}) => ScannedIdCardMrz(
  documentNumber: documentNumber,
  countryCode: "NLD",
  dateOfBirth: DateTime(1990, 1, 1),
  dateOfExpiry: DateTime(2030, 12, 31),
  documentType: documentType,
);

ScannedPassportMrz _passport() => ScannedPassportMrz(
  documentNumber: "AB1234567",
  countryCode: "NLD",
  dateOfBirth: DateTime(1990, 1, 1),
  dateOfExpiry: DateTime(2030, 12, 31),
);

void main() {
  // The document readers are kept per scanned MRZ, so two objects with the
  // same details have to be equal to share a reader.
  group("ScannedIdCardMrz", () {
    test("two readings with the same details are equal", () {
      expect(_card(), _card());
      expect(_card().hashCode, _card().hashCode);
    });

    test("another document number is another card", () {
      expect(_card(), isNot(_card(documentNumber: "AB7654321")));
    });

    test("a residence permit is not an ID card with the same details", () {
      expect(_card(), isNot(_card(documentType: DocumentType.residencePermit)));
    });

    test("a passport with the same details is not a card", () {
      expect(_card(), isNot(_passport()));
      expect(_passport(), isNot(_card()));
    });
  });

  test("two passport readings with the same details are equal", () {
    expect(_passport(), _passport());
    expect(_passport().hashCode, _passport().hashCode);
  });
}

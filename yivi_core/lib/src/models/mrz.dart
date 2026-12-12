import "package:mrz_parser/mrz_parser.dart";
import "package:vcmrtd/vcmrtd.dart";

sealed class ScannedMrz {
  final String documentNumber;
  final String countryCode;
  final DocumentType documentType;

  ScannedMrz({
    required this.documentNumber,
    required this.countryCode,
    required this.documentType,
  });
}

/// The MRZ of a document that unlocks its chip with the holder's dates (an
/// ID card or a passport).
sealed class ScannedDatedMrz extends ScannedMrz {
  final DateTime dateOfBirth;
  final DateTime dateOfExpiry;

  ScannedDatedMrz({
    required super.documentNumber,
    required super.countryCode,
    required super.documentType,
    required this.dateOfBirth,
    required this.dateOfExpiry,
  });
}

/// The MRZ of a card in ID-card format (TD1): an ID card or, with
/// [documentType] residencePermit, a residence permit. Both read the same way,
/// but they are issued as different credentials.
class ScannedIdCardMrz extends ScannedDatedMrz {
  ScannedIdCardMrz({
    required super.documentNumber,
    required super.countryCode,
    required super.dateOfBirth,
    required super.dateOfExpiry,
    super.documentType = .identityCard,
  }) : assert(
         documentType == .identityCard || documentType == .residencePermit,
       );

  factory ScannedIdCardMrz.fromMRZResult(
    PassportMrzResult mrz, {
    DocumentType documentType = .identityCard,
  }) {
    return ScannedIdCardMrz(
      documentNumber: mrz.documentNumber,
      countryCode: mrz.countryCode,
      dateOfBirth: mrz.birthDate,
      dateOfExpiry: mrz.expiryDate,
      documentType: documentType,
    );
  }

  factory ScannedIdCardMrz.fromManualEntry({
    required String documentNumber,
    required DateTime dateOfBirth,
    required DateTime dateOfExpiry,
    String countryCode = "",
    DocumentType documentType = .identityCard,
  }) {
    return ScannedIdCardMrz(
      documentNumber: documentNumber,
      countryCode: countryCode,
      dateOfBirth: dateOfBirth,
      dateOfExpiry: dateOfExpiry,
      documentType: documentType,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScannedPassportMrz &&
          dateOfBirth == other.dateOfBirth &&
          dateOfExpiry == other.dateOfExpiry &&
          documentNumber == other.documentNumber &&
          documentType == other.documentType;

  @override
  int get hashCode =>
      Object.hash(dateOfBirth, dateOfExpiry, documentNumber, documentType);
}

class ScannedPassportMrz extends ScannedDatedMrz {
  ScannedPassportMrz({
    required super.documentNumber,
    required super.countryCode,
    required super.dateOfBirth,
    required super.dateOfExpiry,
  }) : super(documentType: .passport);

  factory ScannedPassportMrz.fromMRZResult(PassportMrzResult mrz) {
    return ScannedPassportMrz(
      documentNumber: mrz.documentNumber,
      countryCode: mrz.countryCode,
      dateOfBirth: mrz.birthDate,
      dateOfExpiry: mrz.expiryDate,
    );
  }

  factory ScannedPassportMrz.fromManualEntry({
    required String documentNumber,
    required DateTime dateOfBirth,
    required DateTime dateOfExpiry,
    String countryCode =
        "", // TODO: Get country code from manual entry screen as well
  }) {
    return ScannedPassportMrz(
      documentNumber: documentNumber,
      countryCode: countryCode,
      dateOfBirth: dateOfBirth,
      dateOfExpiry: dateOfExpiry,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScannedPassportMrz &&
          dateOfBirth == other.dateOfBirth &&
          dateOfExpiry == other.dateOfExpiry &&
          documentNumber == other.documentNumber &&
          documentType == other.documentType;

  @override
  int get hashCode =>
      Object.hash(dateOfBirth, dateOfExpiry, documentNumber, documentType);
}

class ScannedDrivingLicenceMrz extends ScannedMrz {
  final String version;
  final String randomData;
  final String configuration;

  ScannedDrivingLicenceMrz({
    required super.documentNumber,
    required super.countryCode,
    required this.version,
    required this.randomData,
    required this.configuration,
  }) : super(documentType: .drivingLicence);

  factory ScannedDrivingLicenceMrz.fromMRZResult(DrivingLicenceMrzResult mrz) {
    return ScannedDrivingLicenceMrz(
      documentNumber: mrz.documentNumber,
      countryCode: mrz.countryCode,
      version: mrz.version,
      randomData: mrz.randomData,
      configuration: mrz.configuration,
    );
  }

  factory ScannedDrivingLicenceMrz.fromManualEntry({
    required String mrzString,
  }) {
    final parsed = DrivingLicenceMrzParser().parse([mrzString]);
    return ScannedDrivingLicenceMrz.fromMRZResult(parsed);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScannedDrivingLicenceMrz &&
          version == other.version &&
          randomData == other.randomData &&
          configuration == other.configuration &&
          documentNumber == other.documentNumber &&
          documentType == other.documentType;

  @override
  int get hashCode => Object.hash(
    version,
    randomData,
    configuration,
    documentNumber,
    documentType,
  );
}

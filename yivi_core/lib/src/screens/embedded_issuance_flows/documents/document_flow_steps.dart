import "package:material_ui/material_ui.dart";
import "package:mrz_parser/mrz_parser.dart";
import "package:vcmrtd/vcmrtd.dart";

import "../../../models/mrz.dart";
import "driving_licence_mrz_manual_entry_screen.dart";
import "passport_mrz_manual_entry_screen.dart";

/// The steps of adding a document (passport, ID card, driving licence) that
/// are pages of their own in the sheet (see `DocumentSheetStep`), without a
/// bar of their own; the others are states of the stage
/// (`DocumentScanHost`).
abstract final class DocumentFlowSteps {
  /// How the camera reads [type]'s machine readable lines: the parser,
  /// and what it read as the details of the document.
  static (MrzParser, ScannedMrz Function(MrzResult)) mrzReader(
    DocumentType type,
  ) => switch (type) {
    .drivingLicence => (
      DrivingLicenceMrzParser(),
      (r) =>
          ScannedDrivingLicenceMrz.fromMRZResult(r as DrivingLicenceMrzResult),
    ),
    .passport => (
      PassportMrzParser(),
      (r) => ScannedPassportMrz.fromMRZResult(r as PassportMrzResult),
    ),
    // A residence permit is a card in ID-card format too.
    .identityCard || .residencePermit => (
      IdCardMrzParser(),
      (r) => ScannedIdCardMrz.fromMRZResult(
        r as PassportMrzResult,
        documentType: type,
      ),
    ),
  };

  /// Typing the MRZ details in; [onRead] gets them.
  static Widget manualEntry(
    DocumentType type, {
    required ValueChanged<ScannedMrz> onRead,
  }) {
    if (type == .drivingLicence) {
      return DrivingLicenceMrzManualEntryScreen(
        onContinue: (r) => onRead(ScannedDrivingLicenceMrz.fromMRZResult(r)),
      );
    }
    return PassportMrzManualEntryScreen(
      documentType: type,
      onContinue: (data) => onRead(
        type == .passport
            ? ScannedPassportMrz.fromManualEntry(
                documentNumber: data.documentNr,
                dateOfBirth: data.dateOfBirth,
                dateOfExpiry: data.expiryDate,
              )
            : ScannedIdCardMrz.fromManualEntry(
                documentNumber: data.documentNr,
                dateOfBirth: data.dateOfBirth,
                dateOfExpiry: data.expiryDate,
                documentType: type,
              ),
      ),
    );
  }
}

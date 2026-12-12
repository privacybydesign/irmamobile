import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:vcmrtd/internal.dart";
import "package:vcmrtd/vcmrtd.dart";

import "../models/mrz.dart";

/// The reader of a passport's or ID card's chip (they share their data
/// groups, so one parser): PACE always, and BAC as well when [bac].
DocumentReader<PassportData> _passportLikeReader(
  ScannedDatedMrz mrz, {
  required bool bac,
}) {
  final nfc = NfcProvider();
  final dgReader = DataGroupReader(
    nfc,
    DF1.PassportAID,
    bacAccessKey: bac
        ? DBAKey(mrz.documentNumber, mrz.dateOfBirth, mrz.dateOfExpiry)
        : null,
    paceAccessKey: DBAKey(
      mrz.documentNumber,
      mrz.dateOfBirth,
      mrz.dateOfExpiry,
      paceMode: true,
    ),
  );
  return DocumentReader(
    documentParser: PassportParser(),
    dataGroupReader: dgReader,
    nfc: nfc,
    config: DocumentReaderConfig(
      readIfAvailable: {.dg1, .dg2, .dg11, .dg15},
      // The NFC screen offers a button to carry on when iOS ends the session.
      askToResumeAfterSessionEnded: true,
    ),
  );
}

final idCardReaderProvider = NotifierProvider.autoDispose
    .family<
      DocumentReader<PassportData>,
      DocumentReaderState,
      ScannedIdCardMrz
    >((mrz) => _passportLikeReader(mrz, bac: false)); // ID cards: PACE only

final passportReaderProvider = NotifierProvider.autoDispose
    .family<
      DocumentReader<PassportData>,
      DocumentReaderState,
      ScannedPassportMrz
    >((mrz) => _passportLikeReader(mrz, bac: true));

final drivingLicenceReaderProvider = NotifierProvider.autoDispose
    .family<
      DocumentReader<DrivingLicenceData>,
      DocumentReaderState,
      ScannedDrivingLicenceMrz
    >((mrz) {
      final nfc = NfcProvider();
      final AccessKey accessKey;
      final bool enableBac;
      if (mrz.version == "1") {
        accessKey = BapKey(
          "${mrz.configuration}${mrz.countryCode}${mrz.version}${mrz.documentNumber}${mrz.randomData}",
        );
        enableBac = true;
      } else {
        accessKey = CanKey(mrz.documentNumber, .drivingLicence);
        enableBac = false;
      }

      final dgReader = DataGroupReader(
        nfc,
        DF1.DriverAID,
        bacAccessKey: enableBac ? accessKey : null,
        paceAccessKey: accessKey,
      );
      final parser = DrivingLicenceParser(failDg1CategoriesGracefully: true);
      final docReader = DocumentReader(
        documentParser: parser,
        dataGroupReader: dgReader,
        nfc: nfc,
        config: DocumentReaderConfig(
          // Skipping DG5 due to bad signature image quality
          readIfAvailable: {.dg1, .dg6, .dg11, .dg12, .dg13},
          // The NFC screen offers a button to carry on when iOS ends the session.
          askToResumeAfterSessionEnded: true,
        ),
      );

      return docReader;
    });

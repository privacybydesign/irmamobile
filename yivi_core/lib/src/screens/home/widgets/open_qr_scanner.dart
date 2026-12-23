import "package:material_ui/material_ui.dart";

import "../../../widgets/sheet/sheet.dart";
import "../../scanner/lock_scanner_sheet.dart";

/// Opens the QR scanner as a sheet on whichever Navigator owns [context]
/// (on a tablet the app's sheet is a dialog in the middle): the lock
/// overlay's own when the app is locked, the app's when it is not. The
/// sheet asks for the camera itself, and goes on after the scan
/// ([LockScannerSheet]): the PIN when the app is locked, and an issuance in
/// the same sheet; anything else closes it and opens as it always does.
Future<void> openQrCodeScanner(BuildContext context) => showSheet<void>(
  context: context,
  compactOnTablet: true,
  builder: (_) => const LockScannerSheet(),
);

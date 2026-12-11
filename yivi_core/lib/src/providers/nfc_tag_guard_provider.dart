import "package:flutter_riverpod/flutter_riverpod.dart";

import "../util/nfc_tag_guard.dart";

final nfcTagGuardProvider = Provider<NfcTagGuard>(
  (ref) => NfcTagGuard.instance,
);

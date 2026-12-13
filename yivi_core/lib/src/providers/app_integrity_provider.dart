import "package:flutter_riverpod/flutter_riverpod.dart";

import "../platform/app_integrity.dart";

final appIntegrityProvider = Provider<AppIntegrity>(
  (ref) => RealAppIntegrity(),
);

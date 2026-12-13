import "package:flutter_riverpod/flutter_riverpod.dart";

import "../platform/device_security.dart";

final deviceSecurityProvider = Provider<DeviceSecurity>(
  (ref) => RealDeviceSecurity(),
);

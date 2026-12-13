import "package:flutter_riverpod/flutter_riverpod.dart";

import "../platform/rooted_device_detector.dart";

final rootedDeviceDetectorProvider = Provider<RootedDeviceDetector>(
  (ref) => RealRootedDeviceDetector(),
);

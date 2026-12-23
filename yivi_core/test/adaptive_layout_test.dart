import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/util/adaptive_layout.dart";

import "support/devices.dart";

void main() {
  // (window, tablet, phone sideways, wide)
  const cases = <(String, Size, bool, bool, bool)>[
    ("an upright phone", iphone16Pro, false, false, false),
    ("a phone sideways", iphone16ProSideways, false, true, true),
    ("a large phone sideways", iphone17ProMaxSideways, false, true, true),
    ("an unfolded phone sideways", unfoldedSideways, false, true, true),
    ("a small tablet upright", ipadMini, true, false, true),
    ("a tablet upright", ipadAir, true, false, true),
    ("a tablet sideways", ipadAirSideways, true, false, true),
    ("a large tablet upright", ipadPro13, true, false, true),
  ];

  for (final (name, size, tablet, sideways, wide) in cases) {
    testWidgets("$name is told by its short side", (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      late BuildContext context;
      await tester.pumpWidget(
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      );

      expect(isTabletWindow(context), tablet);
      expect(usePhoneLandscape(context), sideways);
      expect(isWideWindow(context), wide);
      expect(useFormSheet(context), tablet);
      expect(useHomePanes(context), wide);
    });
  }
}

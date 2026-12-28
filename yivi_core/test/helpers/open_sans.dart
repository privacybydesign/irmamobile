import "dart:io";

import "package:flutter/services.dart";

/// Loads the font of the app, in place of the test font whose letters are all
/// one square wide, for tests that measure whether a text fits.
Future<void> loadOpenSans() async {
  for (final family in ["Open Sans", "packages/yivi_core/Open Sans"]) {
    final loader = FontLoader(family);
    for (final weight in ["Regular", "SemiBold", "Bold"]) {
      final file = File("fonts/open-sans/OpenSans-$weight.ttf");
      loader.addFont(
        Future.value(ByteData.view(file.readAsBytesSync().buffer)),
      );
    }
    await loader.load();
  }
}

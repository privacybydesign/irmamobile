import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

/// A widget test run on iOS only.
void iosTest(String description, WidgetTesterCallback body, {bool? skip}) =>
    testWidgets(
      description,
      body,
      skip: skip,
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

/// A widget test run on Android only.
void androidTest(String description, WidgetTesterCallback body) => testWidgets(
  description,
  body,
  variant: TargetPlatformVariant.only(TargetPlatform.android),
);

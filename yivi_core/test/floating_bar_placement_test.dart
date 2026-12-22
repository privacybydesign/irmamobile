import "dart:ui" show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/screens/home/widgets/system_navigation_bar.dart";
import "package:yivi_core/src/widgets/bars/floating_bar_placement.dart";

/// Measures [FloatingBarPlacement] on [platform] with the given insets.
Future<T> _measure<T>(
  WidgetTester tester, {
  required TargetPlatform platform,
  required EdgeInsets viewPadding,
  EdgeInsets gestures = EdgeInsets.zero,
  required T Function(BuildContext context) read,
}) async {
  late T value;
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        viewPadding: viewPadding,
        padding: viewPadding,
        systemGestureInsets: gestures,
      ),
      child: Theme(
        data: ThemeData(platform: platform),
        child: Builder(
          builder: (context) {
            value = read(context);
            return const SizedBox();
          },
        ),
      ),
    ),
  );
  return value;
}

void main() {
  // Measured on an Android 16 emulator (Medium Phone).
  const buttonsInset = EdgeInsets.only(top: 24, bottom: 48);
  const gestureInset = EdgeInsets.only(top: 24, bottom: 24);
  const gestureSides = EdgeInsets.only(left: 29.7, right: 29.7, bottom: 32);

  testWidgets("Android with buttons: their room at the bottom", (tester) async {
    final buttons = await _measure(
      tester,
      platform: TargetPlatform.android,
      viewPadding: buttonsInset,
      read: FloatingBarPlacement.buttonsInset,
    );
    expect(buttons, const EdgeInsets.only(bottom: 48));
  });

  testWidgets("Android with buttons, sideways: their room at the side, "
      "not the cutout's", (tester) async {
    late EdgeInsets buttons;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(900, 400),
          // The buttons left (48), the camera right (30).
          viewPadding: EdgeInsets.only(left: 48, right: 30),
          displayFeatures: [
            DisplayFeature(
              bounds: Rect.fromLTRB(870, 180, 900, 220),
              type: DisplayFeatureType.cutout,
              state: DisplayFeatureState.unknown,
            ),
          ],
        ),
        child: Theme(
          data: ThemeData(platform: TargetPlatform.android),
          child: Builder(
            builder: (context) {
              buttons = FloatingBarPlacement.buttonsInset(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(buttons, const EdgeInsets.only(left: 48));
  });

  // Inside the app the buttons' room is out of the insets
  // (SystemNavigationBarStyle): the placement is that of a screen without.
  testWidgets("Above the buttons: 16, a text button 8", (tester) async {
    Future<double> read(double Function(BuildContext) f) => _measure(
      tester,
      platform: TargetPlatform.android,
      viewPadding: const EdgeInsets.only(top: 24),
      read: f,
    );
    expect(await read(FloatingBarPlacement.buttonBottom), 16);
    expect(
      await read((c) => FloatingBarPlacement.buttonBottom(c, text: true)),
      8,
    );
  });

  testWidgets("Android with gestures: as before", (tester) async {
    Future<double> read(double Function(BuildContext) f) => _measure(
      tester,
      platform: TargetPlatform.android,
      viewPadding: gestureInset,
      gestures: gestureSides,
      read: f,
    );
    expect(
      await _measure(
        tester,
        platform: TargetPlatform.android,
        viewPadding: gestureInset,
        gestures: gestureSides,
        read: FloatingBarPlacement.buttonsInset,
      ),
      EdgeInsets.zero,
    );
    expect(await read(FloatingBarPlacement.buttonBottom), 29);
    expect(
      await read((c) => FloatingBarPlacement.buttonBottom(c, text: true)),
      24,
    );
    expect(await read(FloatingBarPlacement.tabBarBottom), 32);
  });

  testWidgets("The app ends where the buttons begin", (tester) async {
    late MediaQueryData inside;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(400, 800),
          viewPadding: buttonsInset,
          padding: EdgeInsets.only(top: 24),
          // A keyboard of 300, the buttons' 48 in it.
          viewInsets: EdgeInsets.only(bottom: 300),
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Theme(
            data: ThemeData(platform: TargetPlatform.android),
            child: SystemNavigationBarStyle(
              child: Builder(
                builder: (context) {
                  inside = MediaQuery.of(context);
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      ),
    );
    expect(inside.size, const Size(400, 752));
    expect(inside.viewPadding, const EdgeInsets.only(top: 24));
    expect(inside.viewInsets.bottom, 252);
    final app = tester.getRect(find.byType(SizedBox));
    expect(
      app.bottom,
      tester.getRect(find.byType(SystemNavigationBarStyle)).bottom - 48,
    );
    expect(find.byKey(const Key("navigation_buttons_band")), findsOneWidget);
  });

  testWidgets("iOS never counts as button navigation", (tester) async {
    final buttons = await _measure(
      tester,
      platform: TargetPlatform.iOS,
      viewPadding: const EdgeInsets.only(top: 62, bottom: 34),
      read: FloatingBarPlacement.buttonsInset,
    );
    expect(buttons, EdgeInsets.zero);
  });
}

import "package:flutter_i18n/flutter_i18n_delegate.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/routing/adaptive_page.dart";
import "package:yivi_core/src/theme/theme.dart";
import "package:yivi_core/src/theme/yivi_corners.dart";
import "package:yivi_core/src/widgets/bars/app_bar.dart";
import "package:yivi_core/src/widgets/buttons/close_button.dart";
import "package:yivi_core/src/widgets/feedback/app_toast.dart";
import "package:yivi_core/src/widgets/feedback/dialog.dart";
import "package:yivi_core/src/widgets/feedback/status_body.dart";
import "package:yivi_core/src/widgets/feedback/status_screen.dart";

import "helpers/test_translation_loader.dart";
import "support/devices.dart";
import "support/pump_translated.dart";

/// The app around [home], in [mode], with a navigator for pushing pages.
Widget _app({
  required Widget home,
  ThemeMode mode = ThemeMode.light,
  GlobalKey<NavigatorState>? navigatorKey,
}) => YiviTheme(
  builder: (context) => MaterialApp(
    navigatorKey: navigatorKey,
    theme: YiviTheme.variantsOf(context).data.themeData,
    darkTheme: YiviTheme.variantsOf(context).darkData.themeData,
    themeMode: mode,
    localizationsDelegates: [
      FlutterI18nDelegate(
        translationLoader: TestTranslationLoader(
          basePath: "assets/locales",
          forcedLocale: const Locale("en", "US"),
        ),
      ),
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: home,
  ),
);

void _setWindow(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

void main() {
  group("YiviTheme", () {
    testWidgets("hands out the dark variant under a dark theme", (
      tester,
    ) async {
      late YiviThemeData seen;
      await pumpTranslated(
        tester,
        _app(
          mode: ThemeMode.dark,
          home: Builder(
            builder: (context) {
              seen = YiviTheme.of(context);
              return const SizedBox();
            },
          ),
        ),
      );

      expect(seen.isDark, isTrue);
      expect(seen.backgroundPrimary, const Color(0xFF000000));
      // Text on a red fill stays white in both variants.
      expect(seen.onPrimary, Colors.white);
    });
  });

  group("showConfirmDialog", () {
    testWidgets("has the dialog's keys and returns the choice", (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await pumpTranslated(
        tester,
        _app(navigatorKey: navigator, home: const SizedBox()),
      );

      final result = showConfirmDialog(
        navigator.currentContext!,
        titleKey: "ui.confirm",
        messageKey: "ui.cancel",
        destructive: true,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key("dialog")), findsOneWidget);
      expect(find.byKey(const Key("dialog_title")), findsOneWidget);
      expect(find.byKey(const Key("dialog_cancel_button")), findsOneWidget);

      await tester.tap(find.byKey(const Key("dialog_confirm_button")));
      await tester.pumpAndSettle();
      expect(await result, isTrue);
    });
  });

  group("StatusScreen", () {
    testWidgets("settles: the disc pulses a few times and rests", (
      tester,
    ) async {
      await pumpTranslated(
        tester,
        _app(
          home: const StatusScreen(
            body: StatusBody(
              title: "Confirm",
              message: "Cancel",
              icon: Icons.warning_amber_rounded,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text("Confirm"), findsOneWidget);
    });
  });

  group("StatusBody", () {
    for (final (name, size, sideways) in [
      ("upright", iphone14, false),
      ("phone sideways", iphone14Sideways, true),
      ("unfolded phone sideways", unfoldedSideways, true),
      ("tablet upright", ipadAir, false),
      ("tablet sideways", ipadAirSideways, true),
    ]) {
      testWidgets("$name: the disc ${sideways ? "beside" : "above"} the "
          "title", (tester) async {
        _setWindow(tester, size);
        await pumpTranslated(
          tester,
          _app(
            home: const Scaffold(
              body: StatusBody(
                title: "Update required",
                message: "Update Yivi to keep using it.",
                icon: Icons.system_update_rounded,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final disc = tester.getRect(find.byIcon(Icons.system_update_rounded));
        final title = tester.getRect(find.text("Update required"));
        if (sideways) {
          expect(disc.right, lessThan(title.left));
        } else {
          expect(disc.bottom, lessThan(title.top));
        }
      });
    }
  });

  group("YiviAppBar", () {
    Future<Rect> closeIn(WidgetTester tester, FakeViewPadding padding) async {
      _setWindow(tester, unfoldedSideways);
      tester.view.padding = padding;
      await pumpTranslated(
        tester,
        _app(
          home: Scaffold(
            appBar: YiviAppBar(
              titleString: "",
              edgeActions: true,
              actions: [YiviCloseButton(onTap: () {})],
            ),
            body: const SizedBox.shrink(),
          ),
        ),
      );
      return tester.getRect(find.byType(YiviCloseButton));
    }

    testWidgets("a corner close button stays clear of a side panel", (
      tester,
    ) async {
      final close = await closeIn(tester, unfoldedSidewaysInsets);
      expect(close.right, 951 - 84 - 16);
    });

    testWidgets("a corner close button uses the corner beside the Dynamic "
        "Island", (tester) async {
      final close = await closeIn(tester, iphoneSidewaysInsets);
      // Clear of the screen's rounded corner.
      expect(close.right, 951 - 24);
      expect(close.top, 24);
    });
  });

  group("AdaptivePage", () {
    Future<GlobalKey<NavigatorState>> pumpHome(WidgetTester tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await pumpTranslated(
        tester,
        _app(
          navigatorKey: navigator,
          home: const Scaffold(body: Text("home")),
        ),
      );
      return navigator;
    }

    void push(
      GlobalKey<NavigatorState> navigator,
      String text, {
      PresentationMode mode = PresentationMode.sheet,
    }) {
      navigator.currentState!.push(
        AdaptivePage<void>(
          name: text,
          mode: mode,
          child: Scaffold(body: Text(text, key: Key(text))),
        ).createRoute(navigator.currentContext!),
      );
    }

    testWidgets("is a form sheet over the app on a tablet", (tester) async {
      _setWindow(tester, ipadAirSideways);
      final navigator = await pumpHome(tester);

      push(navigator, "settings");
      await tester.pumpAndSettle();

      final sheet = tester.getRect(_sheetFrame.last);
      // As every sheet on a tablet: 540 wide, at most 85% of the window.
      expect(sheet.size, const Size(540, 820 * 0.85));
      expect(sheet.center, const Offset(590, 410));
      // The app stays visible behind the sheet.
      expect(find.text("home"), findsOneWidget);
    });

    testWidgets("centres the sheet in the safe area, clear of a side panel", (
      tester,
    ) async {
      // A tablet held sideways with a panel down the right side.
      _setWindow(tester, ipadAirSideways);
      tester.view.padding = unfoldedSidewaysInsets;
      final navigator = await pumpHome(tester);

      push(navigator, "settings");
      await tester.pumpAndSettle();

      final sheet = tester.getRect(_sheetFrame.last);
      expect(sheet.right, lessThanOrEqualTo(1180 - 84 - 24));
      expect(sheet.center.dx, closeTo((1180 - 84) / 2, 0.5));
    });

    testWidgets("gives a full-screen state the whole window on an unfolded "
        "phone held sideways", (tester) async {
      _setWindow(tester, unfoldedSideways);
      tester.view.padding = unfoldedSidewaysInsets;
      final navigator = await pumpHome(tester);

      push(navigator, "pin", mode: PresentationMode.full);
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(Scaffold).last).width, 951);
    });

    testWidgets("a sheet from a sheet uses the same frame", (tester) async {
      _setWindow(tester, ipadAirSideways);
      final navigator = await pumpHome(tester);

      push(navigator, "settings");
      await tester.pumpAndSettle();
      push(navigator, "language");
      await tester.pumpAndSettle();

      final frames = tester.widgetList(_sheetFrame).length;
      expect(frames, 2);
      expect(
        tester.getRect(find.byKey(const Key("language"))).left,
        greaterThanOrEqualTo(320),
      );
    });

    testWidgets("fills the window on a phone", (tester) async {
      _setWindow(tester, iphone14);
      final navigator = await pumpHome(tester);

      push(navigator, "settings");
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(Scaffold).last), iphone14);
    });

    testWidgets("is a centred column for full-screen states on an upright "
        "tablet", (tester) async {
      // A 13" iPad held upright: from 900 wide.
      _setWindow(tester, ipadPro13);
      final navigator = await pumpHome(tester);

      push(navigator, "pin", mode: PresentationMode.full);
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(Scaffold).last).width, 560);
      expect(find.text("home"), findsNothing);
    });

    testWidgets("gives full-screen states the whole window when wider than "
        "high, to lay out sideways", (tester) async {
      _setWindow(tester, ipadAirSideways);
      final navigator = await pumpHome(tester);

      push(navigator, "pin", mode: PresentationMode.full);
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(Scaffold).last).width, 1180);
      expect(find.text("home"), findsNothing);
    });
  });

  testWidgets("showAppToast shows the message", (tester) async {
    late BuildContext context;
    await pumpTranslated(
      tester,
      _app(
        home: Scaffold(
          body: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    );

    showAppToast(context, "You have been logged out");
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text("You have been logged out"), findsOneWidget);
  });
}

/// The clip of a tablet sheet's frame.
final _sheetFrame = find.byWidgetPredicate(
  (w) =>
      w is ClipRRect &&
      w.borderRadius ==
          const BorderRadius.all(Radius.circular(YiviCorners.sheet)),
);

import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/pref.dart";
import "package:yivi_core/src/providers/preferences_provider.dart";
import "package:yivi_core/src/screens/pin/yivi_pin_screen.dart";
import "package:yivi_core/src/screens/reset_pin/reset_pin_screen.dart";
import "package:yivi_core/src/theme/yivi_palette.dart";

import "support/devices.dart";
import "support/pump_translated.dart";
import "support/test_app.dart";

Widget _app(Widget home, {ThemeMode mode = ThemeMode.light}) => testApp(
  home,
  brightness: mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
  overrides: [pinVisiblePrefProvider.overrideWithValue(Pref.memory(false))],
);

void _phone(WidgetTester tester, [Size size = iphone14]) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

Future<void> _enter(WidgetTester tester, String pin) async {
  for (final digit in pin.split("")) {
    await tester.tap(find.byKey(Key("number_pad_key_$digit")));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}

const _warning = "This PIN is possibly not secure.";

void main() {
  group("choose PIN", () {
    Widget choose({int size = 5, void Function(String)? onSubmit}) {
      final scaffoldKey = GlobalKey<ScaffoldState>();
      return YiviPinScaffold(
        key: scaffoldKey,
        body: YiviPinScreen(
          instruction: "choose_pin.header",
          maxPinSize: size,
          checkSecurePin: true,
          onSubmit: onSubmit ?? (_) {},
        ),
      );
    }

    testWidgets("a weak PIN says so under the title, with its rules", (
      tester,
    ) async {
      _phone(tester);
      await pumpTranslated(tester, _app(choose()));
      await tester.pumpAndSettle();

      await _enter(tester, "11111");
      expect(find.textContaining(_warning), findsOneWidget);

      await tester.tapOnText(find.textRange.ofSubstring("Why?"));
      await tester.pumpAndSettle();
      expect(
        find.text("A secure PIN has the following properties:"),
        findsOneWidget,
      );
      // Pass or fail is in the label, not only in the colour.
      expect(find.bySemanticsLabel("No"), findsWidgets);
    });

    testWidgets("a weak short PIN goes on by the arrow, not by itself", (
      tester,
    ) async {
      _phone(tester);
      String? submitted;
      await pumpTranslated(
        tester,
        _app(choose(onSubmit: (pin) => submitted = pin)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("pin_next")), findsNothing);

      await _enter(tester, "11111");
      expect(submitted, isNull);
      await tester.tap(find.byKey(const Key("pin_next")));
      expect(submitted, "11111");
    });

    testWidgets("a long PIN's arrow submits from six digits", (tester) async {
      _phone(tester);
      String? submitted;
      await pumpTranslated(
        tester,
        _app(choose(size: 16, onSubmit: (pin) => submitted = pin)),
      );
      await tester.pumpAndSettle();

      await _enter(tester, "38271");
      await tester.tap(find.byKey(const Key("pin_next")));
      expect(submitted, isNull);

      await _enter(tester, "6");
      expect(find.text("6/16"), findsOneWidget);
      await tester.tap(find.byKey(const Key("pin_next")));
      expect(submitted, "382716");
    });

    testWidgets("digits use the display face", (tester) async {
      _phone(tester);
      await pumpTranslated(tester, _app(choose()));
      await tester.pumpAndSettle();

      final style = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(const Key("number_pad_key_5")),
              matching: find.byType(Text),
            ),
          )
          .first
          .style!;
      expect(style.fontFamily, contains("Alexandria"));
    });

    testWidgets("held sideways the pad is the upright one: the same room "
        "between the keys, in the right half", (tester) async {
      Rect key(int n) => tester.getRect(find.byKey(Key("number_pad_key_$n")));
      // The room between two keys side by side, and above each other, as a
      // part of a key's width.
      (double, double) gaps() => (
        (key(2).left - key(1).right) / key(1).width,
        (key(4).top - key(1).bottom) / key(1).width,
      );
      _phone(tester);
      await pumpTranslated(tester, _app(choose()));
      await tester.pumpAndSettle();
      final upright = gaps();
      final uprightWidth = key(5).width;

      // An iPhone 17 held sideways.
      _phone(tester, iphone16ProSideways);
      tester.view.padding = const FakeViewPadding(
        left: 62,
        right: 62,
        bottom: 21,
      );
      await tester.pumpAndSettle();
      final (across, down) = gaps();
      expect(across, closeTo(upright.$1, 0.02));
      expect(down, closeTo(upright.$2, 0.02));
      expect(key(5).width, lessThanOrEqualTo(uprightWidth));

      // In the middle of its half's height: as much room above as below.
      final half = tester.getRect(
        find
            .ancestor(
              of: find.byKey(const Key("number_pad_key_5")),
              matching: find.byType(Expanded),
            )
            .first,
      );
      expect((key(1).top + key(0).bottom) / 2, closeTo(half.center.dy, 1));

      // In the right half of the screen, clear of the side insets.
      const halfWidth = (874 - 62 - 62) / 2;
      expect(key(1).left, greaterThanOrEqualTo(62 + halfWidth));
      expect(key(3).right, lessThanOrEqualTo(874 - 62));
    });

    for (final size in const [Size(320, 568), iphone14Sideways]) {
      testWidgets("fits $size in dark mode", (tester) async {
        _phone(tester, size);
        await pumpTranslated(tester, _app(choose(), mode: ThemeMode.dark));
        await tester.pumpAndSettle();
        await _enter(tester, "11111");
        expect(
          tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
          YiviPalette.dark.background,
        );
        // The eye in the text colour, as the keys.
        expect(
          tester.widget<Icon>(find.byIcon(Icons.visibility_outlined)).color,
          YiviPalette.dark.text,
        );
      });
    }
  });

  testWidgets("forgot PIN: the reset first, cancel under it", (tester) async {
    _phone(tester);
    await pumpTranslated(tester, _app(ResetPinScreen()));
    await tester.pumpAndSettle();

    expect(find.text("Forgot your PIN?"), findsOneWidget);
    final reset = tester.getTopLeft(find.text("Start all over"));
    final cancel = tester.getTopLeft(find.text("Cancel"));
    expect(reset.dy, lessThan(cancel.dy));
  });

  testWidgets("a wrong PIN is said under the title, not in a dialog", (
    tester,
  ) async {
    _phone(tester);
    await pumpTranslated(
      tester,
      _app(
        YiviPinScaffold(
          body: YiviPinScreen(
            instruction: "Enter your PIN",
            maxPinSize: 5,
            onSubmit: (_) {},
            detail:
                "Wrong PIN. 2 tries left before Yivi is blocked for a while.",
            detailKind: PinDetailKind.error,
            pinError: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key("pin_screen_detail")), findsOneWidget);
    expect(find.textContaining("2 tries left"), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
  });

  group("nothing moves when a line shows under the title", () {
    for (final (name, size, centre) in const [
      ("upright", iphone14, false),
      ("upright, small", Size(375, 667), false),
      ("upright, 16e", Size(390, 750), false),
      ("upright, centred (a sheet)", Size(390, 782), true),
      ("held sideways", iphone16ProSideways, false),
      ("on a tablet", ipadPro12, false),
    ]) {
      testWidgets(name, (tester) async {
        _phone(tester, size);
        Future<({Rect dot, Rect title})> dots({
          String? detail,
          bool busy = false,
        }) async {
          await pumpTranslated(
            tester,
            _app(
              YiviPinScaffold(
                body: YiviPinScreen(
                  instruction: "Enter your PIN",
                  maxPinSize: 5,
                  centreUpper: centre,
                  onSubmit: (_) {},
                  detail: detail,
                  detailKind: PinDetailKind.error,
                  pinError: detail != null,
                  busy: busy,
                ),
              ),
            ),
          );
          await tester.pump(const Duration(seconds: 1));
          return (
            dot: tester.getRect(find.byKey(const ValueKey("pin_dot_0"))),
            title: tester.getRect(find.text("Enter your PIN")),
          );
        }

        final plain = await dots();
        final wrong = await dots(
          // Two lines also in the test font (square glyphs).
          detail: "Wrong PIN. Two tries left.",
        );
        final checking = await dots(busy: true);
        for (final other in [wrong, checking]) {
          expect(other.dot.top, moreOrLessEquals(plain.dot.top, epsilon: 0.5));
          // Nor does the title above it.
          expect(
            other.title.top,
            moreOrLessEquals(plain.title.top, epsilon: 0.5),
          );
        }
      });
    }
  });

  group("fast typing", () {
    Widget enter(List<String> committed) => YiviPinScaffold(
      body: YiviPinScreen(
        instruction: "pin.title",
        maxPinSize: 5,
        listener: (_, state) => committed.add(state.pin.join()),
        onSubmit: (_) {},
      ),
    );

    Offset key(WidgetTester tester, int digit) =>
        tester.getCenter(find.byKey(Key("number_pad_key_$digit")));

    testWidgets("overlapping fingers commit once the last one lifts", (
      tester,
    ) async {
      _phone(tester);
      final committed = <String>[];
      await pumpTranslated(tester, _app(enter(committed)));
      await tester.pumpAndSettle();

      final a = await tester.startGesture(key(tester, 1), pointer: 1);
      final b = await tester.startGesture(key(tester, 1), pointer: 2);
      final c = await tester.startGesture(key(tester, 2), pointer: 3);
      await a.up();
      await b.up();
      expect(committed, isEmpty);
      await c.up();
      expect(committed, ["112"]);
    });

    testWidgets("a cancelled finger takes away its own digit", (tester) async {
      _phone(tester);
      final committed = <String>[];
      await pumpTranslated(tester, _app(enter(committed)));
      await tester.pumpAndSettle();

      final a = await tester.startGesture(key(tester, 1), pointer: 1);
      final b = await tester.startGesture(key(tester, 2), pointer: 2);
      await a.cancel();
      await b.up();
      expect(committed, ["2"]);
    });

    testWidgets("a finger that lifts after the screen was replaced does "
        "nothing", (tester) async {
      _phone(tester);
      final committed = <String>[];
      late StateSetter reset;
      var nonce = 0;
      await pumpTranslated(
        tester,
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              reset = setState;
              // As the lock screen does after a wrong PIN.
              return KeyedSubtree(
                key: ValueKey(nonce),
                child: enter(committed),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final finger = await tester.startGesture(key(tester, 4), pointer: 1);
      await tester.pump();
      reset(() => nonce++);
      await tester.pump();
      await finger.up();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(committed, isEmpty);
    });

    testWidgets("quick taps all count", (tester) async {
      _phone(tester);
      final committed = <String>[];
      await pumpTranslated(tester, _app(enter(committed)));
      await tester.pumpAndSettle();

      for (final digit in [3, 3, 7, 3, 9]) {
        await tester.tapAt(key(tester, digit));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(committed.last, "33739");
    });
  });
}

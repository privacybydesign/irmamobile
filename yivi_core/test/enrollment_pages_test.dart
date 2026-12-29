import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/screens/enrollment/biometric/enrollment_biometric_screen.dart";
import "package:yivi_core/src/screens/enrollment/done/enrollment_done_page.dart";
import "package:yivi_core/src/screens/enrollment/error_reports/enrollment_error_reports_screen.dart";
import "package:yivi_core/src/screens/enrollment/pin/enrollment_pin_page.dart";
import "package:yivi_core/src/screens/enrollment/terms/enrollment_terms_screen.dart";
import "package:yivi_core/src/screens/enrollment/welcome/welcome_screen.dart";
import "package:yivi_core/src/screens/enrollment/widgets/enrollment_actions.dart";
import "package:yivi_core/src/screens/enrollment/widgets/enrollment_bar.dart";
import "package:yivi_core/src/screens/pin/providers/biometric_provider.dart";
import "package:yivi_core/src/widgets/buttons/pill_buttons.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";
import "package:yivi_core/src/widgets/surfaces/inset_group.dart";
import "package:yivi_core/src/widgets/surfaces/point_row.dart";

import "support/devices.dart";
import "support/onboarding_v2_harness.dart";

/// The four sizes of the design, with the safe areas of an iPhone 17 Pro and
/// an 11" iPad.
const _sizes = {
  "phone upright": (iphone14, EdgeInsets.fromLTRB(0, 62, 0, 34)),
  "phone sideways": (iphone14Sideways, EdgeInsets.fromLTRB(62, 0, 62, 21)),
  "phone 16 Pro sideways": (
    iphone16ProSideways,
    EdgeInsets.fromLTRB(62, 0, 62, 21),
  ),
  "tablet upright": (ipadAir, EdgeInsets.fromLTRB(0, 24, 0, 20)),
  "tablet sideways": (ipadAirSideways, EdgeInsets.fromLTRB(0, 24, 0, 20)),
};

/// The room the enrollment keeps for its bar over a step.
const double _barSpace = enrollmentBarHeight + 8;

void _device(WidgetTester tester, Size size, EdgeInsets padding) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = FakeViewPadding(
    left: padding.left,
    top: padding.top,
    right: padding.right,
    bottom: padding.bottom,
  );
  addTearDown(tester.view.reset);
}

void main() {
  late RecordingBridge bridge;
  late IrmaRepository repo;

  setUp(() async {
    bridge = RecordingBridge();
    repo = IrmaRepository(
      client: bridge,
      preferences: await freshPreferences(),
    );
  });
  tearDown(() => repo.close());

  group("welcome", () {
    for (final MapEntry(key: name, value: (size, padding)) in _sizes.entries) {
      testWidgets("$name: the cards, the title, and Get started", (
        tester,
      ) async {
        _device(tester, size, padding);
        var started = 0;
        await pumpHome(
          tester,
          repo: repo,
          home: WelcomeScreen(onContinue: () => started++),
        );
        await tester.pump(const Duration(seconds: 1));

        expect(find.byType(CredentialCardArt), findsNWidgets(3));
        expect(
          find.text("Your digital identity, safe on your phone"),
          findsOneWidget,
        );
        expect(find.text("Only on your phone"), findsOneWidget);
        // The terms are the next page.
        expect(find.byKey(const Key("accept_terms_checkbox")), findsNothing);

        final start = find.byKey(const Key("enrollment_next_button"));
        expect(tester.widget<PrimaryPillButton>(start).onPressed, isNotNull);
        await tester.ensureVisible(start);
        await tester.pump();
        await tester.tap(start);
        // The cards fly out first, then it goes on.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(started, 0);
        await tester.pump(const Duration(milliseconds: 300));
        expect(started, 1);
      });
    }
  });

  group("terms", () {
    for (final MapEntry(key: name, value: (size, padding)) in _sizes.entries) {
      testWidgets("$name: both documents, and Accept and continue", (
        tester,
      ) async {
        _device(tester, size, padding);
        var accepted = 0;
        await pumpHome(
          tester,
          repo: repo,
          home: EnrollmentTermsScreen(
            actions: EnrollmentStepActions(
              primary: "Accept and continue",
              primaryKey: const Key("enrollment_terms_continue"),
              onPrimary: () => accepted++,
            ),
          ),
        );
        await settle(tester);

        expect(find.text("Before you start"), findsOneWidget);
        expect(find.byKey(const Key("enrollment_terms_open")), findsOneWidget);
        expect(
          find.byKey(const Key("enrollment_privacy_open")),
          findsOneWidget,
        );
        expect(find.byKey(const Key("enrollment_terms_agree")), findsOneWidget);
        // No checkbox: the tap on the button is the agreement.
        expect(find.byType(Checkbox), findsNothing);

        final go = find.byKey(const Key("enrollment_terms_continue"));
        await tester.ensureVisible(go);
        await tester.pump();
        await tester.tap(go);
        expect(accepted, 1);
      });
    }

    for (final (row, sheet) in [
      ("enrollment_terms_open", "legal_sheet_terms"),
      ("enrollment_privacy_open", "legal_sheet_privacy"),
    ]) {
      testWidgets("$row opens the document in short, and the full text", (
        tester,
      ) async {
        final (size, padding) = _sizes["phone upright"]!;
        _device(tester, size, padding);
        await pumpHome(
          tester,
          repo: repo,
          home: EnrollmentTermsScreen(
            actions: EnrollmentStepActions(primary: "Go", onPrimary: () {}),
          ),
        );
        await settle(tester);

        await tester.tap(find.byKey(Key(row)));
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byKey(Key(sheet)), findsOneWidget);
        expect(find.text("In short"), findsOneWidget);
        expect(find.byKey(const Key("enrollment_sheet_hero")), findsOneWidget);
        expect(find.byKey(const Key("legal_sheet_read_full")), findsOneWidget);
      });
    }
  });

  group("error reports", () {
    for (final MapEntry(key: name, value: (size, padding)) in _sizes.entries) {
      testWidgets("$name: Don't share and Share reports side by side", (
        tester,
      ) async {
        _device(tester, size, padding);
        final answers = <bool>[];
        await pumpHome(
          tester,
          repo: repo,
          home: EnrollmentErrorReportsScreen(
            actions: EnrollmentStepActions(
              primary: "Share reports",
              primaryKey: const Key("error_reports_share"),
              onPrimary: () => answers.add(true),
              secondary: "Don't share",
              secondaryKey: const Key("error_reports_dont_share"),
              onSecondary: () => answers.add(false),
            ),
          ),
        );
        await settle(tester);

        expect(find.text("Help improve Yivi?"), findsOneWidget);
        final share = find.byKey(const Key("error_reports_share"));
        final dontShare = find.byKey(const Key("error_reports_dont_share"));
        // In sight without scrolling, above the home indicator: on a phone
        // held sideways only what is sent scrolls.
        if (name.startsWith("phone") && name.contains("sideways")) {
          expect(
            tester.getRect(share).bottom,
            lessThanOrEqualTo(size.height - padding.bottom),
          );
        }
        await tester.ensureVisible(share);
        await tester.pump();
        expect(
          tester.getCenter(dontShare).dx,
          lessThan(tester.getCenter(share).dx),
        );
        expect(
          tester.getCenter(dontShare).dy,
          moreOrLessEquals(tester.getCenter(share).dy),
        );
        await tester.tap(dontShare);
        await tester.tap(share);
        expect(answers, [false, true]);
      });
    }
  });

  testWidgets("Help improve Yivi? shows what is sent on the page", (
    tester,
  ) async {
    final (size, padding) = _sizes["phone upright"]!;
    _device(tester, size, padding);
    await pumpHome(
      tester,
      repo: repo,
      home: EnrollmentErrorReportsScreen(
        actions: EnrollmentStepActions(primary: "Share", onPrimary: () {}),
      ),
    );
    await settle(tester);
    expect(find.byKey(const Key("error_reports_points")), findsOneWidget);
    expect(find.text("When something goes wrong"), findsOneWidget);
    expect(find.text("Now and then, its status"), findsOneWidget);
    expect(find.text("Never your data"), findsOneWidget);
    expect(find.text("What is sent?"), findsNothing);
  });

  group("PIN", () {
    /// The PIN page as the enrollment has it: choose, then the same again.
    Future<(List<String>, ValueGetter<String?>)> pumpPinPage(
      WidgetTester tester, {
      bool short = true,
    }) async {
      final confirmed = <String>[];
      String? chosen;
      await pumpHome(
        tester,
        repo: repo,
        // As in the enrollment: under its bar.
        home: EnrollmentBarSpace(
          height: _barSpace,
          child: StatefulBuilder(
            builder: (context, setState) => EnrollmentPinPage(
              chosen: chosen,
              onChosen: (pin) => setState(() => chosen = pin),
              onConfirmed: confirmed.add,
              onMismatch: () => setState(() => chosen = null),
            ),
          ),
        ),
      );
      // The long-PIN preference streams in; a long PIN is the default.
      await settle(tester);
      if (short) {
        await tester.tap(find.text("Prefer a shorter PIN?"));
        await settle(tester);
      }
      return (confirmed, () => chosen);
    }

    Future<void> type(WidgetTester tester, String digits) async {
      for (final d in digits.split("")) {
        await tester.tap(find.byKey(Key("number_pad_key_$d")));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pump(const Duration(milliseconds: 600));
    }

    testWidgets("the chosen PIN moves up, grey, and the same again confirms", (
      tester,
    ) async {
      final (size, padding) = _sizes["phone upright"]!;
      _device(tester, size, padding);
      final (confirmed, chosen) = await pumpPinPage(tester);

      await type(tester, "58193");
      await settle(tester);
      expect(chosen(), "58193");
      expect(find.byKey(const Key("pin_chosen_row")), findsOneWidget);
      expect(find.text("Enter the same PIN again"), findsOneWidget);

      await type(tester, "58193");
      expect(confirmed, ["58193"]);
    });

    testWidgets("a different PIN says so in place, then choosing starts over", (
      tester,
    ) async {
      final (size, padding) = _sizes["phone upright"]!;
      _device(tester, size, padding);
      final (confirmed, chosen) = await pumpPinPage(tester);

      await type(tester, "58193");
      await settle(tester);
      await type(tester, "58194");
      expect(find.byKey(const Key("pin_again_error")), findsOneWidget);
      expect(confirmed, isEmpty);
      expect(chosen(), "58193");

      await tester.pump(const Duration(milliseconds: 1500));
      await settle(tester);
      expect(chosen(), isNull);
      expect(find.byKey(const Key("pin_chosen_row")), findsNothing);
      expect(find.text("Choose a 5-digit PIN"), findsOneWidget);
    });

    testWidgets("a PIN that is possibly not secure waits for the arrow", (
      tester,
    ) async {
      final (size, padding) = _sizes["phone upright"]!;
      _device(tester, size, padding);
      final (_, chosen) = await pumpPinPage(tester);

      await type(tester, "12345");
      await settle(tester);
      expect(chosen(), isNull);
      expect(
        find.textContaining("This PIN is possibly not secure."),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key("pin_next")));
      await settle(tester);
      expect(chosen(), "12345");
      expect(find.byKey(const Key("pin_chosen_row")), findsOneWidget);
    });

    testWidgets("a long PIN goes on by the arrow, its second entry by itself", (
      tester,
    ) async {
      final (size, padding) = _sizes["phone upright"]!;
      _device(tester, size, padding);
      final (confirmed, chosen) = await pumpPinPage(tester, short: false);

      await type(tester, "582917");
      expect(find.text("At least 6 digits"), findsOneWidget);
      expect(chosen(), isNull);
      await tester.tap(find.byKey(const Key("pin_next")));
      await settle(tester);
      expect(chosen(), "582917");
      expect(find.byKey(const Key("pin_chosen_row")), findsOneWidget);
      // As many empty slots as the chosen PIN, before the first digit.
      for (var i = 0; i < 6; i++) {
        expect(find.byKey(ValueKey("pin_dot_$i")), findsOneWidget);
      }
      expect(find.byKey(const ValueKey("pin_dot_6")), findsNothing);

      // Full, it is checked.
      await type(tester, "582917");
      expect(confirmed, ["582917"]);
    });

    for (final name in [
      "tablet sideways",
      "phone sideways",
      "tablet upright",
    ]) {
      testWidgets("$name: the keypad beside the title only when sideways", (
        tester,
      ) async {
        final (size, padding) = _sizes[name]!;
        _device(tester, size, padding);
        await pumpPinPage(tester);

        final title = tester.getRect(find.textContaining("Choose a"));
        final key = tester.getRect(find.text("1"));
        if (size.width > size.height) {
          expect(key.left, greaterThan(title.right));
          // Whole, under the bar and above the home indicator.
          final bar = padding.top + enrollmentBarHeight;
          expect(
            tester.getRect(find.byKey(const Key("number_pad_key_1"))).top,
            greaterThanOrEqualTo(bar),
          );
        } else {
          expect(key.top, greaterThan(title.bottom));
        }
      });
    }
  });

  group("done", () {
    for (final ready in [false, true]) {
      testWidgets("ready ${ready ? "from the start" : "later"}: setting up, "
          "then You're all set", (tester) async {
        final (size, padding) = _sizes["phone upright"]!;
        _device(tester, size, padding);
        var isReady = ready;
        var shown = false;
        late StateSetter set;
        await pumpHome(
          tester,
          repo: repo,
          home: StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return shown
                  ? EnrollmentDonePage(ready: isReady)
                  : const SizedBox();
            },
          ),
        );
        // Shown after the harness has loaded, as it comes after a step.
        set(() => shown = true);
        await tester.pump();
        expect(find.text("Setting up your app"), findsOneWidget);
        if (!ready) {
          await tester.pump(const Duration(seconds: 2));
          expect(find.text("Setting up your app"), findsOneWidget);
          set(() => isReady = true);
        }
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.text("You’re all set"), findsOneWidget);
        expect(
          find.text("Your app is ready, and protected with your PIN."),
          findsOneWidget,
        );
      });
    }
  });

  group("Face ID", () {
    for (final MapEntry(key: name, value: (size, padding)) in _sizes.entries) {
      testWidgets("$name: Not now and Use, side by side", (tester) async {
        _device(tester, size, padding);
        final answers = <bool>[];
        await pumpHome(
          tester,
          repo: repo,
          overrides: [biometricTypeProvider.overrideWith((ref) async => null)],
          home: EnrollmentBiometricScreen(
            actions: EnrollmentStepActions(
              primary: "Use fingerprint",
              primaryKey: const Key("biometric_enable"),
              onPrimary: () => answers.add(true),
              secondary: "Not now",
              secondaryKey: const Key("biometric_not_now"),
              onSecondary: () => answers.add(false),
            ),
          ),
        );
        await tester.pump();

        expect(find.text("Open Yivi with your fingerprint?"), findsOneWidget);
        await tester.ensureVisible(find.byKey(const Key("biometric_not_now")));
        await tester.pump();
        await tester.tap(find.byKey(const Key("biometric_not_now")));
        expect(answers, [false]);
      });
    }
  });

  /// Where the parts of a step stand, at every size: sideways the picture
  /// and (on a phone) the title on the left, the rest on the right with the
  /// button as wide as the rows; upright one centred column.
  group("layout", () {
    bool sideways(String name) => name.contains("sideways");
    bool tablet(String name) => name.startsWith("tablet");

    Future<void> pumpStep(WidgetTester tester, String name, Widget page) async {
      final (size, padding) = _sizes[name]!;
      _device(tester, size, padding);
      await pumpHome(
        tester,
        repo: repo,
        overrides: [biometricTypeProvider.overrideWith((ref) async => null)],
        home: page,
      );
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    double centre(WidgetTester tester) =>
        tester.view.physicalSize.width / tester.view.devicePixelRatio / 2;

    /// The title on the left of the centre line on a phone held sideways,
    /// on the right on a tablet held sideways, across it upright.
    void expectTitle(WidgetTester tester, String name, Finder title) {
      final rect = tester.getRect(title);
      final middle = centre(tester);
      if (!sideways(name)) {
        expect(rect.center.dx, moreOrLessEquals(middle, epsilon: 1));
      } else if (tablet(name)) {
        expect(rect.left, greaterThan(middle));
      } else {
        expect(rect.right, lessThan(middle));
      }
    }

    void expectPictureLeft(WidgetTester tester, String name, Finder picture) {
      final rect = tester.getRect(picture);
      if (sideways(name)) {
        expect(rect.right, lessThan(centre(tester)));
      } else {
        expect(rect.center.dx, moreOrLessEquals(centre(tester), epsilon: 1));
      }
    }

    /// Sideways the rows on the right; everywhere the button as wide as
    /// them, and under them.
    void expectRowsAndButton(
      WidgetTester tester,
      String name,
      Finder rows,
      Finder button, {
      bool below = true,
    }) {
      final r = tester.getRect(rows);
      final b = tester.getRect(button);
      if (sideways(name)) expect(r.left, greaterThan(centre(tester)));
      if (below) expect(b.top, greaterThan(r.bottom));
      expect(b.left, moreOrLessEquals(r.left, epsilon: 0.5));
      expect(b.right, moreOrLessEquals(r.right, epsilon: 0.5));
    }

    for (final name in _sizes.keys) {
      testWidgets("$name: welcome", (tester) async {
        await pumpStep(tester, name, WelcomeScreen(onContinue: () {}));
        expectRowsAndButton(
          tester,
          name,
          find.byType(InsetGroup),
          find.byKey(const Key("enrollment_next_button")),
          // On a phone held sideways the rows scroll above the button.
          below: !sideways(name) || tablet(name),
        );
        final title = tester.getRect(
          find.text("Your digital identity, safe on your phone"),
        );
        // Sideways the title stays with the cards, on the left, also on a
        // tablet.
        if (sideways(name)) {
          expect(title.right, lessThan(centre(tester)));
        } else {
          expect(title.center.dx, moreOrLessEquals(centre(tester), epsilon: 1));
        }
        // On a tablet 23 above and below the row's content (about 88 high
        // with one line of text), on a phone 12 (64).
        final row = find.byType(PointRow).first;
        final content = find.descendant(of: row, matching: find.byType(Row));
        expect(
          tester.getSize(row).height - tester.getSize(content).height,
          tablet(name) ? 46 : 24,
        );
      });

      if (sideways(name) && !tablet(name)) {
        // Under the enrollment's bar, which is only the back arrow at the
        // left here: the right column has the whole height, its buttons at
        // the bottom and the rest in the middle of the room above them.
        for (final step in ["terms", "error reports"]) {
          testWidgets("$name: $step, the rows in the middle above the "
              "buttons", (tester) async {
            final actions = EnrollmentStepActions(
              primary: "Go",
              primaryKey: const Key("go"),
              onPrimary: () {},
            );
            await pumpStep(
              tester,
              name,
              EnrollmentBarSpace(
                height: _barSpace,
                child: step == "terms"
                    ? EnrollmentTermsScreen(actions: actions)
                    : EnrollmentErrorReportsScreen(actions: actions),
              ),
            );
            final (size, padding) = _sizes[name]!;
            final go = tester.getRect(find.byKey(const Key("go")));
            expect(go.bottom, size.height - padding.bottom);

            // What the buttons start with: on the terms the line above.
            final agree = find.byKey(const Key("enrollment_terms_agree"));
            final low = step == "terms" ? tester.getRect(agree).top : go.top;
            final rows = tester.getRect(find.byType(InsetGroup));
            final later = find.text("You can change this later in Settings.");
            final content = step == "terms"
                ? rows
                : rows.expandToInclude(tester.getRect(later));
            // 16 from the top of the screen, 16 clear of the buttons.
            if (content.height <= low - 16 - 16) {
              expect(
                content.center.dy,
                moreOrLessEquals((16 + low - 16) / 2, epsilon: 0.5),
              );
            } else {
              expect(content.top, 16);
            }
          });
        }
      }

      testWidgets("$name: terms", (tester) async {
        await pumpStep(
          tester,
          name,
          EnrollmentTermsScreen(
            actions: EnrollmentStepActions(
              primary: "Accept",
              primaryKey: const Key("go"),
              onPrimary: () {},
            ),
          ),
        );
        final picture = find.byKey(const Key("enrollment_terms_picture"));
        expectPictureLeft(tester, name, picture);
        expectTitle(tester, name, find.text("Before you start"));
        expectRowsAndButton(
          tester,
          name,
          find.byType(InsetGroup),
          find.byKey(const Key("go")),
        );
        expect(tester.getSize(picture).width, switch (name) {
          "tablet upright" => 288,
          "tablet sideways" => 330,
          _ => 160,
        });
        if (tablet(name)) {
          expect(
            tester
                .getSize(find.byKey(const Key("enrollment_terms_open")))
                .height,
            greaterThanOrEqualTo(88),
          );
        }
      });

      testWidgets("$name: error reports", (tester) async {
        await pumpStep(
          tester,
          name,
          EnrollmentErrorReportsScreen(
            actions: EnrollmentStepActions(
              primary: "Share",
              primaryKey: const Key("share"),
              onPrimary: () {},
              secondary: "Don't",
              secondaryKey: const Key("dont"),
              onSecondary: () {},
            ),
          ),
        );
        final picture = find.byKey(
          const Key("enrollment_error_reports_picture"),
        );
        expectPictureLeft(tester, name, picture);
        expectTitle(tester, name, find.text("Help improve Yivi?"));
        final rows = tester.getRect(
          find.byKey(const Key("error_reports_points")),
        );
        final dont = tester.getRect(find.byKey(const Key("dont")));
        final share = tester.getRect(find.byKey(const Key("share")));
        if (sideways(name)) expect(rows.left, greaterThan(centre(tester)));
        expect(dont.left, moreOrLessEquals(rows.left, epsilon: 0.5));
        expect(share.right, moreOrLessEquals(rows.right, epsilon: 0.5));
        expect(tester.getSize(picture).width, tablet(name) ? 330 : 176);
      });

      testWidgets("$name: Face ID", (tester) async {
        await pumpStep(
          tester,
          name,
          EnrollmentBiometricScreen(
            actions: EnrollmentStepActions(
              primary: "Use",
              primaryKey: const Key("use"),
              onPrimary: () {},
              secondary: "Not now",
              secondaryKey: const Key("not_now"),
              onSecondary: () {},
            ),
          ),
        );
        expectTitle(
          tester,
          name,
          find.text("Open Yivi with your fingerprint?"),
        );
        final use = tester.getRect(find.byKey(const Key("use")));
        if (sideways(name)) expect(use.left, greaterThan(centre(tester)));
        // On a phone held sideways at the bottom, as on every step.
        if (sideways(name) && !tablet(name)) {
          final (size, padding) = _sizes[name]!;
          expect(use.bottom, size.height - padding.bottom);
        }
      });

      testWidgets("$name: done", (tester) async {
        var shown = false;
        late StateSetter set;
        await pumpStep(
          tester,
          name,
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return shown
                  ? EnrollmentDonePage(
                      ready: true,
                      actions: EnrollmentStepActions(
                        primary: "Continue",
                        primaryKey: const Key("go"),
                        onPrimary: () {},
                      ),
                    )
                  : const SizedBox();
            },
          ),
        );
        // Shown after the harness has loaded, as it comes after a step.
        set(() => shown = true);
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expectTitle(tester, name, find.text("You’re all set"));
        final lock = tester.getRect(find.byType(EnrollmentLock));
        expect(lock.width, tablet(name) ? 144 : 96);
        if (sideways(name)) expect(lock.right, lessThan(centre(tester)));
        final lead = tester.getRect(
          find.text("Your app is ready, and protected with your PIN."),
        );
        if (sideways(name)) expect(lead.left, greaterThan(centre(tester)));
        // On a phone held sideways the button at the bottom, as on every
        // step.
        if (sideways(name) && !tablet(name)) {
          final (size, padding) = _sizes[name]!;
          final go = tester.getRect(find.byKey(const Key("go")));
          expect(go.bottom, size.height - padding.bottom);
        }
      });
    }
  });
}

import "package:flutter/gestures.dart" show kPressTimeout;
import "package:flutter_riverpod/misc.dart" show Override;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/log_entry.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/data/credential_detail/credential_detail_screen.dart";
import "package:yivi_core/src/theme/yivi_palette.dart";
import "package:yivi_core/src/theme/yivi_tone.dart";
import "package:yivi_core/src/widgets/credential_card/card_art/credential_card_art.dart";
import "package:yivi_core/src/widgets/surfaces/card_notice.dart";
import "package:yivi_core/src/widgets/surfaces/inset_group.dart";

import "helpers/credential_factory.dart";
import "support/ids.dart";
import "support/onboarding_v2_harness.dart";
import "support/row_lines.dart";
import "support/waits.dart";
import "support/wallet.dart";

// A card's details say what is wrong with it in one notice under its name:
// expiring, expired, used up or revoked. The notice offers to get the card
// again when that can be done in Yivi, and otherwise sends the user back to
// the issuer. A card that is fine has no notice.

/// Seconds since the epoch, [days] from now.
int _inDays(int days) =>
    DateTime.now().add(Duration(days: days)).millisecondsSinceEpoch ~/ 1000;

/// Seconds since the epoch at the last second of today.
int _endOfToday() {
  final now = DateTime.now();
  return DateTime(
        now.year,
        now.month,
        now.day,
        23,
        59,
        59,
      ).millisecondsSinceEpoch ~/
      1000;
}

const _url = "https://example.com/issue";
const _notice = Key("credential_detail_notice");
const _reobtain = Key("credential_detail_reobtain");

void main() {
  late IrmaRepository repo;

  setUp(() async {
    repo = IrmaRepository(
      client: RecordingBridge(),
      preferences: await freshPreferences(),
    );
  });
  tearDown(() async => repo.close());

  Future<void> pump(
    WidgetTester tester,
    Credential card, {
    double textScale = 1,
    double width = 390,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 2400);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpHome(
      tester,
      repo: repo,
      overrides: <Override>[
        credentialOrderControllerProvider.overrideWith(
          () => FixedOrder([card]),
        ),
      ],
      home: CredentialDetailPane(
        hash: card.hash,
        onSwitch: (_) {},
        onDeleted: () {},
      ),
    );
    await pumpRealAsync(tester, rounds: 6);
  }

  Credential card({
    int? expiryDate,
    String? issueUrl = _url,
    bool revoked = false,
    bool deprecated = false,
    int? left,
  }) => testCredential(
    type: pbdfEmail,
    hash: "email",
    issuerName: "Demo Municipality",
    expiryDate: expiryDate,
    issueUrl: issueUrl,
    revoked: revoked,
    deprecated: deprecated,
    instanceIds: left == null ? null : {CredentialFormat.sdjwtvc: "email"},
    instancesLeft: left == null ? const {} : {CredentialFormat.sdjwtvc: left},
  );

  CardNotice notice(WidgetTester tester) =>
      tester.widget<CardNotice>(find.byKey(_notice));

  Finder inNotice(Finder f) =>
      find.descendant(of: find.byKey(_notice), matching: f);

  testWidgets("a card that is fine has no notice, and the Reobtain button "
      "at the bottom", (tester) async {
    await pump(tester, card(expiryDate: _inDays(300)));
    expect(find.byKey(_notice), findsNothing);
    expect(find.byKey(_reobtain), findsOneWidget);
  });

  testWidgets("a card that is fine but cannot be got again in Yivi has "
      "neither", (tester) async {
    await pump(tester, card(expiryDate: _inDays(300), issueUrl: null));
    expect(find.byKey(_notice), findsNothing);
    expect(find.byKey(_reobtain), findsNothing);
  });

  group("the state picks the notice", () {
    final cases = <(String, Credential Function(), YiviTone, String)>[
      (
        "revoked",
        () => card(expiryDate: _inDays(300), revoked: true),
        YiviTone.danger,
        "Revoked by the issuer",
      ),
      (
        "expired",
        () => card(expiryDate: _inDays(-3)),
        YiviTone.danger,
        "Expired ",
      ),
      (
        "used up",
        () => card(expiryDate: _inDays(300), left: 0),
        YiviTone.danger,
        "No shares left",
      ),
      (
        "expiring",
        () => card(expiryDate: _inDays(5)),
        YiviTone.warning,
        "Expires ",
      ),
      (
        "expiring today",
        () => card(expiryDate: _endOfToday()),
        YiviTone.warning,
        "Expires today",
      ),
      (
        "few shares left",
        () => card(expiryDate: _inDays(300), left: 3),
        YiviTone.warning,
        "3 shares left",
      ),
    ];
    for (final (name, make, tone, title) in cases) {
      testWidgets(name, (tester) async {
        await pump(tester, make());
        final n = notice(tester);
        expect(n.tone, tone);
        expect(n.title, startsWith(title));
        // It can be got again: Reobtain where it always is, at the end of
        // the details. A card that no longer works (revoked, expired, used
        // up) has it in the notice too, at the top, as a button over its
        // whole width.
        expect(
          inNotice(find.byKey(const Key("credential_detail_notice_reobtain"))),
          tone == YiviTone.danger ? findsOneWidget : findsNothing,
        );
        expect(find.byKey(_reobtain), findsOneWidget);
        expect(
          tester.getTopLeft(find.byKey(_reobtain)).dy,
          greaterThan(
            tester
                .getBottomLeft(find.byKey(const Key("credential_detail_about")))
                .dy,
          ),
        );
        // Revoked or expired, it also says what that means.
        expect(
          n.message,
          name == "revoked" || name == "expired"
              ? "You can no longer share it."
              : isNull,
        );
        if (tone == YiviTone.danger) {
          final button = find.byKey(
            const Key("credential_detail_notice_reobtain"),
          );
          expect(
            tester.getSize(button).width,
            tester.getSize(find.byKey(_notice)).width - 32,
          );
        }
      });
    }

    testWidgets("revoked wins over expired", (tester) async {
      await pump(tester, card(expiryDate: _inDays(-3), revoked: true));
      expect(notice(tester).title, "Revoked by the issuer");
    });
  });

  group("a card that cannot be got again in Yivi sends the user back to its "
      "issuer", () {
    testWidgets("while it can still be shared", (tester) async {
      await pump(tester, card(expiryDate: _inDays(5), issueUrl: null));
      expect(find.byKey(_reobtain), findsNothing);
      expect(
        notice(tester).message,
        "You can't reobtain it in Yivi. Go back to Demo Municipality for a "
        "new one.",
      );
    });

    for (final (name, make) in <(String, Credential Function())>[
      ("expired", () => card(expiryDate: _inDays(-3), issueUrl: null)),
      (
        "revoked",
        () => card(expiryDate: _inDays(300), revoked: true, issueUrl: null),
      ),
    ]) {
      testWidgets("once it can no longer be shared: $name", (tester) async {
        await pump(tester, make());
        expect(find.byKey(_reobtain), findsNothing);
        expect(
          notice(tester).message,
          "You can no longer share it. Go back to Demo Municipality for a new "
          "one.",
        );
      });
    }

    testWidgets("a type no longer issued says so instead", (tester) async {
      await pump(
        tester,
        card(expiryDate: _inDays(-3), issueUrl: null, deprecated: true),
      );
      expect(find.byKey(_reobtain), findsNothing);
      expect(
        inNotice(find.byKey(const Key("credential_detail_deprecated"))),
        findsOneWidget,
      );
    });
  });

  testWidgets("with large text nothing overflows", (tester) async {
    await pump(tester, card(expiryDate: _inDays(5)), textScale: 2);
    expect(tester.takeException(), isNull);
    expect(inNotice(find.textContaining("Expires")), findsOneWidget);
  });

  testWidgets("no chips under the title any more", (tester) async {
    await pump(tester, card(expiryDate: _inDays(-3)));
    expect(find.text("Yivi card"), findsNothing);
    // Only as the tag on the card itself, as on the Data tab.
    expect(find.text("Expired"), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key("card_problem_tag")),
        matching: find.text("Expired"),
      ),
      findsOneWidget,
    );
  });

  testWidgets("how often it can be shared is in About this card, with a "
      "button that explains it in a sheet; no word 'verifier'", (tester) async {
    await pump(tester, card(expiryDate: _inDays(300), left: 6));
    final about = find.byKey(const Key("credential_detail_about"));
    expect(
      find.descendant(of: about, matching: find.text("6 more times")),
      findsOneWidget,
    );
    expect(find.text("Sharable"), findsNothing);
    final info = find.byKey(const Key("credential_detail_share_info"));
    await tester.ensureVisible(info);
    await tester.pumpAndSettle();
    expect(tester.getSize(info).shortestSide, greaterThanOrEqualTo(44));
    // The value ends at the end of the row, in line with the others.
    expect(
      tester.getTopRight(find.text("6 more times")).dx,
      moreOrLessEquals(tester.getTopRight(about).dx - 16, epsilon: 0.5),
    );
    expect(
      tester
          .getTopRight(
            find.byKey(const Key("credential_detail_validity_value")),
          )
          .dx,
      tester.getTopRight(find.text("6 more times")).dx,
    );
    // Right after the label, not beside the value.
    expect(
      tester.getTopLeft(info).dx,
      moreOrLessEquals(
        tester.getTopRight(find.text("Can be shared")).dx,
        epsilon: 0.5,
      ),
    );
    await tester.tap(info);
    await tester.pumpAndSettle();
    final sheet = find.byKey(const Key("credential_share_sheet"));
    expect(sheet, findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key("credential_share_sheet_heading")))
          .data,
      "Why you can share a number of times",
    );
    expect(find.textContaining("erifier"), findsNothing);
    expect(
      find.descendant(of: sheet, matching: find.byType(CredentialCardArt)),
      findsNWidgets(3),
    );
  });

  group("the validity heads About this card as a row: what it is, and its "
      "value in grey", () {
    for (final (name, make, label, says)
        in <(String, Credential Function(), String, String?)>[
          ("fine", () => card(expiryDate: _inDays(300)), "Valid until", null),
          ("expiring", () => card(expiryDate: _inDays(5)), "Valid until", null),
          ("expired", () => card(expiryDate: _inDays(-3)), "Expired on", null),
          (
            "revoked",
            () => card(expiryDate: _inDays(300), revoked: true),
            "Validity",
            "Revoked",
          ),
          ("no end date", () => card(), "Valid until", "No end date"),
        ]) {
      testWidgets(name, (tester) async {
        await pump(tester, make());
        final row = find.byKey(const Key("credential_detail_validity"));
        expect(
          find.descendant(of: row, matching: find.text(label)),
          findsOneWidget,
        );
        final value = tester.widget<Text>(
          find.byKey(const Key("credential_detail_validity_value")),
        );
        if (says != null) expect(value.data, says);
        // No "x days left" in it.
        expect(value.data, isNot(contains("days")));
        final palette = YiviPalette.of(tester.element(row));
        expect(value.style?.color, palette.secondaryText);
        expect(value.style?.fontSize, 16);
        expect(value.style?.fontWeight, FontWeight.w400);
      });
    }
  });

  testWidgets("About this card: the line above the technical details gives "
      "way while they are pressed", (tester) async {
    await pump(tester, card(expiryDate: _inDays(300)));
    final row = find.byKey(const Key("credential_detail_technical"));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    final group = find.ancestor(of: row, matching: find.byType(InsetGroup));
    expect(tester.widget<InsetGroup>(group).dividerIndent, 16);
    final lines = lineOpacities(tester, of: group);
    expect(lines, isNotEmpty);
    expect(lines, everyElement(1));

    final press = await tester.startGesture(tester.getCenter(row));
    await tester.pump(kPressTimeout);
    expect(lineOpacities(tester, of: group), [
      for (final _ in lines.skip(1)) 1,
      0,
    ]);
    await press.cancel();
    await tester.pumpAndSettle();
    expect(lineOpacities(tester, of: group), lines);
  });

  testWidgets("the technical details are a page of their own: the format "
      "and the card design; back returns to the card", (tester) async {
    await pump(tester, card(expiryDate: _inDays(300)));
    expect(find.byKey(const Key("credential_detail_format")), findsNothing);
    final row = find.byKey(const Key("credential_detail_technical"));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key("credential_technical_details_page")),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key("credential_detail_format_value")),
      findsOneWidget,
    );
    expect(find.text("Yivi card"), findsOneWidget);
    // What the card is to the system, its validity and how it is kept.
    for (final label in [
      "Card type",
      "One per app",
      "Valid until",
      "Can be revoked",
      "Can be reobtained in Yivi",
      "Format",
      "Number of fields",
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    await tester.tap(find.byKey(const Key("app_bar_leading")).last);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key("credential_technical_details_page")),
      findsNothing,
    );
    expect(find.byKey(const Key("credential_detail_about")), findsOneWidget);
  });
}

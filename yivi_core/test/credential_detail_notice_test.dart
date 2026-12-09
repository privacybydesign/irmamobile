import "package:flutter_riverpod/misc.dart" show Override;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/log_entry.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";
import "package:yivi_core/src/screens/data/credential_detail/credential_detail_screen.dart";
import "package:yivi_core/src/theme/yivi_palette.dart";
import "package:yivi_core/src/widgets/surfaces/card_notice.dart";

import "helpers/credential_factory.dart";
import "support/onboarding_v2_harness.dart";

// A card's details say what is wrong with it in one notice under its name:
// expiring, expired, used up or revoked. The notice offers to get the card
// again when that can be done in Yivi, and otherwise sends the user back to
// the issuer. A card that is fine has no notice.

class _FixedOrder extends CredentialOrderController {
  _FixedOrder(this.items);
  final List<Credential> items;
  @override
  Future<List<Credential>> build() async => items;
}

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
          () => _FixedOrder([card]),
        ),
      ],
      home: CredentialDetailPane(
        hash: card.hash,
        onSwitch: (_) {},
        onDeleted: () {},
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Credential card({
    int? expiryDate,
    String? issueUrl = _url,
    bool revoked = false,
    bool deprecated = false,
    int? left,
  }) => testCredential(
    type: "pbdf.sidn-pbdf.email",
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
    final cases = <(String, Credential Function(), CardNoticeTone, String)>[
      (
        "revoked",
        () => card(expiryDate: _inDays(300), revoked: true),
        CardNoticeTone.danger,
        "Revoked by the issuer",
      ),
      (
        "expired",
        () => card(expiryDate: _inDays(-3)),
        CardNoticeTone.danger,
        "Expired ",
      ),
      (
        "used up",
        () => card(expiryDate: _inDays(300), left: 0),
        CardNoticeTone.danger,
        "No shares left",
      ),
      (
        "expiring",
        () => card(expiryDate: _inDays(5)),
        CardNoticeTone.warning,
        "Expires ",
      ),
      (
        "expiring today",
        () => card(expiryDate: _endOfToday()),
        CardNoticeTone.warning,
        "Expires today",
      ),
      (
        "few shares left",
        () => card(expiryDate: _inDays(300), left: 3),
        CardNoticeTone.warning,
        "3 shares left",
      ),
    ];
    for (final (name, make, tone, title) in cases) {
      testWidgets(name, (tester) async {
        await pump(tester, make());
        final n = notice(tester);
        expect(n.tone, tone);
        expect(n.title, startsWith(title));
        // It can be got again: the pill in the notice, no message, and no
        // second Reobtain at the bottom.
        expect(inNotice(find.byKey(_reobtain)), findsOneWidget);
        expect(find.byKey(_reobtain), findsOneWidget);
        expect(n.message, isNull);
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

  testWidgets("with large text the pill goes under the text, and nothing "
      "overflows", (tester) async {
    await pump(tester, card(expiryDate: _inDays(5)), textScale: 2);
    expect(tester.takeException(), isNull);
    final title = tester.getRect(inNotice(find.textContaining("Expires")));
    final pill = tester.getRect(find.byKey(_reobtain));
    expect(pill.top, greaterThanOrEqualTo(title.bottom));
    expect(pill.left, moreOrLessEquals(title.left, epsilon: 1));
  });

  testWidgets("when it fits, the pill sits beside the title", (tester) async {
    // Wide, and a short title: the test font draws every letter as a full
    // square, and the details are at most 460 wide.
    await pump(tester, card(expiryDate: _endOfToday()), width: 700);
    final title = tester.getRect(inNotice(find.textContaining("Expires")));
    final pill = tester.getRect(find.byKey(_reobtain));
    expect(pill.left, greaterThan(title.left + 200));
    expect(pill.center.dy, moreOrLessEquals(title.center.dy, epsilon: 2));
  });

  testWidgets("no chips under the title any more", (tester) async {
    await pump(tester, card(expiryDate: _inDays(-3)));
    expect(find.text("Yivi card"), findsOneWidget); // only the About row
  });

  group("the validity in About this card is never tinted", () {
    for (final (name, make, label) in <(String, Credential Function(), String)>[
      ("fine", () => card(expiryDate: _inDays(300)), "Valid until"),
      ("expiring", () => card(expiryDate: _inDays(5)), "Valid until"),
      ("expired", () => card(expiryDate: _inDays(-3)), "Expired on"),
      (
        "revoked",
        () => card(expiryDate: _inDays(300), revoked: true),
        "Status",
      ),
      ("no end date", () => card(), "Valid until"),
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
        final format = tester.widget<Text>(
          find.byKey(const Key("credential_detail_format_value")),
        );
        final context = tester.element(row);
        expect(value.style?.color, YiviPalette.of(context).heading);
        // At the end of the row, beside its label.
        final valueRect = tester.getRect(
          find.byKey(const Key("credential_detail_validity_value")),
        );
        final labelRect = tester.getRect(
          find.descendant(of: row, matching: find.text(label)),
        );
        expect(
          valueRect.right,
          // The row keeps 16 at its sides, as the cards' text.
          moreOrLessEquals(tester.getRect(row).right - 16, epsilon: 0.5),
        );
        expect(valueRect.top, moreOrLessEquals(labelRect.top, epsilon: 4));
        expect(value.style?.color, format.style?.color);
      });
    }
  });
}

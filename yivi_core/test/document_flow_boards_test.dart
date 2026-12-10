// Layout checks against the document flow boards of the redesign canvas
// (AppDocument: NFC off and the permission; numbered
// after the earlier boards they replace; the camera introduction, the camera
// and the chip read are the stage now, see document_stage_scene_test and
// nfc_reading_stages_test). Each test names the board it follows.
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/models/log_entry.dart" show CredentialFormat;
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/document_flow_footer.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/nfc_stage_pictures.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/widgets/nfc_stage_view.dart";
import "package:yivi_core/src/screens/session/issuance/document_issuance_permission.dart";
import "package:yivi_core/src/screens/session/issuance/issuance_permission.dart";
import "package:yivi_core/src/util/test_detection.dart";
import "package:yivi_core/src/widgets/feedback/done_check.dart";

import "support/document_screen_host.dart";
import "support/pump_translated.dart";
import "support/test_app.dart";

/// Whether the animations that loop on a timer run.
enum _Ticker { stopped, running }

/// What an age attribute says about the holder.
enum _Over { yes, no }

const _phone = Size(390, 844);
const _dutch = Locale("nl", "NL");

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  Locale locale = const Locale("en", "US"),
  _Ticker ticker = .stopped,
}) async {
  // The document screens as the sheet shows them; the looping pictures
  // (motion tests) on their own.
  tester.view
    ..physicalSize = _phone
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  Widget app = testApp(
    ticker == .running ? home : DocumentScreenHost(home),
    locale: locale,
  );
  // TestContext stops the animations that loop on a timer, so that
  // pumpAndSettle can finish.
  if (ticker == .stopped) app = TestContext(child: app);

  await pumpTranslated(tester, ProviderScope(child: app));
  // A looping animation never settles.
  ticker == .running ? await tester.pump() : await tester.pumpAndSettle();
}

Finder _primary() => find.byKey(const Key("bottom_bar_primary"));
Finder _secondary() => find.byKey(const Key("bottom_bar_secondary"));

TextStyle _styleOf(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style!;

void main() {
  group("G9 · NFC off", () {
    NfcStageScaffold stage({
      required Widget picture,
      required String title,
      required String body,
      required List<NfcStageAction> actions,
    }) => NfcStageScaffold(
      picture: picture,
      titleKey: title,
      bodyKey: body,
      textParams: const {"document": "paspoort"},
      actions: actions,
    );

    NfcStageAction cancel() => NfcStageAction.secondary(
      labelKey: "document_flow.cancel",
      onPressed: () {},
    );

    testWidgets("G9: NFC off, 220 picture, two buttons", (tester) async {
      await _pump(
        tester,
        stage(
          picture: const NfcOffIllustration(),
          title: "document_flow.nfc.off_title",
          body: "document_flow.nfc.off_body",
          actions: [
            NfcStageAction.primary(
              labelKey: "document_flow.nfc.open_settings",
              onPressed: () {},
            ),
            cancel(),
          ],
        ),
        locale: _dutch,
      );

      expect(find.text("Zet NFC aan"), findsOneWidget);
      expect(
        find.text("Daarmee leest je telefoon de chip in je paspoort."),
        findsOneWidget,
      );
      expect(find.text("Open NFC-instellingen"), findsOneWidget);
      expect(
        tester.getSize(find.byType(NfcOffIllustration)),
        const Size(220, 220),
      );
      expect(_primary(), findsOneWidget);
      expect(_secondary(), findsOneWidget);
    });
  });

  group("the buttons", () {
    testWidgets("a label that wraps at a large text size makes the button "
        "taller", (tester) async {
      await _pump(
        tester,
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: Scaffold(
              body: Center(
                child: DocumentFlowButton(
                  labelKey: "document_flow.nfc.open_settings",
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
        locale: _dutch,
      );

      final label = tester.getRect(find.text("Open NFC-instellingen"));
      final button = tester.getRect(find.byType(DocumentFlowButton));

      expect(button.height, greaterThan(DocumentFlowButton.height));
      expect(label.height, lessThanOrEqualTo(button.height));
    });

    testWidgets("a button without an action is announced as disabled", (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        const Scaffold(
          body: Center(
            child: DocumentFlowButton(
              labelKey: "document_flow.cancel",
              onPressed: null,
            ),
          ),
        ),
      );

      expect(
        tester.getSemantics(find.byType(DocumentFlowButton)),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
      );
      semantics.dispose();
    });
  });

  group("motion", () {
    testWidgets("G6: the check draws once, and is there at once under less "
        "motion", (tester) async {
      Future<void> pumpCheck() => _pump(
        tester,
        const Scaffold(body: Center(child: DoneCheck())),
        ticker: .running,
      );

      await tester.runAsync(() async {});
      await pumpCheck();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await tester.pumpAndSettle();
      expect(tester.binding.transientCallbackCount, 0);

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpCheck();
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group("G8 · permission for the document", () {
    final issuer = TrustedParty(
      id: "pbdf.pbdf",
      name: "Stichting Privacy by Design",
      url: null,
      parent: null,
      verified: true,
    );

    Attribute text(String claim, String name, String value) => Attribute(
      claimPath: [claim],
      displayName: name,
      value: AttributeValue(type: AttributeType.string, string: value),
    );

    Attribute age(int years, _Over answer) => Attribute(
      claimPath: ["over$years"],
      displayName: "Over $years",
      value: AttributeValue(type: AttributeType.string, string: answer.name),
    );

    Credential credential(String id) {
      return Credential(
        credentialId: id,
        hash: "hash-$id",
        name: "Paspoort",
        issuer: issuer,
        credentialInstanceIds: {},
        batchInstanceCountsRemaining: {CredentialFormat.sdjwtvc: 10},
        attributes: [
          text("documentNumber", "Documentnummer", "SPECI2021"),
          text("firstName", "Voornaam", "Willeke Liselotte"),
          age(12, .yes),
          age(21, .yes),
          age(65, .no),
        ],
        revoked: false,
        revocationSupported: false,
        issueUrl: null,
        expiryDate: DateTime(2031, 8, 2).millisecondsSinceEpoch ~/ 1000,
      );
    }

    Future<void> pumpPermission(
      WidgetTester tester, {
      String id = "pbdf.pbdf.passport",
    }) => _pump(
      tester,
      IssuancePermission(
        issuedCredentials: [credential(id)],
        onGivePermission: () {},
        onDismiss: () {},
      ),
      locale: _dutch,
    );

    testWidgets("a document: the question page, its data as on the board", (
      tester,
    ) async {
      await pumpPermission(tester);

      expect(find.byType(DocumentIssuanceData), findsOneWidget);
      // Read from the chip: no issuer, the chip line and the check instead.
      expect(
        find.textContaining("Gelezen uit de chip van je paspoort"),
        findsOneWidget,
      );
      expect(find.byKey(const Key("issuance_read_check")), findsOneWidget);
      expect(find.textContaining("Van"), findsNothing);
    });

    testWidgets("a credential that is no document: its values", (tester) async {
      await pumpPermission(tester, id: "pbdf.pbdf.email");
      expect(find.byKey(const Key("issuance_source")), findsOneWidget);
      expect(find.textContaining("Uitgegeven door"), findsOneWidget);
      expect(find.byKey(const Key("issuance_read_check")), findsNothing);
      expect(find.byType(DocumentIssuanceData), findsNothing);
    });

    testWidgets("who gives it, the rows and the validity", (tester) async {
      await pumpPermission(tester);

      // "Paspoort toevoegen" as the page heading, the data under it.
      final heading = _styleOf(tester, "Paspoort toevoegen");
      expect(heading.fontSize, 24);
      expect(heading.fontWeight, FontWeight.w700);
      expect(
        tester.getRect(find.byType(DocumentIssuanceData)).top,
        greaterThan(
          tester.getRect(find.byKey(const Key("issuance_source"))).bottom,
        ),
      );

      final value = _styleOf(tester, "SPECI2021");
      expect(value.fontSize, 16);
      expect(value.fontWeight, FontWeight.w700);

      // A row: the label and the value; no line between the rows.
      final first = tester.getTopLeft(find.text("Documentnummer")).dy;
      final second = tester.getTopLeft(find.text("Voornaam")).dy;
      expect(second - first, 60);

      expect(find.text("Geldig tot"), findsOneWidget);
      expect(find.text("2 augustus 2031"), findsOneWidget);
      expect(find.text("Deelbaar"), findsOneWidget);
      expect(_styleOf(tester, "2 augustus 2031").fontWeight, FontWeight.w700);
    });

    testWidgets("the age row: summary, label, chips and a toggle", (
      tester,
    ) async {
      await pumpPermission(tester);

      expect(find.text("Ouder dan 21, niet ouder dan 65"), findsOneWidget);
      await tester.ensureVisible(find.text("Toon alle leeftijden"));
      await tester.pumpAndSettle();
      await tester.tap(find.text("Toon alle leeftijden"));
      await tester.pumpAndSettle();

      expect(find.text("Ouder dan"), findsOneWidget);
      expect(find.text("✓ 12"), findsOneWidget);
      expect(find.text("– 65"), findsOneWidget);
      final chip = tester.getRect(
        find
            .ancestor(of: find.text("✓ 12"), matching: find.byType(Container))
            .first,
      );
      expect(chip.height, 30);
      expect(
        tester.getRect(find.text("✓ 21")).left -
            tester.getRect(find.text("✓ 12")).right,
        greaterThan(0),
      );
      expect(find.text("Verberg leeftijden"), findsOneWidget);
    });

    testWidgets("one button; the close button declines", (tester) async {
      await pumpPermission(tester);

      expect(find.byKey(DocumentFlowButton.primaryKey), findsOneWidget);
      expect(find.byKey(DocumentFlowButton.secondaryKey), findsNothing);
      expect(find.text("Annuleer"), findsNothing);
    });

    testWidgets("the close button is on the right of the bar", (tester) async {
      await pumpPermission(tester);

      // The round glass close button of the redesign.
      final close = tester.getRect(find.bySemanticsLabel("Sluit"));
      expect(close.size, const Size(44, 44));
      expect(close.right, _phone.width - 16);
    });
  });
}

import "package:cupertino_ui/cupertino_ui.dart";
import "package:flutter_riverpod/misc.dart";
import "package:flutter_test/flutter_test.dart";
import "package:integration_test/integration_test.dart";
import "package:mrz_parser/mrz_parser.dart";
import "package:vcmrtd/vcmrtd.dart";
import "package:yivi_core/src/data/proof_of_age.dart";
import "package:yivi_core/src/providers/age_verification_provider.dart";
import "package:yivi_core/src/providers/document_reader_providers.dart";
import "package:yivi_core/src/providers/passport_issuer_provider.dart";
import "package:yivi_core/src/screens/add_data/widgets/proof_of_age_document_sheet.dart";
import "package:yivi_core/src/screens/embedded_issuance_flows/documents/mrz_reader_screen.dart";
import "package:yivi_core/src/screens/session/widgets/issuance_permission.dart";
import "package:yivi_core/src/screens/session/widgets/issuance_success_screen.dart";
import "package:yivi_core/src/widgets/credential_card/schemaless_yivi_credential_type_card.dart";

import "../helpers/document_reading_helpers.dart";
import "../helpers/eudi_stack_helpers.dart";
import "../helpers/helpers.dart";
import "../irma_binding.dart";
import "../util.dart";

const _passport = "pbdf-staging.pbdf.passport";
const _passportIssuer = "https://passport-issuer.staging.yivi.app";

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // this line makes sure the text entering works on Firebase iOS on-device integration tests
  binding.testTextInput.register();

  final irmaBinding = IntegrationTestIrmaBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;

  group("proof of age", () {
    setUp(() => irmaBinding.setUp());
    tearDown(() => irmaBinding.tearDown());

    testWidgets("reading a passport adds a proof of age", (tester) async {
      final reader = FakePassportReader(
        mrzResult: fakePassportMrz,
        statesDuringRead: [DocumentReaderConnecting(), DocumentReaderSuccess()],
      );
      final issuer = FakePassportIssuer(faceVerification: null);
      await _openAddDataList(
        tester,
        irmaBinding,
        ageVerificationOn: true,
        overrides: [
          passportReaderProvider.overrideWith2((mrz) {
            reader.setMrz(mrz);
            return reader;
          }),
          passportIssuerProvider.overrideWithValue(issuer),
        ],
      );

      await _scrollToTile(tester, proofOfAgeId);
      final tile = find.byKey(const Key("${proofOfAgeId}_tile"));
      expect(
        tester
            .widget<SchemalessYiviCredentialTypeCard>(
              find.ancestor(
                of: tile,
                matching: find.byType(SchemalessYiviCredentialTypeCard),
              ),
            )
            .credentialImageBase64,
        isNotNull,
        reason: "the logo of the scheme",
      );
      await tester.tapAndSettle(tile);
      await tester.tapAndSettle(
        find.descendant(
          of: find.byType(ProofOfAgeDocumentSheet),
          matching: find.byKey(const Key("${_passport}_tile")),
        ),
      );

      final scanner = find.byType(MrzReaderScreen<PassportMrzParser>);
      await tester.waitFor(scanner);
      tester
          .state<MrzReaderScreenState>(scanner)
          .widget
          .onSuccess(
            PassportMrzResult(
              documentNumber: "XR0000001",
              birthDate: DateTime(1990, 1, 1),
              expiryDate: DateTime(2030, 12, 31),
              countryCode: "NLD",
              documentType: "P",
              surnames: "",
              givenNames: "",
              nationalityCountryCode: "",
              sex: .male,
              personalNumber: "",
            ),
          );
      await tester.pumpAndSettle();
      await startNfcReading(tester, settle: false);

      // The offer has a transaction code; the user is not asked for it.
      await tester.pumpUntilFound(find.byType(IssuancePermission));
      expect(issuer.lastAgeVerificationData, isNotNull);
      expect(issuer.lastIssuedData, isNull);
      await tester.tapAndSettle(find.byKey(const Key("bottom_bar_primary")));
      await tester.waitFor(find.byType(IssuanceSuccessScreen));
      await tester.tapAndSettle(find.text("OK"));

      await tester.tapAndSettle(find.byKey(const Key("nav_button_data")));
      await tester.waitFor(find.byKey(const Key("${avDocType}_tile")));
    });

    testWidgets("is not in the list while the passport issuer has it off", (
      tester,
    ) async {
      await _openAddDataList(tester, irmaBinding, ageVerificationOn: false);

      await _scrollToTile(tester, _passport);
      expect(
        find.byKey(const Key("${proofOfAgeId}_tile"), skipOffstage: false),
        findsNothing,
      );
    });
  });
}

class _FakeAgeVerification extends AgeVerificationNotifier {
  final bool on;

  _FakeAgeVerification({required this.on});

  @override
  Future<void> refresh(Set<String> passportIssuers) async {
    // Answers later, like the real one: state cannot change during a build.
    await Future<void>.value();
    // Staging only: production would add a second one to the list.
    if (on) state = {_passportIssuer};
  }
}

Future<void> _openAddDataList(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding, {
  required bool ageVerificationOn,
  List<Override> overrides = const [],
}) async {
  await pumpAndUnlockApp(
    tester,
    irmaBinding.repository,
    providerOverrides: [
      ageVerificationProvider.overrideWith(
        () => _FakeAgeVerification(on: ageVerificationOn),
      ),
      ...overrides,
    ],
  );
  await tester.tapAndSettle(find.byIcon(CupertinoIcons.add_circled_solid));
}

Future<void> _scrollToTile(WidgetTester tester, String credentialId) =>
    tester.scrollUntilVisible(
      find.byKey(Key("${credentialId}_tile")),
      300,
      scrollable: find.byType(Scrollable).last,
    );

import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/schemaless/credential_store.dart";
import "package:yivi_core/src/models/schemaless/schemaless_events.dart";
import "package:yivi_core/src/screens/add_data/widgets/proof_of_age_document_sheet.dart";
import "package:yivi_core/src/theme/theme.dart";

CredentialDescriptor _document(String id, String name) => CredentialDescriptor(
  credentialId: id,
  name: name,
  issuer: TrustedParty(
    id: "pbdf.pbdf",
    name: "Yivi",
    url: null,
    parent: null,
    verified: true,
  ),
  category: null,
  attributes: const [],
  issueURL: "https://passport-issuer.example/",
);

void main() {
  testWidgets("lists the documents and hands back the one tapped", (
    tester,
  ) async {
    CredentialDescriptor? chosen;
    await tester.pumpWidget(
      IrmaTheme(
        builder: (_) => MaterialApp(
          home: Scaffold(
            body: ProofOfAgeDocumentSheet(
              documents: [
                _document("pbdf.pbdf.passport", "Passport"),
                _document("pbdf.pbdf.idcard", "ID card"),
              ],
              onChosen: (document) => chosen = document,
            ),
          ),
        ),
      ),
    );

    expect(find.text("Passport"), findsOneWidget);
    await tester.tap(find.text("ID card"));
    await tester.pump();

    expect(chosen?.credentialId, "pbdf.pbdf.idcard");
  });
}

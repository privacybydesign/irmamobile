import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../irma_binding.dart";
import "../util.dart";
import "helpers.dart";
import "ids.dart";

Future<void> issueIrmaTubeMember(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) => issueCredentials(tester, irmaBinding, {
  "irma-demo.IRMATube.member.type": "USER",
  "irma-demo.IRMATube.member.id": "123123",
});

Future<void> issueEmailAddress(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding, {
  Locale? locale,
  int? sdJwtBatchSize,
  String email = "test@example.com",
  String domain = "example.com",
}) async {
  await issueCredentials(
    tester,
    irmaBinding,
    {
      "irma-demo.sidn-pbdf.email.email": email,
      "irma-demo.sidn-pbdf.email.domain": domain,
    },
    sdJwtBatchSize: sdJwtBatchSize,
    locale: locale,
  );
}

Future<void> issueMobileNumber(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding, {
  String phone = "0612345678",
  Locale? locale,
  int? sdJwtBatchSize,
}) async {
  await issueCredentials(
    tester,
    irmaBinding,
    {"irma-demo.sidn-pbdf.mobilenumber.mobilenumber": phone},
    locale: locale,
    sdJwtBatchSize: sdJwtBatchSize,
  );
}

Future<void> issueMunicipalityAddress(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) => issueCredentials(tester, irmaBinding, {
  "irma-demo.gemeente.address.street": "Meander",
  "irma-demo.gemeente.address.houseNumber": "501",
  "irma-demo.gemeente.address.zipcode": "1234AB",
  "irma-demo.gemeente.address.city": "Arnhem",
  "irma-demo.gemeente.address.municipality": "Arnhem",
});

Future<void> issueIdin(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) => issueCredentials(tester, irmaBinding, {
  "irma-demo.idin.idin.initials": "W.L.",
  "irma-demo.idin.idin.familyname": "Bruijn",
  "irma-demo.idin.idin.dateofbirth": "10-04-1965",
  "irma-demo.idin.idin.gender": "V",
  "irma-demo.idin.idin.address": "Meander 501",
  "irma-demo.idin.idin.zipcode": "1234 AB",
  "irma-demo.idin.idin.city": "Arnhem",
  "irma-demo.idin.idin.country": "Netherlands",
});

Future<void> issueDemoIvidoLogin(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding, {
  bool continueOnSecondDevice = true,
}) => issueCredentials(tester, irmaBinding, {
  "irma-demo.ivido.login.identifier": "ea0cdf95-a412-41f1-9e8d-56c2af310af9",
}, continueOnSecondDevice: continueOnSecondDevice);

Map<String, String> createMunicipalityPersonalDataAttributes(Locale locale) {
  const credentialId = demoPersonalData;

  if (locale.languageCode == "nl") {
    return {
      "$credentialId.fullname": "W.L. de Bruijn",
      "$credentialId.initials": "W.L.",
      "$credentialId.firstnames": "Willeke Liselotte",
      "$credentialId.prefix": "de",
      "$credentialId.surname": "de Bruijn",
      "$credentialId.familyname": "Bruijn",
      "$credentialId.gender": "V",
      "$credentialId.dateofbirth": "10-04-1965",
      "$credentialId.over12": "Ja",
      "$credentialId.over16": "Ja",
      "$credentialId.over18": "Ja",
      "$credentialId.over21": "Ja",
      "$credentialId.over65": "Nee",
      "$credentialId.nationality": "Ja",
      "$credentialId.cityofbirth": "Arnhem",
      "$credentialId.countryofbirth": "Arnhem",
      "$credentialId.bsn": "999999990",
      "$credentialId.digidlevel": "Substantieel",
    };
  }

  if (locale.languageCode == "en") {
    return {
      "$credentialId.fullname": "W.L. de Bruijn",
      "$credentialId.initials": "W.L.",
      "$credentialId.firstnames": "Willeke Liselotte",
      "$credentialId.prefix": "de",
      "$credentialId.surname": "de Bruijn",
      "$credentialId.familyname": "Bruijn",
      "$credentialId.gender": "V",
      "$credentialId.dateofbirth": "10-04-1965",
      "$credentialId.over12": "Yes",
      "$credentialId.over16": "Yes",
      "$credentialId.over18": "Yes",
      "$credentialId.over21": "Yes",
      "$credentialId.over65": "No",
      "$credentialId.nationality": "Yes",
      "$credentialId.cityofbirth": "Arnhem",
      "$credentialId.countryofbirth": "Arnhem",
      "$credentialId.bsn": "999999990",
      "$credentialId.digidlevel": "Substantieel",
    };
  }

  throw "unsupported locale $locale";
}

Future<void> issueMunicipalityPersonalData(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding, {
  Locale locale = const Locale("en", "EN"),
  bool continueOnSecondDevice = true,
  int? sdJwtBatchSize,
}) async {
  final attributes = createMunicipalityPersonalDataAttributes(locale);
  await issueCredentials(
    tester,
    irmaBinding,
    attributes,
    locale: locale,
    continueOnSecondDevice: continueOnSecondDevice,
    sdJwtBatchSize: sdJwtBatchSize,
  );
}

Future<void> issueDemoCredentials(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  await issueEmailAddress(tester, irmaBinding);
  await issueMunicipalityPersonalData(tester, irmaBinding);
  await issueMunicipalityAddress(tester, irmaBinding);
}

Future<void> issueMijnOverheidRoot(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding, {
  String bsn = "999999990",
}) => issueCredentials(
  tester,
  irmaBinding,
  {"irma-demo.MijnOverheid.root.BSN": bsn},
  revocationKeys: {"irma-demo.MijnOverheid.root": generateRevocationKey()},
);

Future<void> issueMijnOverheidFullName(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding, {
  String firstnames = "Willeke Liselotte",
  String firstname = "Willeke",
  String familyname = "Bruijn",
  String prefix = "de",
}) => issueCredentials(tester, irmaBinding, {
  "irma-demo.MijnOverheid.fullName.firstnames": firstnames,
  "irma-demo.MijnOverheid.fullName.firstname": firstname,
  "irma-demo.MijnOverheid.fullName.familyname": familyname,
  "irma-demo.MijnOverheid.fullName.prefix": prefix,
});

Future<void> pumpFilledAppOnDataPage(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  await pumpAndUnlockApp(
    tester,
    irmaBinding.repository,
    defaultLanguage: Locale("en"),
  );
  await fillApp(tester, irmaBinding);
  await tester.tapAndSettle(find.byKey(const Key("ok_button")));
  await tester.tapAndSettle(find.byKey(const Key("nav_button_data")));
}

Future<void> fillApp(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  await issueIrmaTubeMember(tester, irmaBinding);
  await issueDemoCredentials(tester, irmaBinding);
  await issueDemoIvidoLogin(tester, irmaBinding);
}

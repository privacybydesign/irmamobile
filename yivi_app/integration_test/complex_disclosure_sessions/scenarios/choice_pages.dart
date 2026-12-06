import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../../disclosure_session/disclosure_helpers.dart";
import "../../helpers/helpers.dart";
import "../../helpers/issuance_helpers.dart";
import "../../irma_binding.dart";
import "../../util.dart";
import "../complex_disclosure_helpers.dart";

final _page = find.byKey(const Key("which_card_sheet"));
final _sheet = find.byKey(const Key("add_sheet"));
final _change = find.byKey(const Key("change_page"));

Finder _onChangePage(String text) =>
    find.descendant(of: _change, matching: find.text(text));

/// Two e-mail addresses in the app, a request for one: on "Which card do
/// you share?". Returns the address shared before the page opened.
Future<String> _toChoicePage(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding, {
  List<String> emails = const ["a@one.example", "b@two.example"],
}) async {
  await pumpAndUnlockApp(tester, irmaBinding.repository);
  await issueEmails(tester, irmaBinding, emails);
  await startDcql(tester, irmaBinding, {
    "credentials": [mailQuery("mail")],
  });
  final shared = await shownOf(tester, emails);
  await changeChoice(tester, 0);
  expect(_page, findsOneWidget);
  expect(find.byKey(const Key("choice_back")), findsOneWidget);
  return shared;
}

/// A choice page, adding started from it, the sheet closed on its first
/// page: still on the choice page; back: on the change page, nothing
/// changed.
Future<void> choicePageCloseAddSheetTest(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  final shared = await _toChoicePage(tester, irmaBinding);
  await tester.tapAndSettle(find.byKey(const Key("which_card_add")));
  expect(_sheet, findsOneWidget);
  // Its first page: no back arrow, its close button is the way out.
  expect(
    find.descendant(
      of: find.byKey(const Key("glass_sheet")),
      matching: find.byKey(const Key("irma_app_bar_leading")),
    ),
    findsNothing,
  );
  await tester.tapAndSettle(
    find
        .descendant(of: _sheet, matching: find.bySemanticsLabel("Close"))
        .hitTestable()
        .first,
  );
  await tester.waitUntilDisappeared(_sheet);
  expect(_page, findsOneWidget);
  await tester.tapAndSettle(find.byKey(const Key("choice_back")));
  await tester.waitUntilDisappeared(_page);
  expect(_change, findsOneWidget);
  expect(_onChangePage(shared), findsOneWidget);
}

/// The same, but the card is added: on the change page, the new card
/// chosen.
Future<void> choicePageAddCardTest(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  await _toChoicePage(tester, irmaBinding);
  await startAdding(tester, emailId);
  await issueEmailAddress(
    tester,
    irmaBinding,
    sdJwtBatchSize: 10,
    email: "c@three.example",
    domain: "three.example",
  );
  // The sheet and the choice page went together.
  expect(_page, findsNothing);
  expect(_change, findsOneWidget);
  expect(_onChangePage("c@three.example"), findsOneWidget);
  await toOverview(tester);
  expect(inValues("c@three.example"), findsOneWidget);
}

/// A choice with one card: the page has "Done" and no radio.
Future<void> oneCardChoiceDoneTest(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  await _toChoicePage(tester, irmaBinding, emails: const ["a@one.example"]);
  expect(find.byKey(const Key("which_card_choose")), findsNothing);
  expect(find.byKey(const Key("choice_done")), findsOneWidget);
  final row = findSheetOwnedRows();
  expect(row, findsOneWidget);
  // No radio: the row is not a button.
  expect(
    find.descendant(of: row, matching: find.byType(GestureDetector)),
    findsNothing,
  );
  await tester.tapAndSettle(find.byKey(const Key("choice_done")));
  await tester.waitUntilDisappeared(_page);
  expect(_change, findsOneWidget);
}

/// The line under the overview's heading opens the requestor's page, with a back
/// arrow; "Technical details" is a page over it; back twice returns.
Future<void> partyPageTest(
  WidgetTester tester,
  IntegrationTestIrmaBinding irmaBinding,
) async {
  await pumpAndUnlockApp(tester, irmaBinding.repository);
  await issueEmails(tester, irmaBinding, const ["a@one.example"]);
  await startDcql(tester, irmaBinding, {
    "credentials": [mailQuery("mail")],
  });
  final overview = find.byKey(const Key("share_overview"));
  expect(overview, findsOneWidget);
  await tester.tapAndSettle(find.byKey(const Key("share_party_line")));
  final page = find.byKey(const Key("requestor_trust_page"));
  expect(page, findsOneWidget);
  expect(find.byKey(const Key("trust_page_back")), findsOneWidget);
  final tech = find.byKey(const Key("trust_sheet_technical_details"));
  await tester.ensureVisible(tech);
  await tester.pumpAndSettle();
  await tester.tapAndSettle(tech);
  expect(find.byKey(const Key("technical_details_page")), findsOneWidget);
  await tester.tapAndSettle(find.byKey(const Key("technical_details_back")));
  expect(find.byKey(const Key("technical_details_page")), findsNothing);
  expect(page, findsOneWidget);
  await tester.tapAndSettle(find.byKey(const Key("trust_page_back")));
  expect(page, findsNothing);
  expect(overview, findsOneWidget);
}

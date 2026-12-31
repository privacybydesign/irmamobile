import "activity_test.dart" as activity_test;
import "biometric_test.dart" as biometric_test;
import "data_search_test.dart" as search_test;
import "disclose_sdjwt_over_openid4vp_test.dart" as openid4vp_test;
import "disclosure_session/disclosure_session_test_all.dart"
    as disclosure_session;
import "driving_licence_card_test.dart" as driving_licence_card_test;
import "embedded_issuance_flows/driving_licence_test.dart"
    as driving_licence_test;
import "embedded_issuance_flows/email_issuance_test.dart"
    as email_issuance_test;
import "embedded_issuance_flows/id_card_test.dart" as id_card_test;
import "embedded_issuance_flows/passport_test.dart" as passport_test;
import "embedded_issuance_flows/proof_of_age_test.dart" as proof_of_age_test;
import "embedded_issuance_flows/sms_issuance_test.dart" as sms_issuance_test;
import "enroll_test.dart" as enroll_test;
import "eudi_disclosure_sessions/eudi_disclosure_sessions_test_all.dart"
    as eudi_disclosure_sessions;
import "external_browser_credtypes_test.dart" as external_browser_test;
import "idle_lock_test.dart" as idle_lock_test;
import "issuance_test.dart" as issuance_test;
import "issue_sdjwt_over_irma_test.dart" as irma_sdjwt_test;
// import "issue_wizard_test.dart" as issue_wizard_test;
import "login_test.dart" as login_test;
import "mdoc_disclosure_sessions/mdoc_disclosure_sessions_test_all.dart"
    as mdoc_disclosure_sessions;
import "mdoc_issuance_test.dart" as mdoc_issuance_test;
import "more_tab_test.dart" as more_tab_test;
import "new_terms_test.dart" as new_terms;
import "notifications_test.dart" as notifications_test;
import "openid4vci_authcode_issuance_test.dart"
    as openid4vci_authcode_issuance_test;
import "openid4vci_issuance_test.dart" as openid4vci_issuance_test;
import "qr_on_pin_screen_test.dart" as qr_on_pin_screen_test;
import "reorder_cards_test.dart" as reorder_cards_test;
import "required_update_test.dart" as required_update_test;
import "rooted_warning_test.dart" as rooted_warning_test;
import "settings_test.dart" as settings_test;
import "statuslist_revocation_test.dart" as statuslist_revocation_test;
import "store_review_test.dart" as store_review_test;
import "vcdm_test.dart" as vcdm_test;

/// Wrapper to execute all tests at once.
void main() {
  external_browser_test.main();
  irma_sdjwt_test.main();
  openid4vci_issuance_test.main();
  openid4vci_authcode_issuance_test.main();
  mdoc_issuance_test.main();
  mdoc_disclosure_sessions.main();
  openid4vp_test.main();
  eudi_disclosure_sessions.main();
  statuslist_revocation_test.main();
  vcdm_test.main();
  reorder_cards_test.main();
  new_terms.main();
  search_test.main();
  qr_on_pin_screen_test.main();
  rooted_warning_test.main();
  required_update_test.main();
  enroll_test.main();
  biometric_test.main();
  idle_lock_test.main();
  login_test.main();
  settings_test.main();
  issuance_test.main();
  more_tab_test.main();
  activity_test.main();
  driving_licence_card_test.main();
  store_review_test.main();
  disclosure_session.main();
  // issue_wizard_test.main();
  notifications_test.main();
  passport_test.main();
  proof_of_age_test.main();
  driving_licence_test.main();
  id_card_test.main();
  sms_issuance_test.main();
  email_issuance_test.main();
}

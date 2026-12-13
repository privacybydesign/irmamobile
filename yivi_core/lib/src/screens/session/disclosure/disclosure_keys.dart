import "package:flutter/widgets.dart";

/// The keys of the disclosure overview, the add step, the add picker and the
/// bottom bar, and the one key the choice pages share; the integration tests
/// find the screens by them. The other keys of the choice and change pages
/// are written where they are used.
abstract final class DisclosureKeys {
  // The overview.
  static const overview = Key("share_overview");
  static const values = Key("share_values");
  static const pile = Key("share_pile");
  static const change = Key("share_change");
  static const optionalHint = Key("share_optional_hint");
  static Key optionalCard(int choice) => Key("share_optional_card_$choice");
  static const keepCard = Key("share_keep_card");
  static const lead = Key("share_lead");
  static const title = Key("share_title");

  /// The party header's line, which opens the party's page.
  static const partyLine = Key("share_party_line");

  /// A long list: the pill that scrolls on, and the fade above the bar.
  static const more = Key("share_more");
  static Key offered(int n) => Key("share_offered_card_$n");

  // The add step.
  static const addStep = Key("add_step");
  static const addStepLine = Key("add_step_line");
  static const addStepHelp = Key("add_step_help");
  static const addStepWrongKind = Key("add_step_wrong_kind");

  /// The one card to add (or that cannot be added), drawn: its picture.
  static const addPicture = Key("add_step_picture");
  static const addReopen = Key("add_step_reopen");
  static const addSection = Key("add_step_section");
  static const next = Key("share_next");

  // The add picker and the offer.
  static const addPicker = Key("add_picker");
  static Key addPickerRow(int option) => Key("add_picker_row_$option");
  static const offerWarning = Key("add_offer_warning");
  static const offerDontAdd = Key("add_offer_dont_add");

  // The choice pages: the button that confirms the choice.
  static const choiceDone = Key("choice_done");

  // The bottom bar.
  static const button = Key("share_button");
  static const reason = Key("share_reason");
  static const trustWash = Key("share_trust_wash");
  static const message = Key("share_message");
  static const anywayDialog = Key("share_anyway_dialog");
  static const anywayCancel = Key("share_anyway_cancel");
  static const anywayConfirm = Key("share_anyway_confirm");
  static const scrollView = Key("share_scroll_view");
  static const panel = Key("share_panel");
}

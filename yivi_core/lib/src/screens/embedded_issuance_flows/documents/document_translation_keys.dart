import "package:vcmrtd/vcmrtd.dart";

extension DocumentTranslationKeys on DocumentType {
  String get _segment => switch (this) {
    .passport => "passport",
    .identityCard => "id_card",
    .residencePermit => "residence_permit",
    .drivingLicence => "driving_licence",
  };

  /// The document's name, to fill the `{document}` placeholder of
  /// `document_flow.nfc.*` texts.
  String get nameKey => "document_flow.document.$_segment";

  /// Names the NFC progress ring for screen readers.
  String get readingLabelKey => "document_flow.nfc.reading_label.$_segment";
}

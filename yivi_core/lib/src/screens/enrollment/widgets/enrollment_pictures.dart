import "package:flutter_svg/flutter_svg.dart";
import "package:material_ui/material_ui.dart";

import "../../../util/adaptive_layout.dart";

/// The pictures of the enrollment steps, in the picture language of the
/// built-in cards: the picture panel of a card on its own (as the map on the
/// address card), a bright card colour with everything on it in white and
/// the details in the ground's own colour, over a faint card ornament.
///
/// One drawing for the light and the dark theme: the ground is saturated
/// enough to stand out on both.
enum EnrollmentPicture {
  /// Terms of use: a document with a ticked box and a seal, on orange.
  terms(_terms),

  /// Privacy: a shield with a lock, on green.
  privacy(_privacy),

  /// Error reports: a report with a pulse line and a send badge, on indigo.
  errorReports(_errorReports);

  const EnrollmentPicture(this.svg);

  final String svg;

  /// The panel is 148 by 106, with 4 under it for its shadow.
  static const double aspect = 148 / 110;
}

/// [picture] at the top of an enrollment step or of a sheet opened from
/// one, [width] wide. On a step held upright ([raised]) only the picture
/// sits [lift] higher than its place in the layout: the text under it stays
/// where it is.
class EnrollmentPictureView extends StatelessWidget {
  final EnrollmentPicture picture;
  final double width;
  final bool raised;

  const EnrollmentPictureView({
    super.key,
    required this.picture,
    required this.width,
    this.raised = false,
  });

  static const double lift = 28;

  /// How wide the picture is on a step's page and in a sheet.
  static double pageWidth(BuildContext context) =>
      isTabletWindow(context) ? 192 : 160;

  /// How wide it is on a step that is mostly its picture (error reports).
  static double largeWidth(BuildContext context) =>
      isTabletWindow(context) ? 220 : 176;

  @override
  Widget build(BuildContext context) {
    final drawn = ExcludeSemantics(
      child: SvgPicture.string(
        picture.svg,
        width: width,
        height: width / EnrollmentPicture.aspect,
      ),
    );
    return raised
        ? Transform.translate(offset: const Offset(0, -lift), child: drawn)
        : drawn;
  }
}

const _terms = r'''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 148 110">
<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F4743B"/><stop offset="1" stop-color="#D94B1C"/></linearGradient><clipPath id="c"><rect width="148" height="106" rx="16"/></clipPath></defs>
<rect width="148" height="106" rx="16" fill="#0E2A47" fill-opacity="0.14" transform="translate(0 4)"/>
<g clip-path="url(#c)"><rect width="148" height="106" fill="url(#g)"/>
<g fill="none" stroke="#FFFFFF" stroke-opacity="0.16" stroke-width="1"><path d="M-4 14q5-3 10 0t10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0"/><path d="M-4 23q5-3 10 0t10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0"/><path d="M-4 32q5-3 10 0t10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0"/><path d="M-4 41q5-3 10 0t10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0"/><path d="M-4 50q5-3 10 0t10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0"/><path d="M-4 59q5-3 10 0t10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0"/><path d="M-4 68q5-3 10 0t10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0"/><path d="M-4 77q5-3 10 0t10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0"/><path d="M-4 86q5-3 10 0t10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0"/><path d="M-4 95q5-3 10 0t10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0 10 0"/></g><path d="M53 13H88L101 26V83a6 6 0 0 1-6 6H53a6 6 0 0 1-6-6V19a6 6 0 0 1 6-6z" fill="#FFFFFF" fill-opacity="1"/><path d="M88 13l13 13h-9a4 4 0 0 1-4-4z" fill="#E65F2B" fill-opacity="0.18"/><rect x="55" y="23" width="24" height="4" rx="2" fill="#E65F2B"/>
<g fill="#E65F2B" fill-opacity="0.45"><rect x="55" y="34" width="38" height="3" rx="1.5"/><rect x="55" y="41" width="34" height="3" rx="1.5"/><rect x="55" y="48" width="37" height="3" rx="1.5"/><rect x="55" y="55" width="22" height="3" rx="1.5"/></g>
<rect x="55" y="65" width="9" height="9" rx="3" fill="#E65F2B" fill-opacity="0.16"/><path d="M57.3 69.600l1.7 1.7 3-3.3" fill="none" stroke="#E65F2B" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"/><rect x="68" y="68" width="13" height="3" rx="1.5" fill="#E65F2B" fill-opacity="0.45"/>
<path d="M91 79l-4.5 15 5.5-3 3.5 5 2.5-13zM103 79l4.5 15-5.5-3-3.5 5-2.5-13z" fill="#FFFFFF"/><circle cx="97" cy="74" r="14.5" fill="#E65F2B"/>
<circle cx="97" cy="74" r="12" fill="#FFFFFF"/><circle cx="97" cy="74" r="8.4" fill="none" stroke="#E65F2B" stroke-opacity="0.6" stroke-dasharray="1.4 1.6"/><path d="M92.8 74.300l3 3 5.6-6.2" fill="none" stroke="#E65F2B" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<rect x="0.5" y="0.5" width="147" height="105" rx="15.5" fill="none" stroke="#FFFFFF" stroke-opacity="0.3"/>
</svg>
''';

const _privacy = r'''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 148 110">
<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1FB877"/><stop offset="1" stop-color="#0C8A55"/></linearGradient><clipPath id="c"><rect width="148" height="106" rx="16"/></clipPath></defs>
<rect width="148" height="106" rx="16" fill="#0E2A47" fill-opacity="0.14" transform="translate(0 4)"/>
<g clip-path="url(#c)"><rect width="148" height="106" fill="url(#g)"/>
<g fill="none" stroke="#FFFFFF" stroke-opacity="0.2" stroke-width="1" stroke-width="1.2" stroke-dasharray="2 4" stroke-linecap="round"><circle cx="74" cy="51" r="46"/><circle cx="74" cy="51" r="60"/><circle cx="74" cy="51" r="74"/></g><path d="M74 13l30 10v24c0 21-13 35-30 43-17-8-30-22-30-43V23z" fill="#FFFFFF"/><path d="M74 13v77c-17-8-30-22-30-43V23z" fill="#0C8A55" fill-opacity="0"/>
<path d="M67 50v-6a7 7 0 0 1 14 0v6" fill="none" stroke="#15A166" stroke-width="3.6" stroke-linecap="round"/><rect x="62" y="50" width="24" height="19" rx="5" fill="#15A166"/><circle cx="74" cy="57.5" r="2.7" fill="#FFFFFF"/><rect x="72.8" y="58" width="2.4" height="6.5" rx="1.2" fill="#FFFFFF"/>
</g>
<rect x="0.5" y="0.5" width="147" height="105" rx="15.5" fill="none" stroke="#FFFFFF" stroke-opacity="0.3"/>
</svg>
''';

const _errorReports = r'''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 148 110">
<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#6B72F2"/><stop offset="1" stop-color="#4244D4"/></linearGradient><clipPath id="c"><rect width="148" height="106" rx="16"/></clipPath></defs>
<rect width="148" height="106" rx="16" fill="#0E2A47" fill-opacity="0.14" transform="translate(0 4)"/>
<g clip-path="url(#c)"><rect width="148" height="106" fill="url(#g)"/>
<path d="M-4 52h22l7-16 10 34 7-18h14M96 52h10l6-12 8 22 5-10h24" fill="none" stroke="#FFFFFF" stroke-opacity="0.2" stroke-width="1" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/><path d="M53 13H88L101 26V83a6 6 0 0 1-6 6H53a6 6 0 0 1-6-6V19a6 6 0 0 1 6-6z" fill="#FFFFFF" fill-opacity="1"/><path d="M88 13l13 13h-9a4 4 0 0 1-4-4z" fill="#565BE3" fill-opacity="0.18"/><rect x="55" y="23" width="24" height="4" rx="2" fill="#565BE3"/><rect x="55" y="30" width="15" height="3" rx="1.5" fill="#565BE3" fill-opacity="0.45"/>
<rect x="55" y="39" width="38" height="20" rx="4" fill="#565BE3" fill-opacity="0.12"/><path d="M58 49h6l3.5-7 5 13 3.5-6h14" fill="none" stroke="#565BE3" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<g fill="#565BE3" fill-opacity="0.45"><rect x="55" y="66" width="26" height="3" rx="1.5"/><rect x="55" y="73" width="20" height="3" rx="1.5"/></g><circle cx="97" cy="74" r="14.5" fill="#565BE3"/>
<circle cx="97" cy="74" r="12" fill="#FFFFFF"/><path d="M90.5 74.500l13-6-4.8 13-2.2-5.300z" fill="#565BE3"/>
</g>
<rect x="0.5" y="0.5" width="147" height="105" rx="15.5" fill="none" stroke="#FFFFFF" stroke-opacity="0.3"/>
</svg>
''';

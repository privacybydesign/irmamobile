import "package:flutter/widgets.dart";

import "../../../util/adaptive_layout.dart";

/// The four ways an enrollment page lays out.
enum EnrollmentLayout {
  /// A phone held upright: the page's `about` fills the top, the action
  /// sits low.
  uprightPhone,

  /// A tablet held upright: one centred column.
  uprightTablet,

  /// A phone held sideways: the picture and the title on the left, the rest
  /// and the buttons on the right.
  phoneSideways,

  /// A tablet held sideways: only the picture on the left, the title, the
  /// text, the rows and the buttons on the right.
  tabletSideways;

  static EnrollmentLayout of(BuildContext context) {
    final tablet = isTabletWindow(context);
    if (isWiderThanHigh(context)) {
      return tablet ? tabletSideways : phoneSideways;
    }
    return tablet ? uprightTablet : uprightPhone;
  }

  /// Two columns.
  bool get sideways => this == phoneSideways || this == tabletSideways;
  bool get tablet => this == uprightTablet || this == tabletSideways;
}

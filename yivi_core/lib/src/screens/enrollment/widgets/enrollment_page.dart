import "dart:math";

import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../widgets/bars/floating_bar_placement.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/layout/centred_max_width.dart";
import "../../../widgets/layout/fill_scroll_view.dart";
import "../../../widgets/text/translated_text.dart";
import "enrollment_bar.dart";

/// Whether an enrollment page lays out in two columns: whenever the screen
/// is wider than high, on a phone and on a tablet.
bool enrollmentSideways(BuildContext context) => isWiderThanHigh(context);

/// The four ways an enrollment page lays out.
enum EnrollmentLayout {
  /// A phone held upright: [EnrollmentPage.about] fills the top, the action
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
    if (enrollmentSideways(context)) {
      return tablet ? tabletSideways : phoneSideways;
    }
    return tablet ? uprightTablet : uprightPhone;
  }

  bool get sideways => this == phoneSideways || this == tabletSideways;
  bool get tablet => this == uprightTablet || this == tabletSideways;
}

/// On a tablet, the room between the picture, the title, the rows and the
/// buttons: more air than on a phone.
const double enrollmentTabletGap = 36;

/// The height of the bar with the back and Skip buttons.
const double _topBarHeight = YiviIconButton.size;

/// One page of the enrollment, in every size, by one rule:
/// - wider than high (a phone or tablet held sideways): two columns, what
///   the page is about ([about]) on the left, what to do ([action]) on the
///   right, under the thumb; on a tablet with more room between them;
/// - a phone held upright: [about] fills the top and [action] sits low, its
///   lowest button where the app's bottom-bar buttons are;
/// - a tablet held upright: one centred column of at most
///   [readableColumnWidth].
///
/// [trailing] (close) floats in a bar at the top. On the steps the
/// page leaves room for the [EnrollmentBar] over it ([EnrollmentBarSpace]).
/// Either part scrolls when it does not fit (a small phone, large text, the
/// keyboard up).
class EnrollmentPage extends StatelessWidget {
  final Widget? about;
  final Widget action;
  final Widget? trailing;

  /// A bar of its own at the top instead of [trailing] (the failed step's,
  /// with the back arrow and its title).
  final PreferredSizeWidget? appBar;

  /// On a phone held upright, [about] starts at the top instead of in the
  /// middle of the room above [action] (a page that reads from the top).
  final bool aboutAtTop;

  /// Gives [action] the full height of its column on a phone held
  /// sideways, so it can keep its buttons at the bottom and scroll the rest.
  final bool fillAction;

  const EnrollmentPage({
    super.key,
    this.about,
    required this.action,
    this.trailing,
    this.appBar,
    this.fillAction = false,
    this.aboutAtTop = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final sideways = enrollmentSideways(context);
    final tablet = isTabletWindow(context);
    final hasBar = trailing != null;
    final barSpace = max(
      hasBar ? _topBarHeight + YiviSpace.x8 : 0.0,
      EnrollmentBarSpace.of(context),
    );

    final Widget body;
    if (sideways && tablet) {
      body = _TabletSideways(about: about, action: action, top: barSpace);
    } else if (sideways) {
      body = _PhoneSideways(
        about: about,
        action: action,
        top: barSpace,
        fillAction: fillAction,
      );
    } else if (tablet) {
      body = _UprightTablet(about: about, action: action, top: barSpace);
    } else {
      body = _UprightPhone(
        about: about,
        action: action,
        top: barSpace,
        aboutAtTop: aboutAtTop,
        // Read here: inside the Scaffold the keyboard is taken off already.
        keyboard: MediaQuery.viewInsetsOf(context).bottom > 0,
      );
    }

    return Scaffold(
      backgroundColor: palette.background,
      appBar: appBar,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned.fill(child: body),
            if (hasBar)
              Positioned(
                left: YiviSpace.pageSide,
                right: YiviSpace.pageSide,
                top: FloatingBarPlacement.topGap(context),
                child: SizedBox(
                  height: _topBarHeight,
                  child: Row(children: [const Spacer(), ?trailing]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Fills the height it is given and centres [child] in it, scrolling when
/// [child] is taller.
class _Centred extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const _Centred({required this.child, this.padding = EdgeInsets.zero});

  @override
  Widget build(BuildContext context) {
    return FillScrollView(
      padding: padding,
      child: Center(child: child),
    );
  }
}

/// The page runs to the bottom of the screen (the SafeArea above takes the
/// sides and the top): clear of the home indicator, or [least] from the
/// keyboard or the edge.
double _sidewaysBottom(BuildContext context, double least) =>
    max(least, MediaQuery.paddingOf(context).bottom);

/// A phone held sideways: two equal columns, the picture and the title on
/// the left, the rest and the buttons on the right.
class _PhoneSideways extends StatelessWidget {
  final Widget? about;
  final Widget action;
  final double top;
  final bool fillAction;

  const _PhoneSideways({
    required this.about,
    required this.action,
    required this.top,
    required this.fillAction,
  });

  @override
  Widget build(BuildContext context) {
    final padding = EdgeInsets.only(
      top: top,
      bottom: _sidewaysBottom(context, 16),
    );
    // The bar over the steps is only the back arrow, at the left: the right
    // column has the whole height.
    final actionPadding = padding.copyWith(top: min(top, YiviSpace.x16));
    final columns = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: YiviSpace.x24,
      children: [
        if (about != null)
          Expanded(
            child: _Centred(padding: padding, child: about!),
          ),
        Expanded(
          child: fillAction
              ? Padding(padding: actionPadding, child: action)
              : _Centred(padding: actionPadding, child: action),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: YiviSpace.pageSide),
      child: CentredMaxWidth(maxWidth: wideColumnsMaxWidth, child: columns),
    );
  }
}

/// The right column of a step on a phone held sideways
/// ([EnrollmentPage.fillAction]): [content] in the middle of the room above
/// [buttons], scrolling where it is too high for it; [buttons] stay at the
/// bottom.
class EnrollmentSidewaysAction extends StatelessWidget {
  final Widget content;
  final Widget buttons;

  /// The least room between [content] and [buttons].
  final double gap;

  const EnrollmentSidewaysAction({
    super.key,
    required this.content,
    required this.buttons,
    required this.gap,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: FillScrollView(
          padding: EdgeInsets.only(bottom: gap),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [content],
          ),
        ),
      ),
      buttons,
    ],
  );
}

/// A tablet held sideways: the picture centred in the left half, the title,
/// the text, the rows and the buttons in the right one.
class _TabletSideways extends StatelessWidget {
  final Widget? about;
  final Widget action;
  final double top;

  const _TabletSideways({
    required this.about,
    required this.action,
    required this.top,
  });

  @override
  Widget build(BuildContext context) {
    final padding = EdgeInsets.only(
      top: top,
      bottom: _sidewaysBottom(context, 20),
    );
    final columns = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 80,
      children: [
        if (about != null)
          Expanded(
            child: _Centred(padding: padding, child: about!),
          ),
        Expanded(
          child: _Centred(padding: padding, child: action),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x48),
      child: CentredMaxWidth(maxWidth: wideColumnsMaxWidth, child: columns),
    );
  }
}

class _UprightTablet extends StatelessWidget {
  final Widget? about;
  final Widget action;
  final double top;

  const _UprightTablet({
    required this.about,
    required this.action,
    required this.top,
  });

  @override
  Widget build(BuildContext context) {
    return _Centred(
      padding: EdgeInsets.fromLTRB(
        YiviSpace.x48,
        top + YiviSpace.x24,
        YiviSpace.x48,
        YiviSpace.x24,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: readableColumnWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: enrollmentTabletGap,
          children: [?about, action],
        ),
      ),
    );
  }
}

class _UprightPhone extends StatelessWidget {
  final Widget? about;
  final Widget action;
  final double top;
  final bool aboutAtTop;
  final bool keyboard;

  const _UprightPhone({
    required this.about,
    required this.action,
    required this.top,
    required this.aboutAtTop,
    required this.keyboard,
  });

  @override
  Widget build(BuildContext context) {
    // The keyboard takes the bottom: the action then ends just above it.
    final bottom = keyboard
        ? YiviSpace.x16
        : FloatingBarPlacement.buttonBottom(context);
    // At least the height of the screen: the empty first child and the two
    // equal gaps put [about] in the middle of the room above [action]. No
    // intrinsic sizes, which a field with a LayoutBuilder cannot give.
    return FillScrollView(
      padding: EdgeInsets.fromLTRB(YiviSpace.x16, top, YiviSpace.x16, bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!aboutAtTop) const SizedBox.shrink(),
          if (about != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: YiviSpace.x16),
              child: aboutAtTop ? about : Center(child: about),
            ),
          action,
        ],
      ),
    );
  }
}

/// An enrollment page's title: 24, or 34 on a tablet.
class EnrollmentTitle extends StatelessWidget {
  final String translationKey;
  final TextAlign? textAlign;

  const EnrollmentTitle(this.translationKey, {super.key, this.textAlign});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final tablet = isTabletWindow(context);
    return TranslatedText(
      translationKey,
      isHeader: true,
      textAlign: textAlign,
      style: palette
          .display(tablet ? 34 : 24, weight: FontWeight.w700)
          .copyWith(height: tablet ? 42 / 34 : 32 / 24),
    );
  }
}

/// The explanation under an enrollment page's title.
class EnrollmentLead extends StatelessWidget {
  final String translationKey;
  final TextAlign? textAlign;

  const EnrollmentLead(this.translationKey, {super.key, this.textAlign});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final tablet = isTabletWindow(context);
    return TranslatedText(
      translationKey,
      textAlign: textAlign,
      style: palette
          .body(tablet ? 17 : 16)
          .copyWith(height: tablet ? 26 / 17 : 24 / 16),
    );
  }
}

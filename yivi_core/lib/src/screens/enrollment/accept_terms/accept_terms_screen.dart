import "package:flutter_i18n/flutter_i18n.dart";
import "package:flutter_svg/svg.dart";
import "package:material_ui/material_ui.dart";

import "../../../../package_name.dart";
import "../../../theme/theme.dart";
import "../../../widgets/translated_text.dart";
import "../introduction/widgets/introduction_animation_wrapper.dart";
import "../widgets/enrollment_nav_bar.dart";
import "widgets/error_reporting_check_box.dart";
import "widgets/terms_check_box.dart";

/// The first screen of the app: what Yivi is, and the terms to accept.
class AcceptTermsScreen extends StatefulWidget {
  final bool isAccepted;
  final Function(bool) onToggleAccepted;
  final VoidCallback onContinue;

  const AcceptTermsScreen({
    required this.isAccepted,
    required this.onToggleAccepted,
    required this.onContinue,
  });

  @override
  State<AcceptTermsScreen> createState() => _AcceptTermsScreenState();
}

class _AcceptTermsScreenState extends State<AcceptTermsScreen> {
  // Someone who opens this screen with the terms accepted comes back from a
  // later step, and has seen the animation.
  late final bool _skipAnimation = widget.isAccepted;
  final _pictureKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final theme = IrmaTheme.of(context);
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    final picture = SvgPicture.asset(
      yiviAsset("enrollment/introduction_1.svg"),
      key: _pictureKey,
    );

    final terms = Padding(
      padding: EdgeInsets.all(theme.defaultSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TranslatedText(
            "enrollment.introduction.title",
            style: theme.textTheme.displayLarge,
          ),
          SizedBox(height: theme.defaultSpacing),
          TermsCheckBox(
            isAccepted: widget.isAccepted,
            onToggleAccepted: widget.onToggleAccepted,
          ),
          SizedBox(height: theme.smallSpacing),
          ErrorReportingCheckBox(),
          SizedBox(height: theme.defaultSpacing),

          // Before any data is processed: where to read what happens with it.
          TranslatedText(
            "enrollment.terms_and_conditions.privacy_policy_markdown",
            key: const Key("enrollment_privacy_policy_link"),
            translationParams: {
              "privacy_url": FlutterI18n.translate(
                context,
                "more_tab.privacy_policy_link",
              ),
            },
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );

    final content = Column(
      children: [
        Expanded(
          child: isLandscape
              ? Row(
                  children: [
                    Flexible(flex: 4, child: Center(child: picture)),
                    Flexible(
                      flex: 5,
                      child: SingleChildScrollView(child: terms),
                    ),
                  ],
                )
              : LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: IntrinsicHeight(
                        child: Column(
                          children: [
                            // The picture takes the height that the text
                            // leaves, so the checkboxes are on the screen of a
                            // small phone too. In a Stack its own height does
                            // not count.
                            Expanded(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 100,
                                ),
                                child: Stack(
                                  children: [Positioned.fill(child: picture)],
                                ),
                              ),
                            ),
                            terms,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        EnrollmentNavBar(
          onContinue: widget.isAccepted ? widget.onContinue : null,
        ),
      ],
    );

    return Scaffold(
      body: SafeArea(
        bottom: isLandscape,
        child: _skipAnimation
            ? content
            : IntroductionAnimationWrapper(
                pictureKey: _pictureKey,
                child: content,
              ),
      ),
    );
  }
}

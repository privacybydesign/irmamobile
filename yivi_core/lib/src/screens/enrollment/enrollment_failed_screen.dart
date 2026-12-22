import "package:material_ui/material_ui.dart";

import "../../../package_name.dart";
import "../../models/session.dart";
import "../../theme/theme.dart";
import "../../widgets/irma_app_bar.dart";
import "../../widgets/irma_bottom_bar.dart";
import "../../widgets/irma_error_scaffold_body.dart";
import "../../widgets/irma_info_scaffold_body.dart";
import "../../widgets/link.dart";
import "../../widgets/translated_text.dart";
import "../../widgets/yivi_bottom_sheet.dart";

class EnrollmentFailedScreen extends StatelessWidget {
  /// Why registering the app failed.
  final SessionError error;
  final VoidCallback onPrevious;

  /// Registers again with the PIN and e-mail address that were entered.
  final VoidCallback onRetryEnrollment;

  const EnrollmentFailedScreen({
    required this.error,
    required this.onPrevious,
    required this.onRetryEnrollment,
  });

  /// The request to the server got no answer. Nearly always the phone is
  /// offline; the server being down or a wrong clock on the phone look the same
  /// from here.
  bool get _noConnection => error.errorType == "transport";

  /// The illustration gives way to the text: what to do has to be on the
  /// screen of a small phone too, without scrolling. [available] is the height
  /// the illustration and the text share.
  double _illustrationHeight(BuildContext context, double available) {
    // About two lines of title and four of text, and the space around them.
    final text = MediaQuery.textScalerOf(context).scale(170) + 136;
    return (available - text).clamp(96.0, 286.0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = IrmaTheme.of(context);

    return Scaffold(
      appBar: IrmaAppBar(
        titleTranslationKey: _noConnection
            ? "enrollment.no_internet.app_bar"
            : "ui.error",
        leading: YiviBackButton(onTap: onPrevious),
      ),
      bottomNavigationBar: IrmaBottomBar(
        primaryButtonLabel: "ui.retry",
        onPrimaryPressed: onRetryEnrollment,
      ),
      body: _noConnection
          ? Column(
              key: const Key("enrollment_no_internet"),
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => IrmaInfoScaffoldBody(
                      imagePath: yiviAsset(
                        "error/no_connection_illustration.svg",
                      ),
                      imageHeight: _illustrationHeight(
                        context,
                        constraints.maxHeight,
                      ),
                      titleTranslationKey: "enrollment.no_internet.title",
                      bodyTranslationKey: "enrollment.no_internet.explanation",
                    ),
                  ),
                ),
                // Below the part that scrolls, so the question is on the screen
                // however small the phone or large the text.
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    theme.defaultSpacing,
                    theme.smallSpacing,
                    theme.defaultSpacing,
                    theme.defaultSpacing,
                  ),
                  child: Link(
                    key: const Key("enrollment_why_internet_link"),
                    label: "enrollment.no_internet.why.question",
                    textAlign: TextAlign.center,
                    onTap: () => showYiviBottomSheet(
                      context: context,
                      titleKey: "enrollment.no_internet.why.question",
                      child: const _WhyInternet(),
                    ),
                  ),
                ),
              ],
            )
          : const IrmaErrorScaffoldBody(type: ErrorType.general),
    );
  }
}

class _WhyInternet extends StatelessWidget {
  const _WhyInternet();

  @override
  Widget build(BuildContext context) {
    final theme = IrmaTheme.of(context);

    return Padding(
      padding: EdgeInsets.all(theme.defaultSpacing),
      child: TranslatedText(
        "enrollment.no_internet.why.answer",
        key: const Key("enrollment_why_internet_answer"),
        style: theme.textTheme.bodyMedium,
      ),
    );
  }
}

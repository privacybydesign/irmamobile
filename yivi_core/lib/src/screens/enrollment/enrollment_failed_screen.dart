import "package:material_ui/material_ui.dart";

import "../../models/session.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/adaptive_layout.dart";
import "../../util/i18n.dart";
import "../../widgets/bars/action_bar.dart";
import "../../widgets/bars/app_bar.dart";
import "../../widgets/buttons/pill_buttons.dart";
import "../../widgets/feedback/error_badge.dart";
import "../../widgets/feedback/error_status_screen.dart";
import "widgets/enrollment_page.dart";

/// Setting up the app failed: says why, in a sentence with the actual reason
/// ([enrollmentFailureReason]), with the full error behind "Show technical
/// details" to read or copy. Without internet it says that instead.
class EnrollmentFailedScreen extends StatelessWidget {
  final SessionError error;
  final VoidCallback onPrevious;
  final VoidCallback onRetryEnrollment;

  const EnrollmentFailedScreen({
    super.key,
    required this.error,
    required this.onPrevious,
    required this.onRetryEnrollment,
  });

  @override
  Widget build(BuildContext context) {
    final offline = error.errorType == SessionError.transport;
    final appBar = YiviAppBar(
      titleTranslationKey: "ui.error",
      leading: YiviBackButton(onTap: onPrevious),
    );
    final message = offline
        ? context.tr("error.types.no_internet")
        : context.tr("enrollment.failed.message", {
            "reason": enrollmentFailureReason(error),
          });
    if (isTabletWindow(context)) {
      return _TabletFailedPage(
        appBar: appBar,
        titleKey: offline ? "error.no_internet_title" : "error.title",
        message: message,
        details: error.toString(),
        onRetry: onRetryEnrollment,
      );
    }
    return ErrorStatusScreen(
      appBar: appBar,
      actions: ActionBar.single(
        label: context.tr("ui.retry"),
        onTap: onRetryEnrollment,
      ),
      type: ErrorType.general,
      title: offline ? context.tr("error.no_internet_title") : null,
      message: message,
      details: error.toString(),
    );
  }
}

/// On a tablet, the failure in the layout of the done page: the badge in the
/// lock's place, Retry right under the text at its width instead of across
/// the bottom; upright one centred column, sideways the badge on the left.
class _TabletFailedPage extends StatelessWidget {
  final PreferredSizeWidget appBar;
  final String titleKey;
  final String message;
  final String details;
  final VoidCallback onRetry;

  const _TabletFailedPage({
    required this.appBar,
    required this.titleKey,
    required this.message,
    required this.details,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final sideways = enrollmentSideways(context);
    final align = sideways ? TextAlign.start : TextAlign.center;
    final badge = const Center(child: ErrorBadge());
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: sideways
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        EnrollmentTitle(titleKey, textAlign: align),
        const SizedBox(height: YiviSpace.x8),
        Text(
          message,
          textAlign: align,
          style: palette.body(17).copyWith(height: 26 / 17),
        ),
      ],
    );
    final action = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: TextLink(
            key: const Key("error_details_toggle"),
            label: context.tr("error.button_show_error"),
            onPressed: () => showErrorDetailsSheet(context, details),
          ),
        ),
        const SizedBox(height: enrollmentTabletGap),
        PrimaryPillButton(
          key: const Key("bottom_bar_primary"),
          label: context.tr("ui.retry"),
          size: PillSize.large,
          onPressed: onRetry,
        ),
      ],
    );
    return EnrollmentPage(
      appBar: appBar,
      about: sideways
          ? badge
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                badge,
                const SizedBox(height: enrollmentTabletGap),
                text,
              ],
            ),
      action: sideways
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                text,
                const SizedBox(height: enrollmentTabletGap),
                action,
              ],
            )
          : action,
    );
  }
}

/// The most telling part of [error], in a line: what the server said, else
/// the error underneath, else what it is about, else its kind.
String enrollmentFailureReason(SessionError error) {
  final remote = error.remoteError;
  for (final text in [
    remote?.description,
    remote?.message,
    remote?.errorName,
    error.wrappedError,
    error.info,
    error.errorType,
  ]) {
    final t = text?.trim() ?? "";
    if (t.isNotEmpty) return t;
  }
  return "";
}

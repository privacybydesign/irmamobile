import "package:cupertino_ui/cupertino_ui.dart" show CupertinoSwitch;
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../models/error_event.dart";
import "../../providers/preferences_provider.dart";
import "../../sentry/sentry.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/announce.dart";
import "../../util/haptics.dart";
import "../../util/i18n.dart";
import "../../widgets/bars/action_bar.dart";
import "../../widgets/bars/app_bar.dart";
import "../../widgets/buttons/pill_buttons.dart";
import "../../widgets/feedback/error_status_screen.dart";
import "../../widgets/surfaces/surface_card.dart";
import "../need_help/help_problem.dart";
import "../need_help/need_help_screen.dart";

/// An error, with the ask to send its technical details to Yivi: a card
/// under the message, and once sent the offer to send them automatically
/// from now on (the setting, when it is off).
class ErrorScreen extends ConsumerStatefulWidget {
  final VoidCallback? onTapClose;
  final VoidCallback? onReportError;

  final ErrorType type;
  final String? details;
  final bool reportable;

  /// When set, "Hulp nodig?" is a button next to OK: the user first gets an
  /// answer, and the error report goes along if they end up at Yivi. Sending
  /// the report without asking for help is the card under the message.
  final HelpContext? helpContext;

  /// Instead of the type's heading and text, e.g. to say who caused the
  /// error. Both take [translationParams].
  final String? titleTranslationKey;
  final String? bodyTranslationKey;
  final Map<String, String>? translationParams;

  /// Display an error screen. The user can optionally choose to report those error details to Sentry.
  factory ErrorScreen({
    required VoidCallback onTapClose,
    ErrorType type = ErrorType.general,
    String? details,
    bool reportable = true,
    HelpContext? helpContext,
    String? titleTranslationKey,
    String? bodyTranslationKey,
    Map<String, String>? translationParams,
  }) => ErrorScreen._(
    onTapClose: onTapClose,
    type: type,
    details: details,
    reportable: reportable,
    onReportError: reportable
        // One report per error, also when the user mails Yivi support next.
        ? helpContext?.errorReport?.send ??
              () => reportError(details, null, userInitiated: true)
        : null,
    helpContext: helpContext,
    titleTranslationKey: titleTranslationKey,
    bodyTranslationKey: bodyTranslationKey,
    translationParams: translationParams,
  );

  /// Display an error screen for an ErrorEvent. The user can choose to report the error to Sentry.
  factory ErrorScreen.fromEvent({
    VoidCallback? onTapClose,
    required ErrorEvent error,
    bool reportable = true,
  }) => ErrorScreen._(
    // Fatal events are unrecoverable, so closing the error is not possible.
    onTapClose: error.fatal ? null : onTapClose,
    type: ErrorType.general,
    details: error.toString(),
    reportable: reportable,
    onReportError: reportable
        ? () => reportError(error.exception, error.stack, userInitiated: true)
        : null,
  );

  const ErrorScreen._({
    this.onTapClose,
    this.onReportError,
    required this.type,
    this.details,
    required this.reportable,
    this.helpContext,
    this.titleTranslationKey,
    this.bodyTranslationKey,
    this.translationParams,
  }) : super(key: const ValueKey("error_screen"));

  @override
  ConsumerState<ErrorScreen> createState() => _ErrorScreenState();
}

class _ErrorScreenState extends ConsumerState<ErrorScreen> {
  bool _hasReported = false;

  /// Whether reports were already sent automatically when the error came
  /// up: there is then nothing to offer after sending this one.
  late final bool _automatic = ref.read(reportErrorsProvider);

  bool get _reported =>
      _hasReported || (widget.helpContext?.errorReport?.sent ?? false);

  void _onTapReport() {
    widget.onReportError?.call();
    setState(() {
      _hasReported = true;
    });
    announce(context, context.tr("error.report_sent"));
  }

  Future<void> _openHelp() async {
    await openNeedHelp(context, helpContext: widget.helpContext);
    // A mail to Yivi support sent the report along.
    if (mounted) setState(() {});
  }

  /// The ask to send the report, or that it was sent.
  Widget? _report(BuildContext context) {
    if (widget.onReportError == null) return null;
    if (!_reported) return _ReportAsk(onSend: _onTapReport);
    return _ReportSent(
      always: _automatic ? null : ref.watch(reportErrorsProvider),
      onAlways: ref.read(preferencesProvider).reportErrors.set,
    );
  }

  @override
  Widget build(BuildContext context) {
    String? tr(String? key) =>
        key == null ? null : context.tr(key, widget.translationParams);
    final help = widget.helpContext;

    return ErrorStatusScreen(
      appBar: YiviAppBar(
        titleTranslationKey: "error.details_title",
        leading: widget.onTapClose != null
            ? YiviBackButton(onTap: widget.onTapClose)
            : null,
      ),
      type: widget.type,
      details: widget.details,
      title: tr(widget.titleTranslationKey),
      message: tr(widget.bodyTranslationKey),
      report: _report(context),
      actions: ActionBar(
        actions: [
          if (widget.onTapClose != null)
            ActionBar.primary(
              label: context.tr("error.button_ok"),
              onTap: widget.onTapClose,
            ),
          if (help != null)
            ActionBar.secondary(
              label: context.tr("more_tab.need_help"),
              onTap: _openHelp,
            ),
        ],
      ),
    );
  }
}

/// "Will you help us fix this?": what is sent and what never is, and the
/// button that sends it.
class _ReportAsk extends StatelessWidget {
  final VoidCallback onSend;

  const _ReportAsk({required this.onSend});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return SurfaceCard(
      key: const Key("error_report_ask"),
      padding: const EdgeInsets.all(YiviSpace.x16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr("error.ask_title"),
            style: palette.display(17).copyWith(color: palette.text),
          ),
          const SizedBox(height: YiviSpace.x4),
          Text(
            context.tr("error.ask_text"),
            style: palette.paragraphSmall.copyWith(
              height: 20 / 14,
              color: palette.secondaryText,
            ),
          ),
          const SizedBox(height: 14),
          PillButton(
            key: const Key("error_send_report_link"),
            style: PillStyle.tinted,
            label: context.tr("error.button_send_report"),
            onPressed: onSend,
          ),
        ],
      ),
    );
  }
}

/// "Sent. Thank you!", and with [always] the offer to send reports
/// automatically from now on: the switch of Settings.
class _ReportSent extends StatelessWidget {
  /// The setting; null leaves the offer out (it was already on).
  final bool? always;
  final ValueChanged<bool> onAlways;

  const _ReportSent({required this.always, required this.onAlways});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final always = this.always;
    void toggle(bool value) {
      Haptics.select();
      onAlways(value);
    }

    return SurfaceCard(
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: YiviSpace.x16,
              vertical: 14,
            ),
            child: Row(
              spacing: 10,
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  size: 22,
                  color: palette.successInk,
                ),
                Expanded(
                  child: Text(
                    context.tr("error.report_sent"),
                    key: const Key("error_report_sent"),
                    style: palette.rowTitle.copyWith(
                      fontWeight: FontWeight.w600,
                      color: palette.successTextInk,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (always != null) ...[
            Divider(height: 1, thickness: 1, color: palette.divider),
            MergeSemantics(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => toggle(!always),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: YiviSpace.x16,
                    vertical: YiviSpace.x12,
                  ),
                  child: Row(
                    spacing: YiviSpace.x12,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr("error.always_title"),
                              style: palette.rowTitle.copyWith(
                                fontWeight: FontWeight.w600,
                                color: palette.text,
                              ),
                            ),
                            Text(
                              context.tr("error.always_text"),
                              style: palette.rowSubtitle.copyWith(
                                height: 19 / 13,
                                color: palette.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      CupertinoSwitch(
                        key: const Key("error_report_always"),
                        value: always,
                        onChanged: toggle,
                        // On is green, as the switches in Settings.
                        activeTrackColor: YiviPalette.successMark,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

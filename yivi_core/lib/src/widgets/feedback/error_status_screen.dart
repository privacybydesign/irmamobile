import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../../theme/yivi_corners.dart";
import "../../theme/yivi_edges.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../theme/yivi_tone.dart";
import "../../util/adaptive_layout.dart";
import "../../util/announce.dart";
import "../../util/haptics.dart";
import "../../util/i18n.dart";
import "../buttons/pill_buttons.dart";
import "../sheet/sheet.dart";
import "error_badge.dart";
import "status_body.dart";
import "status_screen.dart";

enum ErrorType { general, expired, pairingRejected }

/// An error screen: a red badge with an exclamation mark (for an expired
/// session an amber disc with a clock), a heading, what went wrong, the ask
/// to send a report ([report]), and the technical details behind a link
/// that opens them in a sheet.
class ErrorStatusScreen extends StatelessWidget {
  static const _titleKeys = {
    ErrorType.general: "error.title",
    ErrorType.expired: "error.expired_title",
    ErrorType.pairingRejected: "error.title",
  };

  static const _messageKeys = {
    ErrorType.general: "error.types.general",
    ErrorType.expired: "error.types.expired",
    ErrorType.pairingRejected: "error.types.pairing_rejected",
  };

  final PreferredSizeWidget? appBar;
  final ErrorType type;
  final String? details;
  final Widget? actions;

  /// Instead of the type's heading and text, e.g. to say who caused the
  /// error.
  final String? title;
  final String? message;

  /// Above the technical details: the ask to send the report, or that it
  /// was sent.
  final Widget? report;

  const ErrorStatusScreen({
    super.key,
    this.appBar,
    required this.type,
    this.details,
    this.actions,
    this.title,
    this.message,
    this.report,
  });

  @override
  Widget build(BuildContext context) {
    final expired = type == ErrorType.expired;
    final details = this.details;
    return StatusScreen(
      appBar: appBar,
      actions: actions,
      body: StatusBody(
        icon: expired ? Icons.schedule_rounded : null,
        art: expired ? null : const ErrorBadge(),
        tone: expired ? YiviTone.warning : YiviTone.danger,
        title: title ?? context.tr(_titleKeys[type]!),
        message: message ?? context.tr(_messageKeys[type]!),
        footer: report == null && details == null
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: YiviSpace.x8,
                children: [
                  ?report,
                  if (details != null)
                    // Under the text: in the middle, or at its start when
                    // the text stands beside the badge (sideways).
                    Align(
                      alignment: isWiderThanHigh(context)
                          ? AlignmentDirectional.centerStart
                          : Alignment.center,
                      child: TextLink(
                        key: const Key("error_details_toggle"),
                        label: context.tr("error.button_show_error"),
                        onPressed: () => showSheet<void>(
                          context: context,
                          standalone: true,
                          builder: (_) => _ErrorDetailsSheet(details: details),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

/// [details] in the sheet the "Show technical details" link opens, for a
/// page that shows an error in its own layout (setting up the app failed,
/// on a tablet).
Future<void> showErrorDetailsSheet(BuildContext context, String details) =>
    showSheet<void>(
      context: context,
      standalone: true,
      builder: (_) => _ErrorDetailsSheet(details: details),
    );

/// The error's technical details in a sheet: monospace text that can be
/// selected, and a button that copies all of it.
class _ErrorDetailsSheet extends StatefulWidget {
  final String details;

  const _ErrorDetailsSheet({required this.details});

  @override
  State<_ErrorDetailsSheet> createState() => _ErrorDetailsSheetState();
}

class _ErrorDetailsSheetState extends State<_ErrorDetailsSheet> {
  var _copied = false;

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.details));
    Haptics.select();
    setState(() => _copied = true);
    announce(context, context.tr("error.copied"));
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return SheetPage.scroll(
      title: SheetTitle(context.tr("error.technical_details")),
      fit: true,
      padding: const EdgeInsets.fromLTRB(
        YiviSpace.x16,
        YiviSpace.x8,
        YiviSpace.x16,
        YiviSpace.x16,
      ),
      bottom: Padding(
        padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
        child: PillButton(
          key: const Key("error_details_copy"),
          style: PillStyle.outlined,
          size: PillSize.large,
          leading: Icon(
            _copied ? Icons.check_rounded : Icons.copy_rounded,
            size: 18,
            color: palette.isDark ? palette.text : palette.buttonInk,
          ),
          label: context.tr(_copied ? "error.copied" : "error.copy"),
          onPressed: _copy,
        ),
      ),
      child: Container(
        key: const Key("error_details"),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: YiviSpace.x12,
        ),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: YiviCorners.cardRadius,
          border: Border.fromBorderSide(YiviEdges.block(context)),
        ),
        child: SelectableText(
          widget.details,
          textAlign: TextAlign.start,
          style: TextStyle(
            fontFamily: "monospace",
            fontFamilyFallback: const ["Menlo", "Courier"],
            fontSize: 12,
            height: 18 / 12,
            color: palette.heading,
          ),
        ),
      ),
    );
  }
}

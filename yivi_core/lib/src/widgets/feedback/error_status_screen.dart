import "package:material_ui/material_ui.dart";

import "../../theme/yivi_corners.dart";
import "../../theme/yivi_edges.dart";
import "../../theme/yivi_motion.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../theme/yivi_tone.dart";
import "../../util/i18n.dart";
import "../buttons/pill_buttons.dart";
import "status_body.dart";
import "status_screen.dart";

enum ErrorType { general, expired, pairingRejected }

/// An error screen: a red (or, for an expired session, amber) disc, a
/// heading, what went wrong, a note asking to report it, and the technical
/// details behind a link that opens them in place.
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
  final bool reportable;
  final Widget? actions;

  /// Instead of the type's heading and text, e.g. to say who caused the
  /// error. With a [message] the note asking to report the error goes: the
  /// text says what to do.
  final String? title;
  final String? message;

  /// Above the technical details: sending the report as a link, or that it
  /// was sent.
  final Widget? report;

  const ErrorStatusScreen({
    super.key,
    this.appBar,
    required this.type,
    this.details,
    this.reportable = false,
    this.actions,
    this.title,
    this.message,
    this.report,
  });

  @override
  Widget build(BuildContext context) {
    final expired = type == ErrorType.expired;
    return StatusScreen(
      appBar: appBar,
      actions: actions,
      body: StatusBody(
        icon: expired ? Icons.schedule_rounded : Icons.warning_rounded,
        tone: expired ? YiviTone.warning : YiviTone.danger,
        title: title ?? context.tr(_titleKeys[type]!),
        message: message ?? context.tr(_messageKeys[type]!),
        note: reportable && message == null ? context.tr("error.report") : null,
        footer: report == null && details == null
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: YiviSpace.x8,
                children: [
                  ?report,
                  if (details != null) _ErrorDetails(details: details!),
                ],
              ),
      ),
    );
  }
}

/// "Show technical details": opens the error message in place, in a card
/// with a monospace text that can be selected and copied.
class _ErrorDetails extends StatefulWidget {
  final String details;

  const _ErrorDetails({required this.details});

  @override
  State<_ErrorDetails> createState() => _ErrorDetailsState();
}

class _ErrorDetailsState extends State<_ErrorDetails> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: TextLink(
            key: const Key("error_details_toggle"),
            label: context.tr(
              _open ? "error.button_hide_error" : "error.button_show_error",
            ),
            onPressed: () => setState(() => _open = !_open),
          ),
        ),
        AnimatedSize(
          duration: YiviMotion.quick,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Container(
                  key: const Key("error_details"),
                  margin: const EdgeInsets.only(top: YiviSpace.x12),
                  padding: const EdgeInsets.all(YiviSpace.x16),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: YiviCorners.cardRadius,
                    border: Border.fromBorderSide(YiviEdges.block(context)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: YiviSpace.x8,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          context.tr("error.details_title"),
                          style: palette.display(14),
                        ),
                      ),
                      SelectableText(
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
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

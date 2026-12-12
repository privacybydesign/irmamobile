import "package:flutter/services.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";

import "../../../../sentry/sentry.dart";
import "../../../../theme/yivi_palette.dart";
import "../../../../util/i18n.dart";
import "../../../../widgets/buttons/pill_buttons.dart";
import "../../../../widgets/feedback/dialog.dart";
import "../../../../widgets/text/translated_text.dart";

class NfcErrorDialog extends StatefulWidget {
  const NfcErrorDialog({required this.logs, this.sensitiveLogs});

  final String logs;
  final String? sensitiveLogs;

  @override
  State<NfcErrorDialog> createState() => _NfcErrorDialogState();
}

class _NfcErrorDialogState extends State<NfcErrorDialog> {
  bool _showSensitiveLogs = false;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return YiviDialog(
      title: context.tr("error.details_title"),
      body: Column(
        crossAxisAlignment: .stretch,
        children: [
          Row(
            mainAxisAlignment: widget.sensitiveLogs == null
                ? .end
                : .spaceBetween,
            children: [
              if (widget.sensitiveLogs != null)
                Flexible(
                  child: Row(
                    children: [
                      Checkbox(
                        value: _showSensitiveLogs,
                        onChanged: (_) {
                          setState(() {
                            _showSensitiveLogs = !_showSensitiveLogs;
                          });
                        },
                      ),
                      Flexible(
                        child: TranslatedText("error.show_sensitive_data"),
                      ),
                    ],
                  ),
                ),
              YiviIconButton(
                icon: Icons.copy,
                label: MaterialLocalizations.of(context).copyButtonLabel,
                // The sensitive logs hold data from the document's chip and
                // the MRZ-derived inputs for its access keys. They are only
                // shown, never copied: other apps can read the clipboard, and
                // on some devices it is synced to other devices. As with
                // sending to Yivi below, copying is off while they are shown.
                onTap: _showSensitiveLogs
                    ? null
                    : () {
                        Clipboard.setData(ClipboardData(text: widget.logs));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text("Copied to clipboard!")),
                        );
                      },
              ),
            ],
          ),
          // The log scrolls on its own, so the buttons stay in view.
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.4,
            ),
            child: SingleChildScrollView(
              child: Text(
                _showSensitiveLogs ? widget.sensitiveLogs! : widget.logs,
                style: palette.rowSubtitle.copyWith(
                  color: palette.secondaryText,
                ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        PrimaryPillButton(
          label: context.tr("error.button_send_to_irma"),
          size: PillSize.regular,
          // Can't share logs when sensitive data is enabled, so the user
          // understands they'll never send sensitive data to our Sentry logs.
          onPressed: _showSensitiveLogs
              ? null
              : () async {
                  reportError(
                    Exception(widget.logs),
                    StackTrace.current,
                    userInitiated: true,
                  );
                  if (context.mounted) {
                    context.pop();
                  }
                },
        ),
        PillButton(
          label: context.tr("error.button_ok"),
          style: PillStyle.text,
          size: PillSize.regular,
          onPressed: () => context.pop(),
        ),
      ],
    );
  }
}

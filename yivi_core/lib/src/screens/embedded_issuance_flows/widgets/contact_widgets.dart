import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../theme/yivi_tone.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/i18n.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/input/pill_text_field.dart";
import "../../../widgets/sheet/sheet_layout.dart";
import "../../../widgets/surfaces/icon_square.dart";
import "../../../widgets/surfaces/surface_card.dart";
import "../../../widgets/text/translated_text.dart";
import "resend_countdown.dart";

/// The label above a field on the e-mail and phone screens.
class ContactFieldLabel extends StatelessWidget {
  final String labelKey;
  final TextAlign textAlign;

  const ContactFieldLabel(
    this.labelKey, {
    super.key,
    this.textAlign = TextAlign.start,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Sideways it starts the right column, level with the explanation.
      padding: EdgeInsets.fromLTRB(
        YiviSpace.x4,
        useSheetColumns(context) ? 2 : 28,
        YiviSpace.x4,
        YiviSpace.x8,
      ),
      child: TranslatedText(
        labelKey,
        textAlign: textAlign,
        style: fieldLabelStyle(context),
      ),
    );
  }
}

/// The error under the code boxes, centred.
class ContactCodeError extends StatelessWidget {
  final String _text;

  /// The error saying [text], already in the user's language.
  const ContactCodeError.text(String text, {super.key}) : _text = text;

  @override
  Widget build(BuildContext context) =>
      FieldError(_text, align: TextAlign.center);
}

/// Where the code went, folded into one row, with "Change".
class ContactSentTo extends StatelessWidget {
  final String label;
  final String target;
  final bool email;
  final String changeLabel;
  final VoidCallback onChange;

  const ContactSentTo({
    required this.label,
    required this.target,
    required this.email,
    required this.changeLabel,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final (fill, ink) = palette.tone(
      email ? YiviTone.warning : YiviTone.success,
    );
    return SurfaceCard(
      key: const Key("contact_sheet_sent_to"),
      padding: const EdgeInsets.fromLTRB(
        YiviSpace.x12,
        YiviSpace.x12,
        YiviSpace.x8,
        YiviSpace.x12,
      ),
      child: Row(
        spacing: YiviSpace.x12,
        children: [
          ExcludeSemantics(
            child: IconSquare(
              icon: email ? Icons.mail_rounded : Icons.smartphone_rounded,
              fill: fill,
              ink: ink,
            ),
          ),
          Expanded(
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: palette.caption.copyWith(
                      color: palette.secondaryText,
                    ),
                  ),
                  Text(
                    target,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: palette
                        .body(15, weight: FontWeight.w600)
                        .copyWith(color: palette.text),
                  ),
                ],
              ),
            ),
          ),
          SmallPill(
            key: const Key("contact_sheet_change"),
            label: changeLabel,
            onPressed: onChange,
          ),
        ],
      ),
    );
  }
}

/// A hint under the code ("Not there? Check your spam.") and "Send again".
class _ContactResendRow extends StatelessWidget {
  final String hint;
  final String label;

  /// Null while a code cannot be sent again yet ("Send again in 0:42"):
  /// dimmed, without an action.
  final VoidCallback? onTap;

  const _ContactResendRow({
    required this.hint,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final inline = useSheetColumns(context) && !SheetSplit.isIn(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(YiviSpace.x4, YiviSpace.x8, 0, 0),
      child: Row(
        // Sideways, outside the split's narrow column, on one line: the link
        // right after the hint.
        spacing: inline ? YiviSpace.x16 : 0,
        children: [
          Flexible(
            fit: inline ? FlexFit.loose : FlexFit.tight,
            child: Semantics(
              liveRegion: true,
              child: Text(
                hint,
                style: palette.paragraph.copyWith(
                  height: 20 / 15,
                  color: palette.secondaryText,
                ),
              ),
            ),
          ),
          TextLink(
            key: const Key("contact_sheet_send_again"),
            label: label,
            onPressed: onTap,
          ),
        ],
      ),
    );
  }
}

/// Sending a code again, once [until] has passed ([ResendCountdown]); until
/// then dimmed, "Send again in 0:42".
class ContactResend extends StatelessWidget {
  final DateTime? until;
  final VoidCallback onResend;
  final String _hint;

  /// A [hint] and "Send again" on one row ([_ContactResendRow]).
  const ContactResend({
    super.key,
    required this.until,
    required String hint,
    required this.onResend,
  }) : _hint = hint;

  @override
  Widget build(BuildContext context) {
    return ResendCountdown(
      until: until,
      builder: (context, left) {
        final waiting = left == null
            ? null
            : context.tr("contact_sheet.send_again_in", {"time": left});
        final onTap = left == null ? onResend : null;
        return _ContactResendRow(
          hint: _hint,
          label: waiting ?? context.tr("contact_sheet.send_again"),
          onTap: onTap,
        );
      },
    );
  }
}

/// The field of the contact step (an e-mail address or a phone number):
/// what the step gives it.
abstract class ContactEntry extends StatefulWidget {
  final FocusNode focusNode;

  /// Called whenever what is typed turns valid or invalid.
  final ValueChanged<bool> onValidChanged;

  /// The keyboard's return key ("Next"): the step's way on.
  final VoidCallback onSubmitted;

  /// What was typed before, when coming back from the code.
  final String initial;

  const ContactEntry({
    super.key,
    required this.focusNode,
    required this.onValidChanged,
    required this.onSubmitted,
    required this.initial,
  });
}

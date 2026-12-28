import "package:flutter/gestures.dart" show kTouchSlop;
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:pinput/pinput.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../theme/yivi_tone.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/after_frame.dart";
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

/// The verification code as a row of boxes, the look of [CodeBox]: 48 by 60,
/// the outline turning link blue at the next box and red for a wrong code.
/// Pinput stays underneath for the letters in e-mail codes and the SMS
/// retriever on Android.
class ContactCodeField extends StatelessWidget {
  final Key? fieldKey;
  final TextEditingController controller;
  final FocusNode focusNode;
  final int length;
  final bool invalid;
  final SmsRetriever? smsRetriever;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onCompleted;

  /// Enter (on a hardware keyboard) or the keyboard's done key.
  final ValueChanged<String>? onSubmitted;
  final TextInputType keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  /// The boxes spread over the whole width, the first at the start and the
  /// last at the end (with the left-aligned page around them).
  final bool spread;

  /// The boxes at their own width and spacing, from the start (with the
  /// left-aligned page around them), instead of centred.
  final bool start;

  /// The boxes' height (60; 56 held sideways).
  final double boxHeight;

  const ContactCodeField({
    super.key,
    this.fieldKey,
    required this.controller,
    required this.focusNode,
    required this.length,
    this.invalid = false,
    this.smsRetriever,
    this.onChanged,
    this.onCompleted,
    this.onSubmitted,
    this.keyboardType = TextInputType.text,
    this.inputFormatters,
    this.spread = false,
    this.start = false,
    this.boxHeight = 60,
  });

  static const double _gap = YiviSpace.x8;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);

    // 48 wide, narrower when a long code would not fit.
    PinTheme box(Color border, double width) => PinTheme(
      width: width,
      height: boxHeight,
      textStyle: palette
          .display(26, weight: FontWeight.w700)
          .copyWith(color: palette.heading),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 2),
      ),
    );

    return Column(
      crossAxisAlignment: .stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final fits = (constraints.maxWidth - _gap * (length - 1)) / length;
            final width = fits.isFinite ? fits.clamp(32.0, 48.0) : 48.0;
            final gap = spread && constraints.maxWidth.isFinite && length > 1
                ? ((constraints.maxWidth - width * length) / (length - 1))
                      .clamp(_gap, double.infinity)
                : _gap;
            return Focus(
              // Only listens: the boxes' own field keeps the focus.
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: (_, event) => _onKey(event),
              child: _PasteOnTap(
                focusNode: focusNode,
                child: Semantics(
                  label: context.tr("accessibility.code_field", {
                    "count": "$length",
                  }),
                  child: Pinput(
                    key: fieldKey,
                    controller: controller,
                    focusNode: focusNode,
                    smsRetriever: smsRetriever,
                    keyboardType: keyboardType,
                    inputFormatters: inputFormatters ?? const [],
                    textCapitalization: .characters,
                    autofocus: true,
                    length: length,
                    mainAxisAlignment: spread || start ? .start : .center,
                    separatorBuilder: (_) => SizedBox(width: gap),
                    defaultPinTheme: box(
                      invalid ? palette.danger : palette.outline,
                      width,
                    ),
                    focusedPinTheme: box(
                      invalid ? palette.danger : palette.link,
                      width,
                    ),
                    errorPinTheme: box(palette.danger, width),
                    forceErrorState: invalid,
                    cursor: Container(
                      width: 2,
                      height: 26,
                      color: palette.link,
                    ),
                    onChanged: onChanged,
                    onCompleted: onCompleted,
                    onSubmitted: onSubmitted,
                    // A digit shows the moment it is typed, as in the system's
                    // code fields: no growing in, no fading outline.
                    pinAnimationType: .none,
                    animationDuration: Duration.zero,
                    // The keyboard already gives feedback on every key; Pinput's
                    // own on top of it made each digit buzz twice.
                    hapticFeedbackType: .disabled,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// A tap on boxes that already have the focus brings up the text menu
/// (Paste), as a tap on a focused text field does on iOS; on its own the
/// boxes' field offered it only after a long press.
class _PasteOnTap extends StatefulWidget {
  final FocusNode focusNode;
  final Widget child;

  const _PasteOnTap({required this.focusNode, required this.child});

  @override
  State<_PasteOnTap> createState() => _PasteOnTapState();
}

class _PasteOnTapState extends State<_PasteOnTap> {
  /// At the touch: whether the boxes had the focus and the menu was off.
  bool _offerMenu = false;

  /// The menu this showed is (probably) up: the next tap takes it away, as
  /// the field does, rather than bringing it straight back.
  bool _shown = false;
  Offset? _down;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() => _shown = false;

  EditableTextState? _editable() {
    EditableTextState? found;
    void visit(Element element) {
      if (found != null) return;
      if (element is StatefulElement && element.state is EditableTextState) {
        found = element.state as EditableTextState;
        return;
      }
      element.visitChildElements(visit);
    }

    context.visitChildElements(visit);
    return found;
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (event) {
      _down = event.position;
      _offerMenu = widget.focusNode.hasFocus && !_shown;
      _shown = false;
    },
    onPointerUp: (event) {
      final down = _down;
      _down = null;
      // A tap, not a drag or a long press (that has a menu of its own).
      if (!_offerMenu ||
          down == null ||
          (event.position - down).distance > kTouchSlop) {
        return;
      }
      // After the field has handled the tap (it hides the menu on one).
      afterFrame(() {
        if (!mounted || !widget.focusNode.hasFocus) return;
        _shown = _editable()?.showToolbar() ?? false;
      });
    },
    child: widget.child,
  );
}

extension on ContactCodeField {
  /// Whether [char] can go in the boxes: a digit in a numeric code, else a
  /// letter or a digit.
  bool _takes(String char) {
    final numeric =
        keyboardType == TextInputType.number ||
        (inputFormatters?.contains(FilteringTextInputFormatter.digitsOnly) ??
            false);
    return numeric
        ? RegExp(r"^[0-9]$").hasMatch(char)
        : RegExp(r"^[A-Za-z0-9]$").hasMatch(char);
  }

  /// A hardware keyboard (an iPad's, a simulator's, Bluetooth): a digit
  /// goes in the next box, Backspace empties the last, Enter sends a
  /// complete code. Done here, on the key itself, so a key never depends
  /// on the platform's text input reaching the hidden field under the
  /// boxes (on iOS it did not); handled keys don't reach it as well, so
  /// nothing is typed twice. With a modifier (paste, select all) the key
  /// goes on as usual.
  KeyEventResult _onKey(KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isMetaPressed ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final text = controller.text;
    final key = event.logicalKey;
    void set(String next) => controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    if (key == LogicalKeyboardKey.backspace) {
      if (text.isNotEmpty) set(text.substring(0, text.length - 1));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (text.length == length) onSubmitted?.call(text);
      return KeyEventResult.handled;
    }
    final char = event.character;
    if (char == null || char.length != 1 || !_takes(char)) {
      return KeyEventResult.ignored;
    }
    if (text.length < length) set(text + char);
    return KeyEventResult.handled;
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

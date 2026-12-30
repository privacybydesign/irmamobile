import "package:flutter/gestures.dart" show kTouchSlop;
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:pinput/pinput.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/after_frame.dart";
import "../../util/i18n.dart";

/// The verification code as a row of boxes, the look of [CodeBox]: 48 by 60,
/// the outline turning link blue at the next box and red for a wrong code.
/// Pinput stays underneath for the letters in e-mail codes and the SMS
/// retriever on Android.
class CodeField extends StatelessWidget {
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

  const CodeField({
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

extension on CodeField {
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

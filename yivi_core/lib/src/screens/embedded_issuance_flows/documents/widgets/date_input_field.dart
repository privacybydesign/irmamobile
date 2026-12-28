import "package:intl/intl.dart";
import "package:mask_text_input_formatter/mask_text_input_formatter.dart";
import "package:material_ui/material_ui.dart";

import "../../../../theme/yivi_palette.dart";
import "../../../../util/i18n.dart";
import "../../../../widgets/buttons/pill_buttons.dart";
import "manual_entry_layout.dart";

class DateInputField extends StatefulWidget {
  final TextEditingController controller;
  final Key fieldKey;
  final String labelText;
  final String requiredText;
  final String dateInvalidText;

  const DateInputField({
    required this.controller,
    required this.labelText,
    required this.requiredText,
    required this.dateInvalidText,
    required this.fieldKey,
    super.key,
  });

  @override
  State<DateInputField> createState() => _DateInputFieldState();
}

class _DateInputFieldState extends State<DateInputField> {
  late final MaskTextInputFormatter _dateMask;
  final _dateFormat = DateFormat("yyyy-MM-dd");

  @override
  void initState() {
    super.initState();
    // Create ONCE so the formatter/caret state is stable during typing.
    _dateMask = MaskTextInputFormatter(
      mask: "####-##-##",
      filter: {"#": RegExp(r"\d")},
      type: .lazy,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);

    return DocumentField(
      label: widget.labelText,
      field: TextFormField(
        key: widget.fieldKey,
        controller: widget.controller,
        keyboardType: .number,
        autocorrect: false,
        enableSuggestions: false,
        // No learning from what is typed (Gboard's incognito mode on Android).
        enableIMEPersonalizedLearning: false,
        textInputAction: .next,
        cursorColor: palette.link,
        style: documentFieldText(context),
        inputFormatters: [_dateMask],
        decoration: documentFieldDecoration(
          context,
          hint: context.tr("accessibility.date_format"),
          suffixIcon: YiviIconButton(
            icon: Icons.calendar_today_rounded,
            iconSize: 20,
            label: context.tr("accessibility.pick_date", {
              "field": widget.labelText,
            }),
            onTap: () async {
              final now = DateTime.now();
              final pickedDate = await showDatePicker(
                context: context,
                initialDatePickerMode: .day,
                initialEntryMode: .calendarOnly,
                initialDate: DateTime(now.year - 25),
                firstDate: DateTime(1900),
                lastDate: DateTime(2100),
              );
              if (pickedDate != null && mounted) {
                final text = _dateFormat.format(pickedDate);
                // Set both text and caret to end to avoid selection glitches.
                widget.controller.value = widget.controller.value.copyWith(
                  text: text,
                  selection: .collapsed(offset: text.length),
                  composing: .empty,
                );
              }
            },
          ),
        ),
        autovalidateMode: .onUserInteraction,
        validator: (value) {
          final v = value?.trim() ?? "";
          if (v.isEmpty) {
            return widget.requiredText;
          }
          final parsed = _dateFormat.tryParseStrict(v);
          if (parsed == null) {
            return widget.dateInvalidText;
          }
          // Round-trip to ensure canonical yyyy-MM-dd (no partials like 2025-13-40)
          if (_dateFormat.format(parsed) != v) {
            return widget.dateInvalidText;
          }
          return null;
        },
      ),
    );
  }
}

import "package:material_ui/material_ui.dart";

import "../../../../theme/yivi_palette.dart";
import "../../../../util/after_frame.dart";
import "../../../../util/i18n.dart";
import "../../../../widgets/input/pill_text_field.dart";
import "../../widgets/contact_widgets.dart";

final _emailPattern = RegExp(
  r"^(?:[a-zA-Z0-9_+-])+(?:[\.+](?:[a-zA-Z0-9_-])+)*@(?:[a-zA-Z0-9-]+\.)+[a-zA-Z]{2,}$",
);

bool isValidEmail(String value) => _emailPattern.hasMatch(value);

/// The e-mail address field of adding an e-mail address, with its
/// validation: kept in lower case, filled in with the address typed before
/// (when coming back from the code), and [onValidChanged] whenever it turns
/// valid or invalid. The contact step of the sheet shows it.
///
/// [EmailAddressEntryState.submittable] validates (showing what is wrong)
/// and returns the address to send to, or null.
class EmailAddressEntry extends ContactEntry {
  const EmailAddressEntry({
    super.key,
    required super.focusNode,
    required super.onValidChanged,
    required super.onSubmitted,
    required super.initial,
  });

  @override
  State<EmailAddressEntry> createState() => EmailAddressEntryState();
}

class EmailAddressEntryState extends State<EmailAddressEntry> {
  final _formKey = GlobalKey<FormState>();
  final _textController = TextEditingController();
  var _valid = false;
  var _showErrors = false;

  @override
  void initState() {
    super.initState();
    afterFrame(() {
      // The address typed before, when coming back from the code.
      final email = widget.initial;
      _textController.text = email;
      _setValid(isValidEmail(email));
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _setValid(bool valid) {
    if (valid == _valid) return;
    setState(() => _valid = valid);
    widget.onValidChanged(valid);
  }

  /// The address to send the code to, once it is valid; shows what is wrong
  /// otherwise.
  String? submittable() {
    setState(() => _showErrors = true);
    return _formKey.currentState!.validate() ? _textController.text : null;
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Semantics(
        label: context.tr("email_issuance.enter_email.label"),
        child: TextFormField(
          style: contactFieldText(context),
          cursorColor: YiviPalette.of(context).link,
          decoration: pillInputDecoration(
            context,
            hint: context.tr("email_issuance.enter_email.email_hint"),
          ),
          controller: _textController,
          focusNode: widget.focusNode,
          key: const Key("email_input_field"),
          keyboardType: .emailAddress,
          textInputAction: .next,
          onFieldSubmitted: (_) => widget.onSubmitted(),
          autofillHints: const [AutofillHints.email],
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: .none,
          autovalidateMode: _showErrors ? .onUserInteraction : .disabled,
          onChanged: (v) {
            final lower = v.toLowerCase();
            if (v != lower) {
              _textController.value = _textController.value.copyWith(
                text: lower,
                selection: TextSelection.collapsed(
                  offset: _textController.selection.baseOffset,
                ),
              );
            }
            _setValid(isValidEmail(lower));
          },
          validator: (v) {
            final value = (v ?? "").trim();
            if (value.isEmpty) {
              return context.tr("email_issuance.enter_email.required");
            }
            if (!isValidEmail(value)) {
              return context.tr("email_issuance.enter_email.invalid");
            }
            return null;
          },
        ),
      ),
    );
  }
}

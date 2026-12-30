import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../providers/preferences_provider.dart";
import "../../util/i18n.dart";
import "../../widgets/bars/action_bar.dart";
import "../../widgets/buttons/pill_buttons.dart";
import "../../widgets/feedback/dialog.dart";
import "../../widgets/text/translated_text.dart";

class TermsChangedListener extends ConsumerStatefulWidget {
  const TermsChangedListener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<TermsChangedListener> createState() =>
      _TermsChangedListenerState();
}

class _TermsChangedListenerState extends ConsumerState<TermsChangedListener> {
  StreamSubscription<bool>? _subscription;
  bool _dialogActive = false;

  @override
  void initState() {
    super.initState();
    final preferences = ref.read(preferencesProvider);
    final stream = preferences.acceptedLatestTerms.stream;

    _subscription = stream.listen((accepted) async {
      if (!accepted && mounted && !_dialogActive) {
        // making sure the dialog is only showing once, not in a stack...
        _dialogActive = true;
        await showDialog<void>(
          context: context,
          builder: (context) => const _TermsChangedDialog(),
        );
        _dialogActive = false;
      }
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

// ==================================================================================

class _TermsChangedDialog extends ConsumerWidget {
  const _TermsChangedDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(preferencesProvider);

    final termsUrl = prefs.termsUrlFor(context.lang);

    // `Navigator.of` (not GoRouter's `context.pop`) because the dialog
    // may be hosted in a local Navigator (e.g. `LockGate`'s overlay) that
    // sits above the GoRouter scope.
    return YiviDialog(
      key: const Key("terms_changed_dialog"),
      title: context.tr("new_terms_and_conditions.title"),
      body: TranslatedText(
        "new_terms_and_conditions.explanation_markdown",
        translationParams: {"terms_url": termsUrl},
      ),
      actions: [
        // The keys of the bottom bar this dialog used to have.
        PrimaryPillButton(
          key: ActionBar.primaryKey,
          label: context.tr("new_terms_and_conditions.accept"),
          size: PillSize.regular,
          onPressed: () async {
            await prefs.acceptLatestTerms(true);
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
        PillButton(
          key: ActionBar.secondaryKey,
          label: context.tr("new_terms_and_conditions.dismiss"),
          style: PillStyle.text,
          size: PillSize.regular,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

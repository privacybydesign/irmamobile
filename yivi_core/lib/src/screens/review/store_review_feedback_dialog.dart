import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../sentry/sentry.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/i18n.dart";
import "../../widgets/buttons/pill_buttons.dart";
import "../../widgets/feedback/dialog.dart";
import "../../widgets/input/pill_text_field.dart";

/// Private feedback box shown to users who tapped "Not really" on the sentiment
/// gate. Their message is sent to Sentry with `userInitiated: true` (so it goes
/// through even when crash reporting is off), and they are never routed to the
/// store. Carries the same "don't include personal data" transparency note as
/// the NFC error dialog.
Future<void> showStoreReviewFeedbackDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => const _StoreReviewFeedbackDialog(),
  );
}

class _StoreReviewFeedbackDialog extends ConsumerStatefulWidget {
  const _StoreReviewFeedbackDialog();

  @override
  ConsumerState<_StoreReviewFeedbackDialog> createState() =>
      _StoreReviewFeedbackDialogState();
}

class _StoreReviewFeedbackDialogState
    extends ConsumerState<_StoreReviewFeedbackDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isNotEmpty) {
      reportFeedback(text, userInitiated: true);
    }
    setState(() => _sent = true);
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);

    if (_sent) {
      return YiviDialog(
        title: context.tr("review.feedback.title"),
        message: context.tr("review.feedback.thanks"),
        actions: [
          PrimaryPillButton(
            key: const Key("review_feedback_done"),
            label: context.tr("review.feedback.close"),
            onPressed: () => Navigator.of(context).pop(),
            size: PillSize.regular,
          ),
        ],
      );
    }

    return YiviDialog(
      title: context.tr("review.feedback.title"),
      message: context.tr("review.feedback.body"),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PillTextField(
            fieldKey: const Key("review_feedback_input"),
            controller: _controller,
            hint: context.tr("review.feedback.hint"),
            minLines: 3,
            maxLines: 6,
            keyboardType: TextInputType.multiline,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              YiviSpace.x4,
              YiviSpace.x8,
              YiviSpace.x4,
              0,
            ),
            child: Text(
              context.tr("review.feedback.privacy"),
              style: palette.rowSubtitle.copyWith(
                height: 18 / 13,
                color: palette.secondaryText,
              ),
            ),
          ),
        ],
      ),
      actions: [
        PrimaryPillButton(
          key: const Key("review_feedback_send"),
          label: context.tr("review.feedback.send"),
          onPressed: _send,
          size: PillSize.regular,
        ),
        PillButton(
          key: const Key("review_feedback_cancel"),
          label: context.tr("review.feedback.cancel"),
          style: PillStyle.text,
          size: PillSize.regular,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

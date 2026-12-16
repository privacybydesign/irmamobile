import "package:material_ui/material_ui.dart";

import "../../theme/yivi_corners.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../buttons/pill_buttons.dart";

enum CardNoticeTone { warning, danger }

/// What is wrong with a card, under its name on its details: one tinted
/// strip with an icon, a short [title], at times a [message] under it, and
/// at the end a small [actionLabel] pill ("Reobtain"). Only when something
/// is wrong; a card that is fine has none.
///
/// When the title and the pill do not fit on one line (large text), the pill
/// goes under the text, lined up with it.
class CardNotice extends StatelessWidget {
  final CardNoticeTone tone;
  final IconData icon;
  final String title;
  final String? message;
  final Key? messageKey;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;
  final Key? actionKey;

  const CardNotice({
    super.key,
    required this.tone,
    required this.icon,
    required this.title,
    this.message,
    this.messageKey,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.actionKey,
  });

  static const double _iconSize = 18;
  static const double _gap = 10;
  static const double _start = 14;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final (fill, ink) = switch (tone) {
      CardNoticeTone.warning => (palette.warningSurface, palette.warningText),
      CardNoticeTone.danger => (palette.errorSurface, palette.errorText),
    };
    final titleStyle = palette
        .body(15, weight: FontWeight.w600)
        .copyWith(color: ink, height: 20 / 15);
    final messageStyle = palette
        .body(13.5)
        .copyWith(color: ink, height: 19 / 13.5);
    final action = actionLabel == null
        ? null
        : SmallPill(
            key: actionKey,
            label: actionLabel!,
            icon: actionIcon,
            tone: SmallPillTone.onTint,
            ink: ink,
            onPressed: onAction,
          );
    final scaler = MediaQuery.textScalerOf(context);
    final iconSize = scaler.scale(_iconSize);

    final text = MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: titleStyle),
          if (message != null)
            Padding(
              padding: const EdgeInsets.only(top: YiviSpace.x2),
              child: Text(message!, key: messageKey, style: messageStyle),
            ),
        ],
      ),
    );
    final glyph = ExcludeSemantics(
      child: Padding(
        padding: EdgeInsets.only(top: message == null ? 0 : 1),
        child: Icon(icon, size: iconSize, color: ink),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final textRoom = constraints.maxWidth - _start - 8 - iconSize - _gap;
        final pillWidth = action == null
            ? 0.0
            : SmallPill.widthOf(
                context,
                actionLabel!,
                withIcon: actionIcon != null,
              );
        final titlePainter = TextPainter(
          text: TextSpan(text: title, style: titleStyle),
          textDirection: Directionality.of(context),
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        final titleWidth = titlePainter.width;
        titlePainter.dispose();
        // The pill beside the title, or (large text) under the text.
        final stacked =
            action != null && titleWidth > textRoom - _gap - pillWidth;
        final twoLines = message != null || stacked;

        final Widget content;
        if (stacked) {
          content = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: _gap,
            children: [
              glyph,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: YiviSpace.x8,
                  children: [text, action],
                ),
              ),
            ],
          );
        } else {
          content = Row(
            crossAxisAlignment: twoLines
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            spacing: _gap,
            children: [
              glyph,
              Expanded(child: text),
              ?action,
            ],
          );
        }

        return DecoratedBox(
          decoration: ShapeDecoration(
            color: fill,
            shape: RoundedRectangleBorder(borderRadius: YiviCorners.cardRadius),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: twoLines
                  ? const EdgeInsetsDirectional.fromSTEB(
                      _start,
                      YiviSpace.x12,
                      _start,
                      YiviSpace.x12,
                    )
                  : const EdgeInsetsDirectional.fromSTEB(
                      _start,
                      YiviSpace.x8,
                      YiviSpace.x8,
                      YiviSpace.x8,
                    ),
              child: content,
            ),
          ),
        );
      },
    );
  }
}

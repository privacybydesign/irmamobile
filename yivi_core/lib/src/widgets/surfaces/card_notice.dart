import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../buttons/pill_buttons.dart";
import "surface_card.dart";

enum CardNoticeTone { warning, danger }

/// What is wrong with a card, under its name on its details: a white block
/// as the others on the page, with the kind of trouble in a round disc
/// (amber: soon, red: it no longer works), a short [title], at times a
/// [message] under it, and at the end a button over the whole width
/// ([actionLabel], "Reobtain"). Only when something is wrong; a card that
/// is fine has none.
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

  static const double _disc = 36;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    // The colours of the badge on a notification's row: amber takes dark
    // ink, red white.
    final (fill, ink) = switch (tone) {
      CardNoticeTone.warning => (palette.squareAmber, const Color(0xFF3D2700)),
      CardNoticeTone.danger => (palette.dangerFill, Colors.white),
    };
    final message = this.message;
    final actionLabel = this.actionLabel;
    final actionIcon = this.actionIcon;

    return SurfaceCard(
      padding: const EdgeInsets.all(YiviSpace.x16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Row(
            // One line stands at the disc's middle, two start at its top.
            crossAxisAlignment: message == null
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            spacing: YiviSpace.x12,
            children: [
              ExcludeSemantics(
                child: Container(
                  width: _disc,
                  height: _disc,
                  decoration: BoxDecoration(
                    color: fill,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 20, color: ink),
                ),
              ),
              Expanded(
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(
                        title,
                        style: palette
                            .display(16, weight: FontWeight.w500)
                            .copyWith(color: palette.text, height: 21 / 16),
                      ),
                      if (message != null)
                        Text(
                          message,
                          key: messageKey,
                          style: palette.paragraphSmall.copyWith(
                            color: palette.secondaryText,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (actionLabel != null)
            PillButton(
              key: actionKey,
              style: PillStyle.neutral,
              leading: actionIcon == null
                  ? null
                  : Icon(
                      actionIcon,
                      size: 20,
                      color: YiviPalette.light.surface,
                    ),
              label: actionLabel,
              onPressed: onAction,
            ),
        ],
      ),
    );
  }
}

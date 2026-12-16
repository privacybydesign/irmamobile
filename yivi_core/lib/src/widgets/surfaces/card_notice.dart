import "package:material_ui/material_ui.dart";

import "../../theme/yivi_corners.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";

enum CardNoticeTone { warning, danger }

/// What is wrong with a card, under its name on its details: one tinted
/// strip with an icon, a short [title] and at times a [message] under it.
/// Only when something is wrong; a card that is fine has none. It says, and
/// does nothing: getting the card again is the button at the end of the
/// details, as for any card.
class CardNotice extends StatelessWidget {
  final CardNoticeTone tone;
  final IconData icon;
  final String title;
  final String? message;
  final Key? messageKey;

  const CardNotice({
    super.key,
    required this.tone,
    required this.icon,
    required this.title,
    this.message,
    this.messageKey,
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
    final iconSize = MediaQuery.textScalerOf(context).scale(_iconSize);
    final twoLines = message != null;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: fill,
        shape: RoundedRectangleBorder(borderRadius: YiviCorners.cardRadius),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: _start,
            vertical: twoLines ? YiviSpace.x12 : YiviSpace.x8,
          ),
          child: Row(
            crossAxisAlignment: twoLines
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            spacing: _gap,
            children: [
              ExcludeSemantics(
                child: Padding(
                  padding: EdgeInsets.only(top: twoLines ? 1 : 0),
                  child: Icon(icon, size: iconSize, color: ink),
                ),
              ),
              Expanded(
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: titleStyle),
                      if (message != null)
                        Padding(
                          padding: const EdgeInsets.only(top: YiviSpace.x2),
                          child: Text(
                            message!,
                            key: messageKey,
                            style: messageStyle,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

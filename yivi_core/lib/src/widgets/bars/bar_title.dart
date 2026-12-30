import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";

/// [text] as the small title in a bar, on one line.
class BarTitle extends StatelessWidget {
  final String text;
  final TextAlign? textAlign;

  const BarTitle(this.text, {super.key, this.textAlign});

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: textAlign,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: YiviPalette.of(context).barTitle,
  );
}

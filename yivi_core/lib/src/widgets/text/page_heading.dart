import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";

/// What a step or a page is about, above its content: [text] in
/// [YiviPalette.titleStep], a heading for screen readers. [textKey] is the
/// key of the text itself.
class PageHeading extends StatelessWidget {
  final String text;
  final Key? textKey;
  final TextAlign? textAlign;

  const PageHeading(this.text, {super.key, this.textKey, this.textAlign});

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    container: true,
    child: Text(
      text,
      key: textKey,
      textAlign: textAlign,
      style: YiviPalette.of(context).titleStep,
    ),
  );
}

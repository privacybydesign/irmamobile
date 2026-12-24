import "package:flutter_i18n/flutter_i18n.dart";
import "package:flutter_svg/svg.dart";
import "package:material_ui/material_ui.dart";

import "../theme/theme.dart";
import "irma_dialog.dart";
import "translated_text.dart";
import "yivi_themed_button.dart";

class IrmaInfoScaffoldBody extends StatelessWidget {
  final String titleTranslationKey;
  final Map<String, String>? titleTranslationParams;
  final String? bodyTranslationKey;
  final Map<String, String>? bodyTranslationParams;
  final String? imagePath;

  /// The height of the image, for a screen that has to leave room for its
  /// text. Without it the image has its own size.
  final double? imageHeight;
  final IconData? icon;
  final Color? iconColor;
  final String? linkTranslationKey;
  final String? linkDialogText;

  /// Shown below everything else, e.g. a second link.
  final Widget? footer;

  const IrmaInfoScaffoldBody({
    super.key,
    required this.titleTranslationKey,
    this.titleTranslationParams,
    this.bodyTranslationParams,
    required this.bodyTranslationKey,
    this.imagePath,
    this.imageHeight,
    this.icon,
    this.iconColor,
    this.linkDialogText,
    this.linkTranslationKey,
    this.footer,
  }) : assert(
         iconColor == null || icon != null,
         "Icon color can only be used when an icon is provided",
       ),
       assert(
         linkTranslationKey != null || linkDialogText == null,
         "If you specify a linkKey, also set a linkDialogKey",
       ),
       assert(
         imagePath == null || icon == null,
         "You cannot provide both an icon and an image path",
       );

  Future _showIrmaDialog(BuildContext context) async => showDialog(
    context: context,
    builder: (context) {
      return IrmaDialog(
        title: FlutterI18n.translate(context, "error.details_title"),
        content: linkDialogText!,
        child: YiviThemedButton(
          label: "error.button_ok",
          onPressed: () => Navigator.of(context).pop(),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final theme = IrmaTheme.of(context);

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(theme.largeSpacing),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null || imagePath != null) ...[
              if (icon != null)
                Icon(
                  icon,
                  color: iconColor ?? theme.themeData.colorScheme.secondary,
                  size: 125,
                ),
              if (imagePath != null)
                (imagePath!.endsWith("svg"))
                    ? SvgPicture.asset(imagePath!, height: imageHeight)
                    : Image.asset(imagePath!, height: imageHeight),
              SizedBox(height: theme.mediumSpacing),
            ],
            TranslatedText(
              titleTranslationKey,
              translationParams: titleTranslationParams,
              style: theme.textTheme.displayLarge,
              textAlign: TextAlign.center,
            ),
            if (bodyTranslationKey != null) ...[
              SizedBox(height: theme.mediumSpacing),
              TranslatedText(
                bodyTranslationKey!,
                translationParams: bodyTranslationParams,
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
            if (linkTranslationKey != null) ...[
              SizedBox(height: theme.mediumSpacing),
              GestureDetector(
                onTap: () {
                  _showIrmaDialog(context);
                  Feedback.forTap(context);
                },
                child: TranslatedText(
                  linkTranslationKey!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    decoration: TextDecoration.underline,
                    color: theme.link,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            if (footer != null) ...[
              SizedBox(height: theme.mediumSpacing),
              footer!,
            ],
          ],
        ),
      ),
    );
  }
}

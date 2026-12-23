import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/i18n.dart";
import "../../widgets/bars/app_bar.dart";
import "../../widgets/layout/column_page.dart";
import "../../widgets/layout/column_stack.dart";
import "../../widgets/text/preferred_language_builder.dart";
import "widgets/change_language_radio.dart";
import "widgets/system_language_toggle.dart";

class ChangeLanguageScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // Beside Instellingen in the More tab's columns: the title on the page,
    // under the column's bar.
    if (ColumnStack.maybeOf(context) != null) {
      return TitledColumnPage(
        key: const Key("change_language_column"),
        title: context.tr("settings.language"),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          PreferredLocaleBuilder(
            builder: (context, preferredLocale) => Column(
              children: [
                UseSystemLanguageToggle(),
                const SizedBox(height: YiviSpace.x16),
                if (preferredLocale != null) ChangeLanguageRadio(),
              ],
            ),
          ),
        ],
      );
    }
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: YiviPalette.of(context).background,
      appBar: YiviAppBar(titleTranslationKey: "settings.language"),
      body: SizedBox(
        height: double.infinity,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(YiviSpace.pageSide),
          child: SafeArea(
            child: PreferredLocaleBuilder(
              builder: (context, preferredLocale) => Column(
                children: [
                  UseSystemLanguageToggle(),
                  const SizedBox(height: YiviSpace.x16),
                  if (preferredLocale != null) ChangeLanguageRadio(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

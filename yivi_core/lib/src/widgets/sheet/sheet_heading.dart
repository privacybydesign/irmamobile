import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";

/// The big heading at the top of a sheet's page over the share screen
/// (Het bericht, Kies wat je toevoegt, …), with the one grey line under it
/// that says why. The bar's own title stays hidden until this has scrolled
/// under the bar (give [titleKey] to the page's `SheetTitleReveal.under`).
class SheetHeading extends StatelessWidget {
  final String title;
  final String? lead;
  final GlobalKey? titleKey;

  const SheetHeading({
    super.key,
    required this.title,
    this.lead,
    this.titleKey,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: YiviSpace.x12),
          Semantics(
            header: true,
            container: true,
            child: Text(
              title,
              key: titleKey,
              style: palette.titleStep.copyWith(color: palette.text),
            ),
          ),
          if (lead case final lead?) ...[
            const SizedBox(height: YiviSpace.x8),
            Text(
              lead,
              key: const Key("sheet_heading_lead"),
              style: palette.paragraph.copyWith(
                height: 21 / 15,
                color: palette.secondaryText,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

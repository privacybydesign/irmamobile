// ignore: implementation_imports
import "package:intl_phone_number_input/src/models/country_model.dart";
import "package:material_ui/material_ui.dart";

import "../../../../search/credentials_search.dart";
import "../../../../theme/yivi_palette.dart";
import "../../../../theme/yivi_space.dart";
import "../../../../util/adaptive_layout.dart";
import "../../../../util/i18n.dart";
import "../../../../widgets/feedback/announced.dart";
import "../../../../widgets/input/search_input.dart";
import "../../../../widgets/sheet/sheet.dart";
import "../../../../widgets/surfaces/inset_group.dart";
import "../../../../widgets/surfaces/list_row.dart";
import "../../../activity/activity_query_labels.dart";

/// The name of [country] in [languageCode], else its English name.
String countryName(Country country, String? languageCode) =>
    country.nameTranslations?[languageCode] ?? country.name ?? "";

/// The flag of [country], from intl_phone_number_input's assets, with the
/// corners of a small card.
class CountryFlag extends StatelessWidget {
  final Country country;
  final double width;

  const CountryFlag({
    super.key,
    required this.country,
    this.width = defaultWidth,
  });

  /// The width it has unless given.
  static const double defaultWidth = 28;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final height = (width * 5 / 7).roundToDouble();
    return ExcludeSemantics(
      child: Container(
        width: width,
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: ShapeDecoration(
          color: palette.divider,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(width * 0.16),
            side: BorderSide(color: palette.text.withValues(alpha: 0.08)),
          ),
        ),
        child: Image.asset(
          country.flagUri,
          package: "intl_phone_number_input",
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// The country of a phone number, picked in a sheet like every other one in
/// the app: a search field, the countries most people pick, then all of them
/// by name, each with its flag and dialling code. The one in use has a
/// check. Returns the picked country, or null when the sheet is closed.
Future<Country?> showCountryPickerSheet({
  required BuildContext context,
  required List<Country> countries,
  required Country selected,
  required List<String> common,
}) => showSheet<Country>(
  context: context,
  standalone: true,
  builder: (_) =>
      _CountryPicker(countries: countries, selected: selected, common: common),
);

class _CountryPicker extends StatefulWidget {
  final List<Country> countries;
  final Country selected;
  final List<String> common;

  const _CountryPicker({
    required this.countries,
    required this.selected,
    required this.common,
  });

  @override
  State<_CountryPicker> createState() => _CountryPickerState();
}

class _CountryPickerState extends State<_CountryPicker> {
  String _query = "";

  /// The countries by name in [_language], each with its name and its
  /// English name normalised for search; sorted once per language rather
  /// than on every keystroke.
  String? _language;
  List<(Country, String, String)> _byName = const [];

  List<(Country, String, String)> _sortedFor(String? language) {
    if (language != _language || _byName.isEmpty) {
      _language = language;
      _byName = [
        for (final c in widget.countries)
          (
            c,
            normaliseForSearch(countryName(c, language)),
            normaliseForSearch(c.name ?? ""),
          ),
      ]..sort((a, b) => a.$2.compareTo(b.$2));
    }
    return _byName;
  }

  String _t(String key) => context.tr("sms_issuance.enter_phone.$key");

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final language = context.lang;
    String name(Country c) => countryName(c, language);

    final sorted = _sortedFor(language);
    final byName = [for (final e in sorted) e.$1];
    final common = [
      for (final code in widget.common)
        ...widget.countries.where((c) => c.alpha2Code == code),
    ];

    final query = normaliseForSearch(_query);
    final digits = _query.replaceAll(RegExp(r"[^\d]"), "");
    bool matches((Country, String, String) e) {
      final (c, norm, normEn) = e;
      return norm.contains(query) ||
          normEn.contains(query) ||
          (c.alpha2Code ?? "").toLowerCase() == query ||
          (digits.isNotEmpty &&
              (c.dialCode ?? "").replaceAll("+", "").startsWith(digits));
    }

    final found = query.isEmpty
        ? const <Country>[]
        : [
            for (final e in sorted)
              if (matches(e)) e.$1,
          ];

    final landscape = useSheetColumns(context);
    Widget row(Country c) => _CountryRow(
      country: c,
      name: name(c),
      selected: c.alpha2Code == widget.selected.alpha2Code,
      oneLine: landscape,
      onTap: () => Navigator.of(context).pop(c),
    );
    // A phone held sideways: three countries side by side, each a card.
    // The first grid keeps its header close under the bar.
    Widget grid(String? header, List<Country> list, {bool first = false}) =>
        SliverMainAxisGroup(
          slivers: [
            if (header != null)
              SliverToBoxAdapter(
                child: first
                    ? InsetGroupHeader(header, top: YiviSpace.x4)
                    : InsetGroupHeader(header),
              ),
            SliverPadding(
              padding: const EdgeInsets.only(bottom: YiviSpace.x12),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: YiviSpace.x8,
                  crossAxisSpacing: YiviSpace.x8,
                  mainAxisExtent:
                      52 *
                      MediaQuery.textScalerOf(context).scale(1).clamp(1, 2),
                ),
                itemCount: list.length,
                itemBuilder: (context, i) =>
                    InsetGroupTile(child: row(list[i])),
              ),
            ),
          ],
        );

    Widget group(String? header, List<Country> list, {bool first = false}) =>
        landscape
        ? grid(header, list, first: first)
        : SliverInsetGroup(
            header: header,
            dividerIndent: _CountryRow.dividerIndent,
            itemCount: list.length,
            itemBuilder: (context, i) => row(list[i]),
          );

    final search = SearchInput(
      fieldKey: const Key("phone_country_search"),
      hintKey: "sms_issuance.enter_phone.search_label",
      height: landscape ? 40 : 44,
      onChanged: (q) => setState(() => _query = q),
    );
    return SheetPage.scroll(
      // Sideways the search field is in the bar, next to the title.
      title: SheetTitle(_t("country_title"), widget: landscape ? search : null),
      padding: EdgeInsets.symmetric(horizontal: SheetMetrics.of(context).side),
      typing: true,
      slivers: [
        if (!landscape) SliverToBoxAdapter(child: search),
        // Said to a screen reader as the results settle.
        SliverToBoxAdapter(
          key: const ValueKey("announced_results"),
          child: Announced(
            text: query.isEmpty
                ? null
                : found.isEmpty
                ? _t("country_none")
                : activityResults(context, found.length),
          ),
        ),
        if (query.isEmpty) ...[
          if (landscape)
            const SliverToBoxAdapter(child: SizedBox(height: YiviSpace.x8)),
          group(_t("country_common"), common, first: true),
          group(_t("country_all"), byName),
        ] else if (found.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: YiviSpace.x32),
              child: Text(
                _t("country_none"),
                textAlign: TextAlign.center,
                style: palette.rowTitle.copyWith(color: palette.secondaryText),
              ),
            ),
          )
        else ...[
          // As far below the search field as a list under a header.
          const SliverToBoxAdapter(child: SizedBox(height: YiviSpace.x16)),
          group(null, found),
        ],
      ],
    );
  }
}

/// A country in the picker: its flag, its name and its dialling code, and a
/// check on the one in use.
class _CountryRow extends StatelessWidget {
  final Country country;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  /// The name on one line (the grid of a phone held sideways).
  final bool oneLine;

  static const double dividerIndent =
      ListRow.side + CountryFlag.defaultWidth + ListRow.gapDense;

  const _CountryRow({
    required this.country,
    required this.name,
    required this.selected,
    required this.onTap,
    this.oneLine = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return ListRow(
      key: Key("phone_country_${country.alpha2Code}"),
      dense: true,
      leading: CountryFlag(country: country),
      title: name,
      titleMaxLines: oneLine ? 1 : null,
      value: country.dialCode ?? "",
      // The check's room is kept, so the codes line up.
      trailingWidget: SizedBox(
        width: 20,
        child: selected
            ? Icon(Icons.check_rounded, size: 20, color: palette.link)
            : null,
      ),
      selected: selected,
      semanticsLabel: "$name, ${country.dialCode}",
      onTap: onTap,
    );
  }
}

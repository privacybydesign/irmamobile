import "dart:math";

import "package:flutter/rendering.dart";
import "package:flutter_svg/flutter_svg.dart";
import "package:material_ui/material_ui.dart";

import "../../../../../package_name.dart";
import "../../../../theme/theme.dart";
import "../../../../theme/yivi_motion.dart";
import "../../../../theme/yivi_palette.dart";
import "../../../../theme/yivi_space.dart";
import "../../../../util/i18n.dart";
import "../../../surfaces/row_highlight.dart";
import "../attribute_group.dart";
import "../attribute_value_formatting.dart";
import "driving_licence_categories_renderer.dart";

/// Driving licence categories laid out like the back of the licence card: a
/// Category / Issued / Expires table with one row per category, where a
/// category that is not held shows "-" for its dates.
///
/// On the credential detail screen it starts collapsed to the categories
/// held, ending in a summary row ("+ 14 categories not held") that expands the
/// rest in place. On a disclosure (a subset) it never collapses: it shows
/// exactly the categories being shared. When nothing or everything given is
/// held there is nothing to hide either.
///
/// The detail and issuance screens show a Category / Issued / Expires table.
/// A disclosure shows only the date columns that were requested, or, when no
/// date was requested, a STATUS column (from the held flag) instead.
class DrivingLicenceCategoriesTable extends StatefulWidget {
  final DrivingLicenceCategoriesView view;

  const DrivingLicenceCategoriesTable({required this.view})
    : super(key: const Key("attribute_group_driving_licence_categories"));

  @override
  State<DrivingLicenceCategoriesTable> createState() =>
      _DrivingLicenceCategoriesTableState();
}

class _DrivingLicenceCategoriesTableState
    extends State<DrivingLicenceCategoriesTable> {
  static const _prefix = "credential.driving_licence_categories";

  // Always starts collapsed.
  var _expanded = false;

  static const _resizeDuration = YiviMotion.quick;

  final _titleKey = GlobalKey();

  // Set by a toggle; consumed when the table has finished resizing.
  var _revealPending = false;

  // The summary row is lit under the finger: the line above it gives way.
  var _toggleLit = false;

  void _toggle() {
    setState(() {
      _expanded = !_expanded;
      _revealPending = true;
    });
  }

  void _onResized() {
    if (!_revealPending) return;
    _revealPending = false;
    _reveal();
  }

  /// Scrolls the nearest vertical scroll view so the section title sits at
  /// its top (right under the app bar), as far as the content allows.
  void _reveal() {
    if (!mounted) return;
    final title = _titleKey.currentContext?.findRenderObject();
    final scrollable = Scrollable.maybeOf(context, axis: Axis.vertical);
    if (title == null || scrollable == null) return;
    final viewport = RenderAbstractViewport.maybeOf(title);
    if (viewport == null) return;

    final position = scrollable.position;
    final target = viewport
        .getOffsetToReveal(title, 0)
        .offset
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((target - position.pixels).abs() < 1) return;

    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(target);
    } else {
      position.animateTo(
        target,
        duration: YiviMotion.standard,
        curve: Curves.easeInOut,
      );
    }
  }

  DrivingLicenceCategoriesView get view => widget.view;

  // A disclosure shows exactly the categories being shared; only the detail
  // and issuance screens collapse.
  bool get _disclosure =>
      AttributeGroupScope.maybeOf(context)?.isDisclosure ?? false;

  bool get _collapsible =>
      !_disclosure &&
      view.rows.any((r) => r.notHeld) &&
      view.rows.any((r) => !r.notHeld);

  List<CategoryRow> get _visibleRows => _expanded || !_collapsible
      ? view.rows
      : view.rows.where((r) => !r.notHeld).toList();

  @override
  Widget build(BuildContext context) {
    final theme = YiviTheme.of(context);
    String t(String key) => context.tr("$_prefix.$key");

    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      children: [
        // Sets the section apart from the attributes above it; when there
        // are none (e.g. a disclosure of only categories), the card's own
        // divider under its header already does.
        if (!(AttributeGroupScope.maybeOf(context)?.isFirst ?? false)) ...[
          const SizedBox(height: YiviSpace.x8),
          Container(
            key: const Key("driving_licence_categories_divider"),
            height: 1,
            color: AttributeColors.of(context).divider,
          ),
          const SizedBox(height: YiviSpace.x8),
        ],
        Text(key: _titleKey, t("title"), style: attributeLabelStyle(context)),
        if (view.noInformation)
          Text(
            t("no_information"),
            style: attributeLabelStyle(context).copyWith(
              color: AttributeColors.of(context).muted,
              fontStyle: FontStyle.italic,
            ),
          ),
        if (view.rows.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: YiviSpace.x4),
            child: AnimatedSize(
              duration: _resizeDuration,
              curve: Curves.easeInOut,
              onEnd: _onResized,
              alignment: Alignment.topCenter,
              child: _table(context, theme, t),
            ),
          ),
        if (_collapsible) _summaryRow(context, theme, t),
      ],
    );
  }

  /// The last row of the section: says how many categories are hidden, or
  /// offers to hide them again. The whole row is the tap target.
  Widget _summaryRow(
    BuildContext context,
    YiviThemeData theme,
    String Function(String) t,
  ) {
    final hidden = view.rows.where((r) => r.notHeld).length;
    final label = _expanded
        ? t("show_less")
        : "+ ${context.plural("$_prefix.not_held_count", hidden)}";

    // The end of the licence's row: the line under the row gives way while
    // it is lit, and so does its own line above it.
    final outer = RowHighlight.of(context, top: false);
    return Semantics(
      button: true,
      expanded: _expanded,
      // Lit out to the card's edges, past its 16 at the sides.
      child: RowInk(
        key: const Key("driving_licence_categories_toggle"),
        onTap: _toggle,
        onHighlightChanged: (lit) {
          if (lit != _toggleLit) setState(() => _toggleLit = lit);
          outer?.call(lit);
        },
        bleed: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedOpacity(
              opacity: _toggleLit ? 0 : 1,
              duration: RowHighlight.fade,
              child: Container(
                height: 1,
                color: AttributeColors.of(context).divider,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: YiviSpace.x8),
              child: Row(
                children: [
                  // In the link colour, so it reads as tappable.
                  Expanded(
                    child: Text(
                      label,
                      style: attributeLabelStyle(
                        context,
                      ).copyWith(color: YiviPalette.of(context).link),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: YiviMotion.duration(context, _resizeDuration),
                    child: Icon(
                      Icons.expand_more,
                      size: 20,
                      color: YiviPalette.of(context).link,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The width of the widest category code in the whole table, hidden rows
  /// included, so the columns do not shift when the table expands.
  double _codeWidth(BuildContext context, YiviThemeData theme) {
    // The style the code's Text actually renders with: the inherited default
    // text style (font fallback, letter spacing, ...) merged with ours.
    final style = DefaultTextStyle.of(context).style.merge(
      attributeValueStyle(context, AttributeColors.of(context).value),
    );
    final scaler = MediaQuery.textScalerOf(context);
    var widest = 0.0;
    for (final row in view.rows) {
      final painter = TextPainter(
        text: TextSpan(text: row.code, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      widest = max(widest, painter.width);
      painter.dispose();
    }
    return widest.ceilToDouble();
  }

  Widget _table(
    BuildContext context,
    YiviThemeData theme,
    String Function(String) t,
  ) {
    final codeWidth = _codeWidth(context, theme);
    final disclosure = _disclosure;
    const cellPadding = EdgeInsets.symmetric(vertical: YiviSpace.x4);
    final dateStyle = attributeValueStyle(
      context,
      AttributeColors.of(context).value,
    ).copyWith(fontSize: 14);

    Widget header(String text) => Padding(
      padding: cellPadding,
      child: Text(text.toUpperCase(), style: attributeEyebrowStyle(context)),
    );

    Widget date(CategoryRow row, CompareValue<String>? value) => Padding(
      padding: cellPadding,
      child: Text(
        row.notHeld ? "-" : value?.value ?? "",
        style: dateStyle.copyWith(
          color: value == null
              ? null
              : _comparisonColor(context, theme, value.comparison),
        ),
      ),
    );

    Widget status(CategoryRow row) {
      final held = row.held;
      final isHeld = held?.value == true;
      // An empty held flag reads as not held, like elsewhere.
      final text = held == null ? "" : t(isHeld ? "held" : "not_held");
      return Padding(
        padding: cellPadding.copyWith(right: YiviSpace.x8),
        child: Text(
          text,
          style: dateStyle.copyWith(
            fontWeight: isHeld ? FontWeight.w600 : FontWeight.w400,
            color: held == null || held.comparison == AttributeComparison.none
                ? (isHeld
                      ? AttributeColors.of(context).value
                      : AttributeColors.of(context).eyebrow)
                : _comparisonColor(context, theme, held.comparison),
          ),
        ),
      );
    }

    final divider = BoxDecoration(
      border: Border(
        top: BorderSide(color: AttributeColors.of(context).divider),
      ),
    );

    // Detail / issuance: both date columns. Disclosure: only the date
    // columns that were requested; when none were, a STATUS column instead,
    // since then the dates cannot show whether a category is held.
    final showsIssued = !disclosure || view.showsIssued;
    final showsExpires = !disclosure || view.showsExpires;
    final showsStatus = !showsIssued && !showsExpires;
    final widths = <TableColumnWidth>[
      const IntrinsicColumnWidth(),
      if (showsStatus) const FlexColumnWidth(),
      if (showsIssued) const FlexColumnWidth(),
      if (showsExpires) const FlexColumnWidth(),
    ];

    return Table(
      columnWidths: widths.asMap(),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          children: [
            header(t("category")),
            if (showsStatus) header(t("status")),
            if (showsIssued) header(t("issued")),
            if (showsExpires) header(t("expires")),
          ],
        ),
        for (final row in _visibleRows)
          TableRow(
            key: ValueKey("driving_licence_category_${row.code}"),
            decoration: divider,
            children: [
              Padding(
                padding: cellPadding.copyWith(right: YiviSpace.x24),
                child: _CategoryCell(row: row, codeWidth: codeWidth),
              ),
              if (showsStatus) status(row),
              if (showsIssued) date(row, row.issued),
              if (showsExpires) date(row, row.expires),
            ],
          ),
      ],
    );
  }
}

/// Vehicle icon(s) followed by the category code.
class _CategoryCell extends StatelessWidget {
  final CategoryRow row;

  /// Fixed for every row, see [_DrivingLicenceCategoriesTableState._codeWidth].
  final double codeWidth;

  const _CategoryCell({required this.row, required this.codeWidth});

  // Fits a vehicle plus trailer, so codes line up across rows. Pictograms are
  // right-aligned in it, so they sit against the category code.
  static const _iconSlotWidth = 44.0;
  static const _iconSize = 20.0;

  @override
  Widget build(BuildContext context) {
    final theme = YiviTheme.of(context);
    final (vehicle, trailer) = vehicleIcons(row.code);

    return Row(
      mainAxisSize: .min,
      children: [
        SizedBox(
          width: _iconSlotWidth,
          child: Row(
            mainAxisAlignment: .end,
            children: [
              _icon(vehicle, context),
              if (trailer) _icon("trailer", context),
            ],
          ),
        ),
        const SizedBox(width: YiviSpace.x8),
        SizedBox(
          width: codeWidth,
          child: Text(
            row.code,
            // A code never wraps, even if the measurement is a hair short.
            softWrap: false,
            overflow: TextOverflow.visible,
            style: attributeValueStyle(
              context,
              _comparisonColor(
                context,
                theme,
                row.held?.comparison ?? AttributeComparison.none,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Widget _icon(String asset, BuildContext context) => SvgPicture.asset(
  yiviAsset("vehicles/$asset.svg"),
  width: _CategoryCell._iconSize,
  height: _CategoryCell._iconSize,
  colorFilter: ColorFilter.mode(
    AttributeColors.of(context).eyebrow,
    BlendMode.srcIn,
  ),
);

/// The vehicle pictogram for a category, and whether a trailer follows it.
/// Filled side profiles facing left, distinguished per row like the
/// pictograms on the Dutch licence card (EC specimen NL8): CE is one
/// articulated lorry, the other E categories add a separate trailer.
(String, bool) vehicleIcons(String code) => switch (code) {
  "AM" => ("moped", false),
  "A1" => ("motorcycle_light", false),
  "A2" => ("motorcycle_medium", false),
  "A" => ("motorcycle", false),
  "B1" => ("van", false),
  "B" => ("car", false),
  "BE" => ("car", true),
  "C1" => ("truck_small", false),
  "C1E" => ("truck_small", true),
  "C" => ("truck", false),
  "CE" => ("articulated", false),
  "D1" => ("minibus", false),
  "D1E" => ("minibus", true),
  "D" => ("bus", false),
  "DE" => ("bus", true),
  "T" => ("tractor", false),
  _ => ("car", false),
};

Color _comparisonColor(
  BuildContext context,
  YiviThemeData theme,
  AttributeComparison comparison,
) => switch (comparison) {
  AttributeComparison.none => AttributeColors.of(context).value,
  AttributeComparison.match => YiviPalette.of(context).successTextInk,
  AttributeComparison.mismatch => YiviPalette.of(context).danger,
};

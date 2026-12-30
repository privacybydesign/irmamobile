import "package:material_ui/material_ui.dart";

import "../../theme/yivi_motion.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/i18n.dart";
import "../../widgets/surfaces/surface_card.dart";
import "../session/disclosure/disclosure_words.dart";

/// "Dit komt in je app": the names of the card's fields, one per row in a
/// white block, with a hairline between them. The card itself is the hero
/// above, with an empty slot where each value will be. More than five
/// fields: the first four and a row that opens the rest in place.
///
/// [names] empty and [text] set: the store's own words about what comes in
/// the app, instead of the names.
class CardFieldNames extends StatefulWidget {
  final List<String> names;
  final Widget? text;

  const CardFieldNames({super.key, required this.names, this.text});

  /// Shown at once; with more, [_folded] of them and the row.
  static const int _all = 5;
  static const int _folded = 4;

  @override
  State<CardFieldNames> createState() => _CardFieldNamesState();
}

class _CardFieldNamesState extends State<CardFieldNames> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final names = widget.names;
    final folds = names.length > CardFieldNames._all;
    final shown = folds && !_open
        ? names.take(CardFieldNames._folded).toList()
        : names;
    final rest = names.length - CardFieldNames._folded;
    final text = widget.text;
    return SurfaceCard(
      key: const Key("add_data_you_get"),
      child: names.isEmpty && text != null
          ? Padding(padding: const EdgeInsets.all(YiviSpace.x16), child: text)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, n) in shown.indexed)
                  _NameRow(name: n, divided: i > 0),
                if (folds) _foldRow(context, rest),
              ],
            ),
    );
  }

  /// "en {n} andere gegevens" with a chevron down, or "Minder tonen" with
  /// it up, after a hairline.
  Widget _foldRow(BuildContext context, int rest) {
    final palette = YiviPalette.of(context);
    final label = _open
        ? context.tr("data.add.details.fewer_fields")
        : context.tr("data.add.details.more_fields", {
            "count": countWord(context, rest),
          });
    return Semantics(
      button: true,
      expanded: _open,
      excludeSemantics: true,
      container: true,
      onTap: () => setState(() => _open = !_open),
      label: label,
      child: GestureDetector(
        key: const Key("add_data_more_fields"),
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _open = !_open),
        child: Container(
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: palette.divider)),
          ),
          child: Row(
            spacing: YiviSpace.x12,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: palette
                      .body(15, weight: FontWeight.w600)
                      .copyWith(color: palette.link),
                ),
              ),
              AnimatedRotation(
                turns: _open ? 0.5 : 0,
                duration: YiviMotion.quick,
                curve: Curves.easeOut,
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: palette.link,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One field's name; after the first, a hairline above it that starts at
/// the text, as in a grouped list.
class _NameRow extends StatelessWidget {
  final String name;
  final bool divided;

  const _NameRow({required this.name, required this.divided});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Container(
      key: const Key("add_data_field_name"),
      constraints: const BoxConstraints(minHeight: 46),
      margin: const EdgeInsetsDirectional.only(start: YiviSpace.x16),
      padding: const EdgeInsetsDirectional.only(
        end: YiviSpace.x16,
        top: 11,
        bottom: 11,
      ),
      alignment: AlignmentDirectional.centerStart,
      decoration: BoxDecoration(
        border: divided
            ? Border(top: BorderSide(color: palette.divider))
            : null,
      ),
      child: Text(
        name,
        style: palette
            .body(15.5)
            .copyWith(height: 21 / 15.5, color: palette.text),
      ),
    );
  }
}

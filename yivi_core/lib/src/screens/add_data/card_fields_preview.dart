import "package:material_ui/material_ui.dart";

import "../../models/credential_store.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/i18n.dart";
import "../../widgets/credential_card/credential_type_thumbnail.dart";
import "../../widgets/flight/flight.dart";
import "../../widgets/surfaces/surface_card.dart";
import "../session/disclosure/disclosure_words.dart";

/// "Dit komt in je app": the card as it will be in the app with its values
/// still empty. Its picture (40) and name at the top, then per field its
/// name above an empty bar where the value will be. More than five fields:
/// the first four and a row that opens the rest in place.
///
/// [names] empty and [text] set: the store's own words about what comes in
/// the app, instead of the fields.
class CardFieldsPreview extends StatefulWidget {
  final CredentialDescriptor credential;
  final List<String> names;
  final Widget? text;

  /// Where the picture is: a card flying into the sheet lands here.
  final GlobalKey? pictureKey;

  const CardFieldsPreview({
    super.key,
    required this.credential,
    required this.names,
    this.text,
    this.pictureKey,
  });

  /// Shown at once; with more, [_folded] of them and the row.
  static const int _all = 5;
  static const int _folded = 4;

  /// The bars' widths, in turn, so the block does not read as a table.
  static const List<double> _widths = [0.62, 0.38, 0.30, 0.44];

  @override
  State<CardFieldsPreview> createState() => _CardFieldsPreviewState();
}

class _CardFieldsPreviewState extends State<CardFieldsPreview> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final names = widget.names;
    final folds = names.length > CardFieldsPreview._all;
    final shown = folds && !_open
        ? names.take(CardFieldsPreview._folded).toList()
        : names;
    final rest = names.length - CardFieldsPreview._folded;
    final text = widget.text;
    return SurfaceCard(
      key: const Key("add_data_you_get"),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 7),
            child: Row(
              spacing: YiviSpace.x12,
              children: [
                FlightSpot.maybe(
                  widget.pictureKey,
                  CredentialTypeThumbnail(
                    descriptor: widget.credential,
                    width: 40,
                  ),
                ),
                Expanded(
                  child: Text(
                    widget.credential.name,
                    key: const Key("add_data_you_get_name"),
                    style: palette
                        .display(15.5, weight: FontWeight.w600)
                        .copyWith(height: 20 / 15.5, color: palette.text),
                  ),
                ),
              ],
            ),
          ),
          if (names.isEmpty && text != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 7, 16, 14),
              child: text,
            )
          else ...[
            for (final (i, n) in shown.indexed)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  7,
                  16,
                  !folds && i == shown.length - 1 ? 14 : 7,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      n,
                      style: palette
                          .body(13.5)
                          .copyWith(
                            height: 19 / 13.5,
                            color: palette.secondaryText,
                          ),
                    ),
                    // Where the value will be: decoration only.
                    ExcludeSemantics(
                      child: FractionallySizedBox(
                        widthFactor: CardFieldsPreview
                            ._widths[i % CardFieldsPreview._widths.length],
                        child: Container(
                          key: const Key("add_data_field_bar"),
                          height: 12,
                          margin: const EdgeInsets.symmetric(vertical: 5),
                          decoration: BoxDecoration(
                            color: palette.tint,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (folds) _foldRow(context, rest),
          ],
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
      label: label,
      child: GestureDetector(
        key: const Key("add_data_more_fields"),
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _open = !_open),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.symmetric(horizontal: 16),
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
                duration: const Duration(milliseconds: 200),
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

import "package:cupertino_ui/cupertino_ui.dart";
import "package:share_plus/share_plus.dart";

import "../../../providers/irma_repository_provider.dart";
import "../../../sentry/sentry.dart";
import "../../../theme/yivi_palette.dart";
import "../../../util/haptics.dart";
import "../../../util/i18n.dart";
import "../../../widgets/surfaces/icon_square.dart";
import "../../../widgets/surfaces/list_row.dart";

class ShareLinkTile extends StatelessWidget {
  final IconData iconData;

  /// The colour of the icon's square, with a white icon (as iOS Settings);
  /// null: the quiet tinted square.
  final Color? iconFill;
  final String labelTranslationKey;
  final String shareTextKey;

  const ShareLinkTile({
    super.key,
    this.iconFill,
    required this.iconData,
    required this.labelTranslationKey,
    required this.shareTextKey,
  });

  @override
  Widget build(BuildContext context) {
    return Tile(
      iconData: iconData,
      iconFill: iconFill,
      labelTranslationKey: labelTranslationKey,
      onTap: () {
        final RenderBox box = context.findRenderObject() as RenderBox;
        SharePlus.instance.share(
          ShareParams(
            text: context.tr(shareTextKey),
            sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
          ),
        );
      },
    );
  }
}

class ExternalLinkTile extends StatelessWidget {
  final IconData? iconData;

  /// The colour of the icon's square, with a white icon (as iOS Settings);
  /// null: the quiet tinted square.
  final Color? iconFill;
  final String labelTranslationKey;
  final String urlLinkKey;

  const ExternalLinkTile({
    super.key,
    this.iconFill,
    this.iconData,
    required this.labelTranslationKey,
    required this.urlLinkKey,
  });

  @override
  Widget build(BuildContext context) {
    return Tile(
      iconData: iconData,
      iconFill: iconFill,
      labelTranslationKey: labelTranslationKey,
      onTap: () {
        try {
          browserOf(context).openInApp(context.tr(urlLinkKey));
        } catch (e, stacktrace) {
          // TODO: consider whether we want error screen here
          reportError(e, stacktrace);
        }
      },
    );
  }
}

class InternalLinkTile extends StatelessWidget {
  final IconData? iconData;

  /// The colour of the icon's square, with a white icon (as iOS Settings);
  /// null: the quiet tinted square.
  final Color? iconFill;
  final String labelTranslationKey;
  final VoidCallback onTap;

  /// Whether the detail pane shows this page.
  final bool selected;

  const InternalLinkTile({
    super.key,
    this.iconFill,
    this.iconData,
    required this.labelTranslationKey,
    required this.onTap,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tile(
      isLink: false,
      iconData: iconData,
      iconFill: iconFill,
      labelTranslationKey: labelTranslationKey,
      onTap: onTap,
      selected: selected,
    );
  }
}

class ToggleTile extends StatelessWidget {
  final IconData? iconData;

  /// The colour of the icon's square, with a white icon (as iOS Settings);
  /// null: the quiet tinted square.
  final Color? iconFill;
  final String labelTranslationKey;

  /// Grey text under the label that explains the setting.
  final String? subtitleTranslationKey;
  final void Function(bool) onChanged;
  final bool value;

  /// Extra space at the start, for a setting that belongs to the one above.
  final double indent;

  /// When false the row is greyed out and ignores taps.
  final bool enabled;

  const ToggleTile({
    super.key,
    this.iconFill,
    this.iconData,
    required this.labelTranslationKey,
    this.subtitleTranslationKey,
    required this.onChanged,
    required this.value,
    this.indent = 0,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    void toggle(bool newValue) {
      Haptics.select();
      onChanged(newValue);
    }

    final subtitle = subtitleTranslationKey;
    // One stop: the setting, what it does, and a switch that is on or off.
    return Semantics(
      container: true,
      label: [
        context.tr(labelTranslationKey),
        if (subtitle != null) context.tr(subtitle),
      ].join("\n"),
      toggled: value,
      enabled: enabled,
      onTap: enabled ? () => toggle(!value) : null,
      excludeSemantics: true,
      child: Tile(
        isLink: false,
        iconData: iconData,
        iconFill: iconFill,
        labelTranslationKey: labelTranslationKey,
        subtitleTranslationKey: subtitleTranslationKey,
        indent: indent,
        enabled: enabled,
        // Tapping anywhere on the row toggles the switch.
        onTap: () => toggle(!value),
        // The switch handles its own taps/drags too: a disabled
        // (onChanged: null) CupertinoSwitch swallows the gesture before it
        // reaches the Tile's onTap, so it must stay interactive.
        trailing: CupertinoSwitch(
          value: value,
          onChanged: toggle,
          // On is green, as the app's other done marks, in both themes.
          activeTrackColor: YiviPalette.successMark,
        ),
      ),
    );
  }
}

/// The least height of the [Tile]s under it: the More tab's list on a
/// tablet gives its rows more room (10 more than a phone's).
class TileRoom extends InheritedWidget {
  final double minHeight;

  const TileRoom({super.key, required this.minHeight, required super.child});

  static double? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TileRoom>()?.minHeight;

  @override
  bool updateShouldNotify(TileRoom old) => old.minHeight != minHeight;
}

class Tile extends StatelessWidget {
  final IconData? iconData;

  /// The colour of the icon's square, with a white icon (as iOS Settings);
  /// null: the quiet tinted square.
  final Color? iconFill;

  /// The label: a translation key ([labelTranslationKey]), or text that is
  /// already in the user's language ([label]).
  final String? labelTranslationKey;
  final String? label;

  /// Grey text under the label.
  final String? subtitleTranslationKey;

  /// Grey text at the end of the row, before the chevron, e.g. the current
  /// language.
  final String? value;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool isLink;

  /// A destructive action: red label and a red icon square, no chevron.
  final bool danger;

  /// Extra space at the start, for a row that belongs to the one above.
  final double indent;

  /// When false the row is greyed out and ignores taps.
  final bool enabled;

  /// Whether the detail pane shows what this row opens: the row is tinted
  /// and its chevron blue.
  final bool selected;

  const Tile({
    super.key,
    this.iconFill,
    this.iconData,
    this.labelTranslationKey,
    this.label,
    this.subtitleTranslationKey,
    this.value,
    required this.onTap,
    this.trailing,
    this.isLink = true,
    this.danger = false,
    this.indent = 0,
    this.enabled = true,
    this.selected = false,
  }) : assert((labelTranslationKey == null) != (label == null));

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final fill = iconFill;
    final (Color squareFill, Color iconColor) = fill != null
        // Its own colour, also on a selected row.
        ? (fill, const Color(0xFFFFFFFF))
        : danger
        ? (palette.errorSurface, palette.danger)
        // On the tinted row the icon square is white; in dark one step
        // lighter than the row.
        : (
            selected
                ? (palette.isDark ? palette.raisedTint : palette.surface)
                : palette.tint,
            palette.heading,
          );

    final row = ListRow(
      title: label ?? context.tr(labelTranslationKey!),
      subtitle: subtitleTranslationKey == null
          ? null
          : context.tr(subtitleTranslationKey!),
      leading: iconData == null
          ? null
          : IconSquare.row(icon: iconData!, fill: squareFill, ink: iconColor),
      value: value,
      trailingWidget: trailing,
      onTap: onTap,
      selected: selected,
      // A tablet's list column ([TileRoom]): no chevrons.
      hideChevron: TileRoom.of(context) != null,
      danger: danger,
      enabled: enabled,
      link: isLink,
      indent: indent,
      subtitleMaxLines: 99,
    );
    final minHeight = TileRoom.of(context);
    return minHeight == null
        ? row
        : ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: row,
          );
  }
}

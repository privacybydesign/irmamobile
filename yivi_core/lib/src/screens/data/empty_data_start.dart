import "dart:math";

import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/adaptive_layout.dart";
import "../../util/i18n.dart";
import "../../widgets/buttons/pill_buttons.dart";
import "../../widgets/sheet/sheet.dart";
import "../../widgets/sheet/sheet_actions.dart";
import "../../widgets/sheet/sheet_heading.dart";
import "../../widgets/surfaces/inset_group.dart";
import "../../widgets/surfaces/list_row.dart";
import "../add_data/add_data_sheet.dart";
import "../home/widgets/open_qr_scanner.dart";
import "empty_data_pictures.dart";

/// The empty Data tab, held upright, centred: quiet, as most people know what to do
/// (Scan and + are already in the bar). One picture, "No data yet", one
/// sentence, and one line for whoever is unsure, which opens the guide.
class EmptyDataStart extends StatelessWidget {
  const EmptyDataStart({super.key});

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom + 112;
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = max(
          YiviSpace.x16,
          (constraints.maxWidth - mediumContentMaxWidth) / 2,
        );
        final padding = EdgeInsets.fromLTRB(side, YiviSpace.x16, side, bottom);
        // In the middle of the room between the bar at the top and the tab
        // bar; it scrolls when it does not fit (large text).
        return SingleChildScrollView(
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: max(0, constraints.maxHeight - padding.vertical),
            ),
            child: const Center(child: EmptyDataQuiet()),
          ),
        );
      },
    );
  }
}

/// The picture, "No data yet", its sentence and "Not sure what to do
/// next?", centred.
class EmptyDataQuiet extends StatelessWidget {
  const EmptyDataQuiet({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const EmptyDataPicture(EmptyPictureKind.slot),
          const SizedBox(height: 20),
          Semantics(
            header: true,
            child: Text(
              context.tr("data_tab.start.title"),
              textAlign: TextAlign.center,
              style: palette
                  .display(22, weight: FontWeight.w700)
                  .copyWith(height: 28 / 22),
            ),
          ),
          const SizedBox(height: YiviSpace.x8),
          Text(
            context.tr("data_tab.start.lead"),
            textAlign: TextAlign.center,
            style: palette.paragraph.copyWith(
              color: palette.secondaryText,
              height: 22 / 15,
            ),
          ),
          const SizedBox(height: YiviSpace.x4),
          TextLink(
            key: const Key("empty_data_unsure"),
            label: context.tr("data_tab.start.unsure"),
            onPressed: () => _showEmptyDataGuide(context),
          ),
        ],
      ),
    );
  }
}

/// The guide for whoever is unsure, in a sheet, one thing at a time: where
/// a website asked for Yivi, then for that answer one picture, what to do,
/// and one button.
Future<void> _showEmptyDataGuide(BuildContext context) => showSheet<void>(
  context: context,
  builder: (_) => _EmptyDataGuide(tab: context),
);

enum _Answer { screen, phone, self }

class _EmptyDataGuide extends StatefulWidget {
  /// The Data tab, where the scanner and Add data open once the guide has
  /// gone.
  final BuildContext tab;

  const _EmptyDataGuide({required this.tab});

  @override
  State<_EmptyDataGuide> createState() => _EmptyDataGuideState();
}

class _EmptyDataGuideState extends State<_EmptyDataGuide> {
  final _heading = GlobalKey();
  _Answer? _picked;

  void _close([void Function(BuildContext tab)? then]) {
    final tab = widget.tab;
    Navigator.of(context).pop();
    if (then != null && tab.mounted) then(tab);
  }

  @override
  Widget build(BuildContext context) {
    return SheetPages(
      onBack: () => setState(() => _picked = null),
      pages: [
        KeyedSubtree(key: const ValueKey("ask"), child: _questionPage(context)),
        if (_picked case final answer?)
          KeyedSubtree(
            key: ValueKey(answer),
            child: _answerPage(context, answer),
          ),
      ],
    );
  }

  Widget _question(BuildContext context, {bool ghost = false}) {
    final palette = YiviPalette.of(context);
    final ask = context.tr("data_tab.start.guide.ask");
    final tablet = isTabletWindow(context);
    ListRow row(_Answer answer, IconData icon, String title, String sub) =>
        ListRow(
          key: ghost ? null : Key("empty_guide_${answer.name}"),
          leading: Icon(icon, color: palette.heading),
          title: context.tr("data_tab.start.guide.$title"),
          subtitle: context.tr("data_tab.start.guide.$sub"),
          titleWeight: FontWeight.w600,
          onTap: () => setState(() => _picked = answer),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
          child: SheetHeading(title: ask, titleKey: ghost ? null : _heading),
        ),
        const SizedBox(height: 20),
        InsetGroup(
          fullWidth: true,
          dividerIndent: YiviSpace.x16 + 24 + YiviSpace.x16,
          children: [
            row(
              _Answer.screen,
              Icons.computer_outlined,
              "screen",
              "screen_sub",
            ),
            row(
              _Answer.phone,
              tablet ? Icons.tablet_mac_outlined : Icons.smartphone_outlined,
              tablet ? "tablet" : "phone",
              "phone_sub",
            ),
            row(_Answer.self, Icons.add_rounded, "self", "self_sub"),
          ],
        ),
      ],
    );
  }

  Widget _answer(BuildContext context, _Answer answer, {bool ghost = false}) {
    final palette = YiviPalette.of(context);
    String t(String key) =>
        context.tr("data_tab.start.guide.${answer.name}_$key");
    final picture = switch (answer) {
      _Answer.screen => EmptyPictureKind.screen,
      _Answer.phone => EmptyPictureKind.phone,
      _Answer.self => EmptyPictureKind.self,
    };
    final note = answer == _Answer.self ? null : t("note");
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        YiviSpace.x16 + YiviSpace.x12,
        YiviSpace.x8,
        YiviSpace.x16 + YiviSpace.x12,
        0,
      ),
      child: Column(
        key: ghost ? null : Key("empty_guide_${answer.name}_page"),
        children: [
          if (ghost)
            SizedBox.fromSize(size: EmptyDataPicture.sizeOf(picture))
          else
            EmptyDataPicture(picture),
          const SizedBox(height: YiviSpace.x16),
          Semantics(
            header: true,
            child: Text(
              t("title"),
              textAlign: TextAlign.center,
              style: palette
                  .display(22, weight: FontWeight.w700)
                  .copyWith(height: 28 / 22),
            ),
          ),
          const SizedBox(height: YiviSpace.x8),
          Text(
            t("body"),
            textAlign: TextAlign.center,
            style: palette.paragraph.copyWith(
              color: palette.secondaryText,
              height: 22 / 15,
            ),
          ),
          if (note != null) ...[
            const SizedBox(height: YiviSpace.x12),
            Text(
              note,
              textAlign: TextAlign.center,
              style: palette.rowSubtitle.copyWith(
                color: palette.secondaryText,
                height: 19 / 13,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// [child] over invisible copies of every step, so each step is as high
  /// as the highest: the sheet keeps one size from step to step.
  Widget _sameSize(BuildContext context, Widget child) => Stack(
    children: [
      for (final ghost in [
        _question(context, ghost: true),
        for (final a in _Answer.values) _answer(context, a, ghost: true),
      ])
        ExcludeSemantics(
          child: IgnorePointer(
            child: Visibility(
              visible: false,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: ghost,
            ),
          ),
        ),
      child,
    ],
  );

  Widget _questionPage(BuildContext context) {
    final ask = context.tr("data_tab.start.guide.ask");
    return SheetPage.scroll(
      title: SheetTitle(ask, reveal: SheetTitleReveal.under(_heading)),
      // As high as its content, which is as high as the highest step.
      fit: true,
      padding: const EdgeInsets.only(bottom: YiviSpace.x24),
      // The answers' button bar, unseen: the same room under the content.
      bottom: useSheetColumns(context)
          ? null
          : const Visibility(
              visible: false,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: SheetActionRow(primaryLabel: " ", onPrimary: null),
            ),
      child: _sameSize(context, _question(context)),
    );
  }

  Widget _answerPage(BuildContext context, _Answer answer) {
    final act = switch (answer) {
      _Answer.screen => () => _close(openQrCodeScanner),
      _Answer.phone => () => _close(),
      _Answer.self => () => _close(showAddDataSheet),
    };
    return SheetPage.scroll(
      title: SheetTitle(
        context.tr("data_tab.start.guide.title"),
        reveal: const SheetTitleReveal.never(),
      ),
      exits: SheetExits(onBack: () => setState(() => _picked = null)),
      fit: true,
      padding: const EdgeInsets.only(bottom: YiviSpace.x24),
      action: SheetAction(
        key: Key("empty_guide_${answer.name}_go"),
        label: context.tr("data_tab.start.guide.${answer.name}_button"),
        onTap: act,
      ),
      child: _sameSize(context, _answer(context, answer)),
    );
  }
}

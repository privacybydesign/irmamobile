import "package:flutter_markdown_plus/flutter_markdown_plus.dart";
import "package:material_ui/material_ui.dart";

import "../../models/credential_store.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/i18n.dart";
import "../../widgets/surfaces/surface_card.dart";
import "../../widgets/text/markdown.dart";

/// The two pages behind step 1 of adding a card: "Wat kan ik ermee" and
/// "Hoe werkt het".
enum DetailsInfoKind { whatFor, how }

/// What the two pages behind step 1 say, from the store's answers ([faq])
/// and Yivi's own words for its own ways ([howIntro]). A page with nothing
/// to say is left out, and so is its row on step 1.
///
/// - "Wat kan ik ermee": the store's intro, then what the card is for.
/// - "Hoe werkt het": Yivi's own intro first, then the store's how-to: the
///   text before its "1. …" lines, the lines as numbered steps, the text
///   after them.
@immutable
class DetailsInfo {
  final List<String> whatFor;
  final List<String> howBefore;
  final List<(int, String)> howSteps;
  final List<String> howAfter;

  const DetailsInfo._({
    required this.whatFor,
    required this.howBefore,
    required this.howSteps,
    required this.howAfter,
  });

  factory DetailsInfo.of(Faq? faq, {String? howIntro}) {
    // The store escapes line breaks; in the markdown answers each one starts
    // a paragraph.
    String clean(String? text, {String lineBreak = "\n"}) =>
        (text ?? "").replaceAll("\\n", lineBreak).trim();
    final intro = clean(faq?.intro);
    final purpose = clean(faq?.purpose, lineBreak: "\n\n");
    final howTo = clean(faq?.howTo);

    final before = <String>[
      if (howIntro != null && howIntro.trim().isNotEmpty) howIntro.trim(),
    ];
    final after = <String>[];
    final steps = <(int, String)>[];
    final step = RegExp(r"^(\d+)\.\s*(.*)$");
    for (final line in howTo.split("\n").map((l) => l.trim())) {
      if (line.isEmpty) continue;
      final m = step.firstMatch(line);
      if (m != null) {
        steps.add((int.parse(m.group(1)!), m.group(2)!));
      } else {
        (steps.isEmpty ? before : after).add(line);
      }
    }
    return DetailsInfo._(
      whatFor: [
        // Yivi's own intro says how it is added; the store's says what it is.
        if (intro.isNotEmpty && howIntro == null) intro,
        if (purpose.isNotEmpty) purpose,
      ],
      howBefore: before,
      howSteps: steps,
      howAfter: after,
    );
  }

  bool has(DetailsInfoKind kind) => switch (kind) {
    DetailsInfoKind.whatFor => whatFor.isNotEmpty,
    DetailsInfoKind.how =>
      howBefore.isNotEmpty || howSteps.isNotEmpty || howAfter.isNotEmpty,
  };

  /// The title of [kind]'s page, and of its row on step 1.
  static String titleOf(BuildContext context, DetailsInfoKind kind) =>
      context.tr(switch (kind) {
        DetailsInfoKind.whatFor => "data.add.details.what_for",
        DetailsInfoKind.how => "data.add.details.how",
      });
}

/// What one of the pages behind step 1 shows under its heading: white
/// blocks of text, and for "Hoe werkt het" the steps in a block of their
/// own.
class DetailsInfoContent extends StatelessWidget {
  final DetailsInfo info;
  final DetailsInfoKind kind;

  const DetailsInfoContent({super.key, required this.info, required this.kind});

  @override
  Widget build(BuildContext context) {
    final blocks = switch (kind) {
      DetailsInfoKind.whatFor => [_TextBlock(info.whatFor)],
      DetailsInfoKind.how => [
        if (info.howBefore.isNotEmpty) _TextBlock(info.howBefore),
        if (info.howSteps.isNotEmpty) _StepsBlock(info.howSteps),
        if (info.howAfter.isNotEmpty) _TextBlock(info.howAfter),
      ],
    };
    return Column(
      key: Key("details_info_${kind.name}"),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: YiviSpace.x12,
      children: blocks,
    );
  }
}

class _TextBlock extends StatelessWidget {
  final List<String> paragraphs;

  const _TextBlock(this.paragraphs);

  @override
  Widget build(BuildContext context) => SurfaceCard(
    padding: const EdgeInsets.all(YiviSpace.x16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: YiviSpace.x12,
      children: [for (final p in paragraphs) DetailsMarkdown(p)],
    ),
  );
}

/// The numbered steps: a disc with the number in link blue, the step beside
/// it.
class _StepsBlock extends StatelessWidget {
  final List<(int, String)> steps;

  const _StepsBlock(this.steps);

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return SurfaceCard(
      key: const Key("details_info_steps"),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (n, text) in steps)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: YiviSpace.x16,
                vertical: 10,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 14,
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: palette.tint,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        "$n",
                        style: palette
                            .display(14, weight: FontWeight.w700)
                            .copyWith(color: palette.link, height: 1),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: DetailsMarkdown(text),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// An answer's text: markdown, as the store gives it, at the page's size.
class DetailsMarkdown extends StatelessWidget {
  final String data;

  const DetailsMarkdown(this.data, {super.key});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final style = palette.paragraph.copyWith(
      height: 22 / 15,
      color: palette.heading,
    );
    return YiviMarkdown(
      data,
      styleSheet: MarkdownStyleSheet(
        p: style,
        listBullet: style,
        strong: style.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

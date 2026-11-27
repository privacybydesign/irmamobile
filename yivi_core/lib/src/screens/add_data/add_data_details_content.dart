import "package:flutter_markdown_plus/flutter_markdown_plus.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "../../providers/email_linking_provider.dart";
import "add_data_row.dart";

import "../../models/credential_store.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/adaptive_layout.dart";
import "../../util/i18n.dart";
import "../../widgets/credential_card/credential_type_thumbnail.dart";
import "../../widgets/flight/flight.dart";
import "../../widgets/sheet/sheet_layout.dart";
import "../../widgets/surfaces/faq_fold.dart";
import "../../widgets/surfaces/inset_group.dart";
import "../../widgets/surfaces/numbered_step.dart";
import "../../widgets/text/caps_label.dart";
import "../../widgets/text/markdown.dart";
import "../session/requestor/requestor_card.dart";

/// Which part of the details to show: all of it, or (in the two columns of a
/// sheet held sideways, [SheetSplit]) the card with its name and the intro,
/// or the rest.
enum AddDataDetailsPart { all, card, rest }

/// What a credential type is, for the sheet: upright the card large and
/// centred with its name under it (the page's heading; the sheet's bar stays
/// empty), the intro, who you get it from (the issuer as a card, like the
/// requestor on the share screen: its logo, name and who vouches for it; it
/// opens its page), what comes in the app (its fields as a list), and the
/// answers to what it is for and how it is added, folded into one group.
/// The first step of adding a card in a sheet (`IssueSheet`).
class AddDataDetailsContent extends StatelessWidget {
  final CredentialDescriptor credential;
  final Faq? faq;

  /// The hero picture's place, where a card lifted from the share screen
  /// lands ([FlightSpot]).
  final GlobalKey? heroKey;

  /// The name, the page's heading: the bar shows its title once this has
  /// scrolled under it.
  final GlobalKey? titleKey;

  /// What happens when adding it, for Yivi's own ways (an e-mail code, a
  /// document scan); it comes before the store's intro.
  final String? howIntro;
  final AddDataDetailsPart part;

  /// Opens the issuer's page (the card is the button); null: it is not.
  final VoidCallback? onIssuer;

  /// Where the issuer's logo is: it flies into the issuer's page and back.
  final GlobalKey? issuerLogoKey;

  /// The e-mail card in Add data: under the intro, "Also secures your app"
  /// while no address is linked.
  final bool securesApp;

  const AddDataDetailsContent({
    super.key,
    required this.credential,
    this.faq,
    this.heroKey,
    this.titleKey,
    this.howIntro,
    this.part = AddDataDetailsPart.all,
    this.onIssuer,
    this.issuerLogoKey,
    this.securesApp = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final faq = this.faq;
    // The store escapes line breaks; in the markdown answers each one starts
    // a paragraph.
    String clean(String? text, {String lineBreak = "\n"}) =>
        (text ?? "").replaceAll("\\n", lineBreak).trim();

    final intro = clean(faq?.intro);
    final purpose = clean(faq?.purpose, lineBreak: "\n\n");
    final content = clean(faq?.content, lineBreak: "\n\n");
    final howTo = clean(faq?.howTo);
    final attributeNames = [
      for (final a in credential.attributes) a.effectiveDisplayName,
    ].where((n) => n.isNotEmpty).toList();

    final introText =
        howIntro ??
        (intro.isNotEmpty
            ? intro
            : context.tr("data.add.details.obtain", {
                "credential": credential.name,
              }));
    final upright = part == AddDataDetailsPart.all && !useSheetColumns(context);
    final intro0 = Text(
      introText,
      key: const Key("add_data_details_intro"),
      textAlign: upright ? TextAlign.center : TextAlign.start,
      style: palette.body(15).copyWith(height: 22 / 15, color: palette.heading),
    );
    final Widget introLine = !securesApp
        ? intro0
        : Consumer(
            builder: (context, ref, _) => !ref.watch(emailLinkAvailableProvider)
                ? intro0
                : Column(
                    crossAxisAlignment: upright
                        ? CrossAxisAlignment.center
                        : CrossAxisAlignment.start,
                    spacing: YiviSpace.x8,
                    children: [intro0, const SecuresAppChip(center: true)],
                  ),
          );
    // Held sideways: the picture (four fifths of the hero), the name, who
    // gives it and the intro, at the left.
    if (part == AddDataDetailsPart.card) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _picture(_heroWidth * 0.8),
          const SizedBox(height: YiviSpace.x16),
          _name(context, TextAlign.start),
          const SizedBox(height: YiviSpace.x12),
          introLine,
        ],
      );
    }
    final inset = upright ? _SectionLabel.inset : 0.0;
    final rest = <Widget>[
      if (part == AddDataDetailsPart.all)
        Padding(
          padding: EdgeInsets.fromLTRB(inset, YiviSpace.x8, inset, 0),
          child: introLine,
        ),
      // Who you get it from, as the share screen shows who asks.
      _SectionLabel(context.tr("data.add.details.get_from")),
      KeyedSubtree(
        key: const Key("add_data_details_issuer"),
        child: RequestorCard.compact(
          requestor: credential.issuer,
          onInfo: onIssuer,
          logoKey: issuerLogoKey,
        ),
      ),
      // What comes in the app: its fields. The FAQ's own list of them only
      // when the type names none.
      if (attributeNames.isNotEmpty || content.isNotEmpty) ...[
        _SectionLabel(context.tr("data.add.details.you_get")),
        if (attributeNames.isNotEmpty)
          _YouGet(names: attributeNames)
        else
          InsetGroup(
            key: const Key("add_data_you_get"),
            children: [
              Padding(
                padding: const EdgeInsets.all(YiviSpace.x16),
                child: _Markdown(content),
              ),
            ],
          ),
      ],
      if (purpose.isNotEmpty || howTo.isNotEmpty) ...[
        _SectionLabel(context.tr("data.add.details.good_to_know")),
        InsetGroup(
          children: [
            if (purpose.isNotEmpty)
              FaqFold(
                key: const Key("add_data_purpose"),
                question: context.tr("data.add.details.purpose_question"),
                answer: _Markdown(purpose),
              ),
            if (howTo.isNotEmpty) _howTo(context, howTo),
          ],
        ),
      ],
    ];

    if (part == AddDataDetailsPart.rest) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rest,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [_hero(context), ...rest],
    );
  }

  /// The card's picture at [width]: where a card lifted from the share
  /// screen lands.
  Widget _picture(double width) {
    final picture = CredentialTypeThumbnail(
      descriptor: credential,
      width: width,
    );
    return FlightSpot.maybe(heroKey, picture);
  }

  /// The top of the page upright: the card and its name as the page's
  /// heading.
  Widget _hero(BuildContext context) {
    return Column(
      key: const Key("add_data_details_hero"),
      children: [
        const SizedBox(height: YiviSpace.x4),
        Padding(
          padding: const EdgeInsets.only(top: YiviSpace.x24),
          child: _picture(_heroWidth),
        ),
        const SizedBox(height: YiviSpace.x24),
        _name(context, TextAlign.center),
      ],
    );
  }

  /// The card's name, as the page's heading. Who gives it is the issuer
  /// card further down.
  Widget _name(BuildContext context, TextAlign align) {
    final palette = YiviPalette.of(context);
    return Semantics(
      header: true,
      child: Text(
        credential.name,
        key: titleKey ?? const Key("add_data_details_name"),
        textAlign: align,
        style: palette.titleStep.copyWith(color: palette.text),
      ),
    );
  }

  static const double _heroWidth = 200;

  /// "How does it work?": its "1. …" lines as numbered steps, the text
  /// before and after them as paragraphs.
  Widget _howTo(BuildContext context, String text) {
    final before = <String>[], after = <String>[];
    final steps = <(int, String)>[];
    final step = RegExp(r"^(\d+)\.\s*(.*)$");
    for (final line in text.split("\n").map((l) => l.trim())) {
      if (line.isEmpty) continue;
      final m = step.firstMatch(line);
      if (m != null) {
        steps.add((int.parse(m.group(1)!), m.group(2)!));
      } else {
        (steps.isEmpty ? before : after).add(line);
      }
    }
    return FaqFold(
      key: const Key("add_data_howto"),
      question: context.tr("data.add.details.howto_question"),
      answer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: YiviSpace.x8,
        children: [
          for (final p in before) _Markdown(p),
          for (final (n, s) in steps)
            NumberedStep(number: n, compact: true, child: _Markdown(s)),
          for (final p in after) _Markdown(p),
        ],
      ),
    );
  }
}

/// The small uppercase label above a group.
class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  /// Where its text starts, from the edge of the groups.
  static const double inset = 10;

  @override
  Widget build(BuildContext context) => CapsLabel(
    text,
    padding: const EdgeInsets.fromLTRB(
      inset,
      YiviSpace.x24,
      inset,
      YiviSpace.x8,
    ),
  );
}

/// What comes in the app: its fields as a list. The card itself is the
/// page's picture above, so it is not repeated here.
class _YouGet extends StatelessWidget {
  final List<String> names;

  const _YouGet({required this.names});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return InsetGroup(
      key: const Key("add_data_you_get"),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: YiviSpace.x16,
            vertical: YiviSpace.x8,
          ),
          child: Column(
            key: const Key("add_data_checklist"),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final n in names)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: YiviSpace.x8),
                  child: Row(
                    spacing: YiviSpace.x12,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.link.withValues(alpha: 0.32),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          n,
                          style: palette
                              .body(15)
                              .copyWith(height: 21 / 15, color: palette.text),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// An answer's text: markdown, as the store gives it, at the page's size.
class _Markdown extends StatelessWidget {
  final String data;

  const _Markdown(this.data);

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

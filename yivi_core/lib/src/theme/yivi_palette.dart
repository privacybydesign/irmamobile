import "package:material_ui/material_ui.dart";

import "../../package_name.dart";
import "yivi_tone.dart";

/// Colours and text styles of the redesign, in a light and a dark
/// variant. Screens read these through [YiviPalette.of] so they follow the
/// app brightness; a few older widgets still read [YiviTheme.of].
@immutable
class YiviPalette {
  final Brightness brightness;

  /// Page background behind lists and floating controls. In the dark
  /// variant black. Under a [YiviPaletteScope] of a sheet: the sheet.
  ///
  /// In the dark variant every layer is lighter than the one it lies on:
  /// [background] < [sheet] < [surface] = [raised], [surface] < [tint],
  /// [raised] < [raisedTint]. A sheet's content gets the raised levels
  /// through [YiviPaletteScope] ([darkOnSheet]). In the light variant the
  /// sheet is the page colour, white cards on both, so nothing needs a
  /// shadow to stand out; on a sheet [tint] is a step deeper, so a fill
  /// right on the sheet still shows ([lightOnSheet]).
  final Color background;

  /// Soft fill for chips, icon squares and grouped cells.
  final Color tint;

  /// Cards, rows and section groups.
  final Color surface;

  /// Background of sheets and of the detail pane next to a list.
  final Color sheet;

  /// Cards, rows and fields on a sheet: in the dark variant one step above
  /// [sheet]. Read it as [surface] under a sheet's [YiviPaletteScope].
  final Color raised;

  /// [tint] on a [raised] card.
  final Color raisedTint;

  /// Body text.
  final Color text;

  /// Headings and neutral icons.
  final Color heading;

  /// The ink of secondary buttons (outlined, text, neutral) and content
  /// icon buttons: a dark grey in light mode, softer than [heading]'s black.
  final Color buttonInk;

  /// Labels and secondary text.
  final Color secondaryText;

  /// Chevrons, dashed outlines.
  final Color faint;

  /// Dividers inside groups.
  final Color divider;

  /// Outlines of chips, segmented controls and source chips.
  final Color outline;

  /// Drag handles.
  final Color handle;

  final Color link;

  /// The soft blue behind an info icon, e.g. a status disc. Not [tint],
  /// which is the page colour in the light theme.
  final Color infoSurface;

  /// Text on a tip box (an [outline]-coloured note), e.g. "Don't hold the
  /// passport directly under a lamp".
  final Color noteText;
  final Color successSurface;
  final Color successText;
  final Color warningSurface;
  final Color warningText;

  /// Behind what a requestor keeps of the shared data ("{requestor}
  /// bewaart"), and its text and icon: a warm tint.
  final Color keepSurface;
  final Color keepText;
  final Color errorSurface;
  final Color errorText;

  /// Text and icons of destructive actions.
  final Color danger;

  /// Icon and label of the selected tab: the brand red, in the dark variant
  /// a fully saturated, brighter red.
  final Color selectedTab;

  /// The shadow of what floats over the page (the tab bar, menus, toasts).
  final Color glassShadow;

  /// Fill of the button that confirms a destructive action.
  final Color dangerFill;

  /// Behind the part of a text that matches a search, with [text] on it.
  /// Dark variant: a deep amber, so light text stays above 4.5:1 on it.
  final Color searchMark;

  /// The floating tab bar of a phone held upright (iOS): the capsule, its
  /// 1 edge and a 1 rim along its top. Glass, as iOS's own: off-white
  /// (dark: grey) and partly see-through, over the blurred page.
  final Color tabBar;
  final Color tabBarEdge;
  final Color tabBarRim;

  /// The platter under the open tab in the floating tab bar: iOS's own
  /// grey (dark: black, darker than the bar).
  final Color tabPlatter;

  /// Icons and labels of the other tabs in the floating tab bar.
  final Color tabInk;

  /// The drop a finger on the floating tab bar lifts the platter into: the
  /// tint of the band round its magnified middle, the gleam at its top, the
  /// line along its top, the fainter lines along its bottom and sides, and
  /// its fine rim.
  final Color tabLensTint;
  final Color tabLensGloss;
  final Color tabLensGlossRim;
  final Color tabLensGlossLow;
  final Color tabLensRim;

  /// Brand red, the same in both variants.
  final Color primary = const Color(0xFFBA3354);

  /// The mid green: [successInk] in dark mode, and the fill of the green
  /// square and of a switch that is on, the same in both themes.
  static const successMark = Color(0xFF00973A);

  /// The light [link], [danger] and [buttonInk] as constants, for the
  /// activity badges, which are the same in both themes.
  static const lightLink = Color(0xFF1D4E89);
  static const lightDanger = Color(0xFFBD1919);
  static const lightButtonInk = Color(0xFF484747);

  /// Icons on the amber of a warning ([squareAmber]): dark, where the red
  /// takes white. The same in both themes.
  static const onAmber = Color(0xFF3D2700);

  const YiviPalette._({
    required this.brightness,
    required this.background,
    required this.tint,
    required this.surface,
    required this.sheet,
    required this.raised,
    required this.raisedTint,
    required this.text,
    required this.heading,
    required this.buttonInk,
    required this.secondaryText,
    required this.faint,
    required this.divider,
    required this.outline,
    required this.handle,
    required this.link,
    required this.infoSurface,
    required this.noteText,
    required this.successSurface,
    required this.successText,
    required this.warningSurface,
    required this.warningText,
    required this.keepSurface,
    required this.keepText,
    required this.errorSurface,
    required this.errorText,
    required this.danger,
    required this.selectedTab,
    required this.glassShadow,
    required this.dangerFill,
    required this.searchMark,
    required this.tabBar,
    required this.tabBarEdge,
    required this.tabBarRim,
    required this.tabPlatter,
    required this.tabInk,
    required this.tabLensTint,
    required this.tabLensGloss,
    required this.tabLensGlossRim,
    required this.tabLensGlossLow,
    required this.tabLensRim,
  });

  static const light = YiviPalette._(
    brightness: Brightness.light,
    background: Color(0xFFEAF3F9),
    tint: Color(0xFFEAF3F9),
    surface: Color(0xFFFFFFFF),
    sheet: Color(0xFFEAF3F9),
    raised: Color(0xFFFFFFFF),
    raisedTint: Color(0xFFEAF3F9),
    text: Color(0xFF000000),
    heading: Color(0xFF000000),
    buttonInk: lightButtonInk,
    // #757375 is 4.18:1 on the background; this passes AA.
    secondaryText: Color(0xFF6B696B),
    faint: Color(0xFF9F9A9A),
    divider: Color(0xFFEAE5E2),
    outline: Color(0xFFCFE4EF),
    handle: Color(0xFFD7D2CD),
    link: lightLink,
    infoSurface: Color(0xFFDCEAF6),
    noteText: Color(0xFF123254),
    successSurface: Color(0xFFD7EFE0),
    successText: Color(0xFF00602A),
    warningSurface: Color(0xFFFBEFD8),
    warningText: Color(0xFF7A4F00),
    keepSurface: Color(0xFFFFF1D6),
    keepText: Color(0xFF3D2700),
    errorSurface: Color(0xFFF5DBDB),
    errorText: Color(0xFF9E1414),
    danger: lightDanger,
    selectedTab: Color(0xFFBA3354),
    glassShadow: Color(0x1A000000),
    dangerFill: Color(0xFFBD1919),
    searchMark: Color(0xFFFFE88F),
    tabBar: Color(0xB8F6F6F6),
    tabBarEdge: Color(0x14000000),
    tabBarRim: Color(0xB3FFFFFF),
    // iOS's own grey (#DDDDDD on its #F4F4F4 bar), as a shade of the
    // glass it lies in.
    tabPlatter: Color(0x1A000000),
    tabInk: Color(0xFF000000),
    tabLensTint: Color(0x0AFFFFFF),
    tabLensGloss: Color(0x38FFFFFF),
    tabLensGlossRim: Color(0xFFFFFFFF),
    tabLensGlossLow: Color(0xB3FFFFFF),
    tabLensRim: Color(0x29000000),
  );

  // Neutral greys: no blue cast.
  static const dark = YiviPalette._(
    brightness: Brightness.dark,
    background: Color(0xFF000000),
    tint: Color(0xFF2C2C2E),
    surface: Color(0xFF1C1C1E),
    sheet: Color(0xFF141416),
    // iOS's secondary grouped background, as [surface]: a card on a sheet
    // is one step above the sheet's own colour.
    raised: Color(0xFF1C1C1E),
    raisedTint: Color(0xFF3A3A3C),
    text: Color(0xFFF2F2F4),
    heading: Color(0xFFF2F2F4),
    buttonInk: Color(0xFFF2F2F4),
    secondaryText: Color(0xFFA3A0A2),
    faint: Color(0xFF6F6C6E),
    divider: Color(0xFF38383A),
    outline: Color(0xFF3A3A3C),
    handle: Color(0xFF48484A),
    link: Color(0xFF8DBBF2),
    infoSurface: Color(0xFF1B2A3A),
    noteText: Color(0xFFCFE4FF),
    successSurface: Color(0xFF133324),
    successText: Color(0xFF7EDBA4),
    warningSurface: Color(0xFF33270F),
    warningText: Color(0xFFF2C46B),
    keepSurface: Color(0xFF3A2B12),
    keepText: Color(0xFFF6DDB0),
    errorSurface: Color(0xFF3A1A1C),
    errorText: Color(0xFFFF9A9A),
    danger: Color(0xFFFF7A7A),
    selectedTab: Color(0xFFFF2D55),
    glassShadow: Color(0x73000000),
    dangerFill: Color(0xFFC42B2B),
    searchMark: Color(0xFF6B5300),
    tabBar: Color(0xB82C2C2E),
    tabBarEdge: Color(0x1FFFFFFF),
    tabBarRim: Color(0x2EFFFFFF),
    // Black, darker than the bar.
    tabPlatter: Color(0xFF000000),
    tabInk: Color(0xFFD9D6D4),
    tabLensTint: Color(0x1F242426),
    tabLensGloss: Color(0x1AFFFFFF),
    tabLensGlossRim: Color(0x8CFFFFFF),
    tabLensGlossLow: Color(0x38FFFFFF),
    tabLensRim: Color(0x38FFFFFF),
  );

  /// [light] for a sheet's content: the sheet as [background], and [tint]
  /// and [raisedTint] a step deeper than the sheet (1.12:1, as white on the
  /// sheet), so a soft fill right on the sheet doesn't vanish into it.
  static final lightOnSheet = light._with(
    background: light.sheet,
    tint: const Color(0xFFD9E7F2),
    raisedTint: const Color(0xFFD9E7F2),
  );

  /// [dark] for a sheet's content: [background] is the sheet, [surface]
  /// and [tint] are the raised levels.
  static final darkOnSheet = dark._with(
    background: dark.sheet,
    tint: dark.raisedTint,
    surface: dark.raised,
  );

  /// [light] for the content of a white card on the page (a request on a
  /// tablet, [YiviPaletteScope.onCard]): the card as [background], and
  /// what is white on the page ([surface]) a soft fill on it.
  static final lightOnCard = light._with(
    background: light.surface,
    surface: const Color(0xFFF1F6FA),
  );

  /// [dark] for the content of such a card: each level one step lighter.
  static final darkOnCard = dark._with(
    background: dark.surface,
    surface: dark.tint,
    tint: dark.raisedTint,
  );

  /// This palette with the levels given changed; everything else the same.
  YiviPalette _with({
    Color? background,
    Color? tint,
    Color? surface,
    Color? raisedTint,
  }) => YiviPalette._(
    brightness: brightness,
    background: background ?? this.background,
    tint: tint ?? this.tint,
    surface: surface ?? this.surface,
    sheet: sheet,
    raised: raised,
    raisedTint: raisedTint ?? this.raisedTint,
    text: text,
    heading: heading,
    buttonInk: buttonInk,
    secondaryText: secondaryText,
    faint: faint,
    divider: divider,
    outline: outline,
    handle: handle,
    link: link,
    infoSurface: infoSurface,
    noteText: noteText,
    successSurface: successSurface,
    successText: successText,
    warningSurface: warningSurface,
    warningText: warningText,
    keepSurface: keepSurface,
    keepText: keepText,
    errorSurface: errorSurface,
    errorText: errorText,
    danger: danger,
    selectedTab: selectedTab,
    glassShadow: glassShadow,
    dangerFill: dangerFill,
    searchMark: searchMark,
    tabBar: tabBar,
    tabBarEdge: tabBarEdge,
    tabBarRim: tabBarRim,
    tabPlatter: tabPlatter,
    tabInk: tabInk,
    tabLensTint: tabLensTint,
    tabLensGloss: tabLensGloss,
    tabLensGlossRim: tabLensGlossRim,
    tabLensGlossLow: tabLensGlossLow,
    tabLensRim: tabLensRim,
  );

  bool get isDark => brightness == Brightness.dark;

  /// The one green of every icon and icon badge (a trust check, the
  /// "received" badge, a done tick, a chosen option): [successText] in
  /// light mode, the darker green that carries a white glyph best; in dark
  /// mode [successMark], which reads as green there where [successText] is
  /// a pale mint. For green text use [successTextInk] or [successPillInk].
  Color get successInk => isDark ? successMark : successText;

  /// Green text on a card, row or page ("Staat nu in je app", the "Known
  /// to Yivi" line): [successText] in light mode; in dark mode the one text
  /// green, brighter than [successMark] but of the same family: 9.6:1 on
  /// black, 7.8:1 on the dark surface, 6.9:1 on a raised card on a sheet.
  Color get successTextInk => isDark ? darkTextGreen : successText;

  /// Green text on a [successSurface] fill (the "Known to Yivi" pill):
  /// [successText] in light mode; in dark mode the same text green, 6.3:1
  /// on the dark green.
  Color get successPillInk => isDark ? darkTextGreen : successText;

  /// The coloured squares of the More tab, Settings and the help pages (as
  /// iOS Settings), each with a white icon: grey (the Increase Contrast
  /// edge), amber, rose (the brand red; in dark [selectedTab]), green
  /// ([successMark]), blue (the light [link]), danger red (the light
  /// [danger]; in dark [dangerFill]), purple and teal.
  Color get squareGrey => const Color(0xFF7F8387);
  Color get squareAmber => const Color(0xFFEBA73B);
  Color get squareRose => isDark ? selectedTab : primary;
  Color get squareGreen => successMark;
  Color get squareBlue => light.link;
  Color get squareDanger => isDark ? dangerFill : light.danger;
  Color get squarePurple => const Color(0xFF6D55B5);
  Color get squareTeal => const Color(0xFF00838F);

  /// The one green for text in dark mode; icons stay [successInk].
  static const darkTextGreen = Color(0xFF30C86A);

  /// Fill of a red button that cannot be pressed yet: a neutral step
  /// above the page, with [secondaryText] on it (4.3:1 light, 4.4:1 dark).
  /// Solid, so it still covers the button it replaces while sheet pages
  /// change.
  Color get disabledFill =>
      isDark ? const Color(0xFF3A3A3C) : const Color(0xFFD9E7F2);

  /// Fill of the row picked in a list, and of a bar button with filters on:
  /// a rose, the brand red let through.
  Color get pickedFill => primary.withValues(alpha: isDark ? 0.22 : 0.12);

  /// Over a row under the finger: iOS's system grey 4, as a shade of what it
  /// lies on. The theme's highlight colour.
  Color get rowPress =>
      isDark ? const Color(0x21FFFFFF) : const Color(0x2E000000);

  /// Text and icons on a [link] fill (a filter chip, a count badge): white
  /// on the dark blue (8.4:1); on the light blue of dark mode, where white
  /// is only 2:1, a deep navy (8.1:1).
  Color get onLink => isDark ? const Color(0xFF0E2238) : Colors.white;

  /// The Yivi logo (without margins) for this variant: the dark one has the
  /// colours of the dark iOS app icon.
  String get logoAsset => yiviAsset(
    isDark ? "non-free/logo_no_margin_dark.svg" : "non-free/logo_no_margin.svg",
  );

  /// Fill and strong colour of [tone]: a dialog's icon disc, a status
  /// picture, a soft box. The strong colour colours an icon, so success's
  /// is the icon green ([successInk]).
  (Color, Color) tone(YiviTone tone) => switch (tone) {
    YiviTone.neutral => (infoSurface, heading),
    YiviTone.info => (infoSurface, link),
    YiviTone.success => (successSurface, successInk),
    YiviTone.warning => (warningSurface, warningText),
    YiviTone.danger => (errorSurface, danger),
  };

  /// The palette for [context]: its brightness, and the raised levels on a
  /// sheet ([YiviPaletteScope]).
  static YiviPalette of(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final scope = context
        .dependOnInheritedWidgetOfExactType<YiviPaletteScope>();
    if (scope != null) {
      final dark = brightness == Brightness.dark;
      return scope.card
          ? (dark ? darkOnCard : lightOnCard)
          : (dark ? darkOnSheet : lightOnSheet);
    }
    return forBrightness(brightness);
  }

  static YiviPalette forBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  /// The font family of the display face ([display]).
  static const displayFont = "Alexandria";

  /// Alexandria, the display face used for headings in the redesign. A
  /// big title (from 20) is in [text], pure black in light; smaller
  /// headings in [heading].
  TextStyle display(double size, {FontWeight weight = FontWeight.w600}) =>
      TextStyle(
        package: packageName,
        fontFamily: displayFont,
        fontSize: size,
        height: size <= 16 ? 1.4 : 1.3,
        fontWeight: weight,
        color: size >= 20 ? text : heading,
      );

  /// The title of a result or status screen.
  TextStyle get titleResult =>
      display(26, weight: FontWeight.w700).copyWith(height: 34 / 26);

  /// What a step or permission screen asks.
  TextStyle get titleStep =>
      display(24, weight: FontWeight.w700).copyWith(height: 30 / 24);

  /// A title where the layout is short on room: the PIN header, sideways,
  /// a low sheet step.
  TextStyle get titleCompact =>
      display(22, weight: FontWeight.w700).copyWith(height: 30 / 22);

  /// The title of an empty state, a dialog, or a step that has little to
  /// say.
  TextStyle get titleSmall => display(20, weight: FontWeight.w700);

  /// The title in a bar: the app bar, a sheet's bar, the title that stays
  /// when a page scrolls. 17, as iOS draws them.
  TextStyle get barTitle => display(17);

  /// A text button in a bar ("Done", "Edit"). 17, as iOS draws them.
  TextStyle get barAction => body(17);

  /// The header above a group of rows or cards, in sentence case: quiet,
  /// in the secondary grey. The one look for every section heading.
  TextStyle get sectionHeader => display(15).copyWith(color: secondaryText);

  /// A small heading in line with other text: a party's name, what was done.
  /// Lines of 20.
  TextStyle get smallHeading => display(15).copyWith(height: 20 / 15);

  /// The title of a list row.
  TextStyle get rowTitle => body(16);

  /// The running text under the title of a result, a status or a step.
  TextStyle get lead => rowTitle.copyWith(height: 24 / 16);

  /// Running text. (`text` is the colour.)
  TextStyle get paragraph => body(15);

  /// [paragraph] in lines of 22: a text on its own, under a picture or in a
  /// dialog.
  TextStyle get paragraphLoose => paragraph.copyWith(height: 22 / 15);

  /// [paragraph] in lines of 21: the lead under a heading.
  TextStyle get paragraphSnug => paragraph.copyWith(height: 21 / 15);

  /// [paragraph] in lines of 20: a line or two beside or under a control.
  TextStyle get paragraphTight => paragraph.copyWith(height: 20 / 15);

  /// Secondary running text.
  TextStyle get paragraphSmall => body(14);

  /// [paragraphSmall] in lines of 20.
  TextStyle get paragraphSmallSnug => paragraphSmall.copyWith(height: 20 / 14);

  /// [paragraphSmallSnug] in semibold: a field's label, a toast, a value in
  /// a pill.
  TextStyle get paragraphSmallStrong =>
      body(14, weight: FontWeight.w600).copyWith(height: 20 / 14);

  /// The subtitle of a list row, a note.
  TextStyle get rowSubtitle => body(13);

  /// [rowSubtitle] in lines of 18: a line under a name.
  TextStyle get rowSubtitleSnug => rowSubtitle.copyWith(height: 18 / 13);

  /// [rowSubtitle] in lines of 19: a note of a few lines.
  TextStyle get rowSubtitleLoose => rowSubtitle.copyWith(height: 19 / 13);

  /// Tags, fine print.
  TextStyle get caption => body(12);

  /// Open Sans, used for body text.
  TextStyle body(double size, {FontWeight weight = FontWeight.w400}) =>
      TextStyle(
        fontFamily: "Open Sans",
        fontSize: size,
        height: size <= 12 ? 16 / 12 : 1.45,
        fontWeight: weight,
        color: text,
      );
}

/// Marks a sheet's content (or the detail pane next to a list): below it,
/// [YiviPalette.of] gives the raised levels, so a card there is lighter than
/// the sheet it lies on. In the light variant only [YiviPalette.tint]
/// changes ([YiviPalette.lightOnSheet]).
class YiviPaletteScope extends InheritedWidget {
  const YiviPaletteScope.onSheet({super.key, required super.child})
    : card = false;

  /// The content of a white card on the page ([YiviPalette.lightOnCard]).
  const YiviPaletteScope.onCard({super.key, required super.child})
    : card = true;

  final bool card;

  @override
  bool updateShouldNotify(YiviPaletteScope oldWidget) => oldWidget.card != card;
}

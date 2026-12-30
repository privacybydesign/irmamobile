import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "page_transitions.dart";
import "yivi_palette.dart";

class YiviThemeData {
  /// Light or dark. The colour fields below keep their names in both
  /// variants and mean the same role (`light` is the plain surface behind
  /// content, `dark` the plain text colour), so screens built on them follow
  /// the app brightness without changes. Text and icons on a coloured fill
  /// (primary buttons, badges, camera overlays) use [onPrimary], which is
  /// white in both.
  final Brightness brightness;
  bool get isDark => brightness == Brightness.dark;

  // Main colors
  final Color primary = YiviPalette.light.primary;
  Color get secondary => neutralExtraDark; // Used for buttons and headlines

  /// Text and icons on [primary] and other coloured fills.
  final Color onPrimary = Colors.white;

  // Background / contrast colors
  final Color backgroundPrimary; // Used on scaffolds

  Color get surfacePrimary =>
      light; // Used on cards etc, to contrast with the background

  // Grey swatch, from the text colour ([dark]) to the surface ([light]).
  final Color dark;
  final Color neutralExtraDark;
  final Color neutral;
  final Color light;

  // Communicating colors
  final Color error;
  final Color errorSurface;
  final Color link;

  // Fonts
  final String primaryFontFamily = YiviPalette.bodyFont;
  final String secondaryFontFamily = YiviPalette.bodyFont;

  // Set in the constructor body, as they depend on each other.

  // Main theme components
  late final TextTheme textTheme;
  late final ThemeData themeData;

  // Other textstyles that cannot be included in TextTheme
  late final TextStyle hyperlinkTextStyle;

  /// The light theme. [YiviThemeData.dark] has the same fields with the
  /// colours of the dark palette of the redesign.
  YiviThemeData() : this._(YiviPalette.light);

  YiviThemeData.dark() : this._(YiviPalette.dark);

  YiviThemeData._(YiviPalette palette)
    : brightness = palette.brightness,
      backgroundPrimary = palette.isDark ? palette.background : palette.surface,
      dark = palette.text,
      neutralExtraDark = palette.isDark
          ? const Color(0xFFD9D6D4)
          : palette.buttonInk,
      neutral = palette.faint,
      light = palette.surface,
      error = palette.danger,
      errorSurface = palette.errorSurface,
      link = palette.link {
    //Init color scheme
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: onPrimary,
      secondary: secondary,
      onSecondary: light,
      error: error,
      onError: onPrimary,
      surface: surfacePrimary,
      onSurface: dark,
    );

    //Init Text theme
    textTheme = TextTheme(
      displayLarge: TextStyle(
        fontFamily: primaryFontFamily,
        fontSize: 26,
        height: 36 / 26,
        fontWeight: FontWeight.w700,
        color: neutralExtraDark,
      ),
      displayMedium: TextStyle(
        fontFamily: primaryFontFamily,
        fontSize: 24,
        height: 30 / 24,
        fontWeight: FontWeight.w700,
        color: neutralExtraDark,
      ),
      displaySmall: TextStyle(
        fontFamily: primaryFontFamily,
        fontSize: 18,
        height: 36 / 18,
        fontWeight: FontWeight.w600,
        color: neutralExtraDark,
      ),
      headlineMedium: TextStyle(
        fontFamily: primaryFontFamily,
        fontSize: 16.0,
        height: 24 / 16,
        fontWeight: FontWeight.w600,
        color: neutralExtraDark,
      ),
      headlineSmall: TextStyle(
        fontFamily: primaryFontFamily,
        fontSize: 16.0,
        height: 24 / 16,
        fontWeight: FontWeight.w400,
        color: neutralExtraDark,
      ),
      titleLarge: TextStyle(
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w500,
        color: neutralExtraDark,
      ),
      bodyLarge: TextStyle(
        fontFamily: secondaryFontFamily,
        fontSize: 16.0,
        fontWeight: FontWeight.bold,
        color: dark,
      ),
      bodyMedium: TextStyle(
        fontFamily: secondaryFontFamily,
        fontSize: 16.0,
        height: 24.0 / 16.0,
        fontWeight: FontWeight.w400,
        color: dark,
      ),
      labelSmall: TextStyle(
        fontSize: 12.0,
        height: 16.0 / 12.0,
        fontWeight: FontWeight.w600,
        color: dark,
      ),
      titleMedium: TextStyle(
        fontSize: 16.0,
        height: 22.0 / 18.0,
        fontWeight: FontWeight.normal,
        color: dark,
      ),
      titleSmall: TextStyle(
        fontSize: 16.0,
        height: 22.0 / 16.0,
        fontWeight: FontWeight.w500,
        color: dark,
      ),
      bodySmall: TextStyle(
        fontSize: 14.0,
        height: 24.0 / 14.0,
        fontWeight: FontWeight.normal,
        color: dark,
      ),
      labelLarge: TextStyle(
        fontFamily: primaryFontFamily,
        fontSize: 16,
        height: 24 / 16,
        fontWeight: FontWeight.w700,
        color: onPrimary,
      ),
    );

    //Init Input Decoration Theme
    final inputDecorationTheme = InputDecorationTheme(
      labelStyle: textTheme.labelSmall,
      enabledBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: neutral),
      ),
      focusedBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: secondary, width: 2.0),
      ),
      errorBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: error, width: 2.0),
      ),
      disabledBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: neutral),
      ),
      errorStyle: textTheme.bodyMedium?.copyWith(color: error),
    );

    //Init App Bar Theme
    final appBarTheme = AppBarTheme(
      elevation: 0,
      iconTheme: IconThemeData(color: dark),
      toolbarTextStyle: textTheme.bodyMedium,
      titleTextStyle: textTheme.titleLarge,
      // Android 15+ ignores bar colors under enforced edge-to-edge; icon
      // brightness is what stays readable.
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: brightness, // iOS: the background brightness
        systemNavigationBarColor: backgroundPrimary,
        systemNavigationBarIconBrightness: isDark
            ? Brightness.light
            : Brightness.dark,
      ),
    );

    //Init extra textstyles
    hyperlinkTextStyle = TextStyle(
      fontFamily: secondaryFontFamily,
      fontSize: 16.0,
      height: 24.0 / 16.0,
      fontWeight: FontWeight.w700,
      color: link,
      decoration: TextDecoration.underline,
    );

    // Init final ThemeData composed of all theme components.
    themeData = ThemeData(
      brightness: brightness,
      fontFamily: primaryFontFamily,
      scaffoldBackgroundColor: backgroundPrimary,
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
      ),
      colorScheme: colorScheme,
      textTheme: textTheme,
      appBarTheme: appBarTheme,
      inputDecorationTheme: inputDecorationTheme,
      progressIndicatorTheme: ProgressIndicatorThemeData(color: primary),
      pageTransitionsTheme: yiviPageTransitionsTheme,
      // No ripple. A pressed row lights up grey, as in an iOS list (system
      // grey 4 over the row, drawn by RowPress); buttons and cards give
      // their own feedback instead (they scale or give way).
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: palette.rowPress,
      textButtonTheme: const TextButtonThemeData(style: _noInk),
      elevatedButtonTheme: const ElevatedButtonThemeData(style: _noInk),
      outlinedButtonTheme: const OutlinedButtonThemeData(style: _noInk),
      filledButtonTheme: const FilledButtonThemeData(style: _noInk),
      iconButtonTheme: const IconButtonThemeData(style: _noInk),
      checkboxTheme: const CheckboxThemeData(overlayColor: _noOverlay),
      radioTheme: const RadioThemeData(overlayColor: _noOverlay),
      switchTheme: const SwitchThemeData(overlayColor: _noOverlay),
    );
  }
}

class YiviTheme extends InheritedWidget {
  final YiviThemeData data;
  final YiviThemeData darkData;

  /// The two variants, built once: per platform, as [ThemeData] takes its
  /// defaults from it.
  static final _built =
      <TargetPlatform, ({YiviThemeData light, YiviThemeData dark})>{};

  // YiviTheme provides the IRMA ThemeData to descendents. Therefore descendents
  // must be wrapped in a Builder.
  factory YiviTheme({Key? key, required WidgetBuilder builder}) {
    final built = _built[defaultTargetPlatform] ??= (
      light: YiviThemeData(),
      dark: YiviThemeData.dark(),
    );
    return YiviTheme._(
      key: key,
      data: built.light,
      darkData: built.dark,
      child: Builder(builder: builder),
    );
  }

  const YiviTheme._({
    super.key,
    required this.data,
    required this.darkData,
    required super.child,
  });

  @override
  bool updateShouldNotify(InheritedWidget oldWidget) {
    return (oldWidget as YiviTheme).data != data;
  }

  /// The variant matching the brightness of the nearest [Theme]: dark below a
  /// MaterialApp in dark mode, light everywhere else (including above the
  /// MaterialApp, where the app picks its `theme` and `darkTheme`).
  static YiviThemeData of(BuildContext context) {
    final theme = context.dependOnInheritedWidgetOfExactType<YiviTheme>()!;
    return Theme.of(context).brightness == Brightness.dark
        ? theme.darkData
        : theme.data;
  }

  /// Both variants, for the MaterialApp's `theme` and `darkTheme`.
  static YiviTheme variantsOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<YiviTheme>()!;
}

/// A press shows no ink: no ripple and no pressed or hover wash.
const _noInk = ButtonStyle(
  splashFactory: NoSplash.splashFactory,
  overlayColor: _noOverlay,
);

const _noOverlay = WidgetStatePropertyAll<Color>(Colors.transparent);

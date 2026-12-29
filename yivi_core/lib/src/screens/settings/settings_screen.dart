import "dart:async";

import "package:flutter_i18n/flutter_i18n.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../data/irma_preferences.dart";
import "../../models/clear_all_data_event.dart";
import "../../providers/app_providers.dart";
import "../../providers/email_linking_provider.dart";
import "../../providers/irma_repository_provider.dart";
import "../../providers/preferences_provider.dart";
import "../../routing/navigation.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_tone.dart";
import "../../util/adaptive_layout.dart";
import "../../util/i18n.dart";
import "../../util/language.dart";
import "../../widgets/feedback/dialog.dart";
import "../../widgets/layout/column_stack.dart";
import "../../widgets/surfaces/inset_group.dart";
import "../../widgets/surfaces/list_row.dart";
import "../add_data/secure_app.dart";
import "../change_language/change_language_screen.dart";
import "../more/widgets/more_subpage.dart";
import "../more/widgets/tiles.dart";
import "../more/widgets/tiles_radio.dart";
import "../pin/providers/biometric_provider.dart";

class SettingsScreen extends ConsumerStatefulWidget {
  /// Shown in the More tab's detail pane: no app bar, a title on the page.
  final bool embedded;

  const SettingsScreen({super.key, this.embedded = false});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool showDeveloperModeToggle = false;

  @override
  void initState() {
    super.initState();
    //Delay to make build context available
    Future.delayed(Duration.zero).then((_) async {
      // If developer mode is initially true the developer mode toggle
      // should be visible for the lifecycle of this widget.
      if (!mounted) {
        return;
      }
      final inDeveloperMode = await ref
          .read(irmaRepositoryProvider)
          .getDeveloperMode()
          .first;

      // Another page took its place in the pane meanwhile.
      if (inDeveloperMode && mounted) {
        setState(() {
          showDeveloperModeToggle = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(irmaRepositoryProvider);
    final prefs = ref.read(preferencesProvider);
    final language = FlutterI18n.currentLocale(context)?.languageName() ?? "";

    return MoreSubpage(
      embedded: widget.embedded,
      titleKey: "settings.title",
      top: 8,
      physics: const AlwaysScrollableScrollPhysics(),
      fillHeight: true,
      children: [
        // Every switch in one group, each with its explanation under
        // the label.
        Consumer(
          builder: (context, ref, _) {
            // Biometric unlock comes first, but only when the device
            // has biometrics enrolled.
            final biometricAvailable =
                ref.watch(biometricAvailableProvider).value ?? false;
            final biometricEnabled = ref.watch(biometricEnabledProvider);
            final palette = YiviPalette.of(context);
            return InsetGroup(
              dividerIndent: ListRow.iconRowIndent,
              children: [
                if (biometricAvailable) ...[
                  ToggleTile(
                    key: const Key("biometric_toggle"),
                    iconData: Icons.fingerprint_rounded,
                    iconFill: palette.squareTeal,
                    labelTranslationKey: "settings.biometric_unlock",
                    subtitleTranslationKey:
                        "settings.biometric_unlock_explanation",
                    // Enabling requires a successful biometric prompt;
                    // on failure the pref stays false and the switch
                    // (driven by the stream) reverts. Disabling needs
                    // no auth.
                    onChanged: (value) async {
                      if (!value) {
                        await prefs.biometricEnabled.set(false);
                        return;
                      }
                      final ok = await ref
                          .read(biometricServiceProvider)
                          .authenticate(
                            localizedReason: context.tr(
                              "pin.biometric_confirm_reason",
                            ),
                          );
                      if (ok) {
                        await prefs.biometricEnabled.set(true);
                      }
                    },
                    value: biometricEnabled,
                  ),
                  // Belongs to the one above: indented, and greyed out
                  // while biometric unlock is off (the pref is ignored
                  // until it is re-enabled).
                  ToggleTile(
                    key: const Key("biometric_immediate_toggle"),
                    iconData: Icons.bolt_rounded,
                    iconFill: palette.squareTeal,
                    labelTranslationKey: "settings.biometric_immediate",
                    subtitleTranslationKey:
                        "settings.biometric_immediate_explanation",
                    indent: 16,
                    enabled: biometricEnabled,
                    onChanged: prefs.biometricImmediate.set,
                    value: ref.watch(biometricImmediateProvider),
                  ),
                ],
                ToggleTile(
                  key: const Key("report_toggle"),
                  iconData: Icons.bug_report_outlined,
                  iconFill: palette.squareAmber,
                  labelTranslationKey: "settings.report_errors",
                  subtitleTranslationKey: "settings.report_errors_explanation",
                  onChanged: prefs.reportErrors.set,
                  value: ref.watch(reportErrorsProvider),
                ),
                // Android keeps the app out of screenshots and recordings; iOS
                // can only cover the app while the screen is recorded or
                // shared. The same preference switches both off, under a label
                // that says what it does on the platform at hand.
                ToggleTile(
                  key: const Key("screenshot_toggle"),
                  iconData: Icons.screenshot_outlined,
                  iconFill: palette.squareBlue,
                  labelTranslationKey: isIOSTheme(context)
                      ? "settings.enable_screen_recording"
                      : "settings.enable_screenshots",
                  subtitleTranslationKey: isIOSTheme(context)
                      ? "settings.enable_screen_recording_explanation"
                      : "settings.enable_screenshots_explanation",
                  onChanged: prefs.screenshotsEnabled.set,
                  value: ref.watch(screenshotsEnabledProvider),
                ),
                // Off: cards stay where they are instead of moving from one
                // place to the next.
                ToggleTile(
                  key: const Key("card_movement_toggle"),
                  iconData: Icons.animation_rounded,
                  iconFill: palette.squarePurple,
                  labelTranslationKey: "settings.card_movement",
                  subtitleTranslationKey: "settings.card_movement_explanation",
                  onChanged: prefs.cardMovement.set,
                  value: ref.watch(cardMovementProvider),
                ),
                if (showDeveloperModeToggle)
                  ToggleTile(
                    key: const Key("dev_mode_toggle"),
                    iconData: Icons.code_rounded,
                    iconFill: palette.squareGrey,
                    labelTranslationKey: "settings.developer_mode",
                    onChanged: repo.setDeveloperMode,
                    value: ref.watch(developerModeProvider),
                  ),
              ],
            );
          },
        ),
        // Light, dark, or as the system: one choice, marked.
        Builder(
          builder: (context) {
            final appearance = ref.watch(appearanceProvider);
            return RadioTilesCard(
              // Rebuilt with the stored choice when it changes.
              key: ValueKey("appearance_select_${appearance.name}"),
              header: context.tr("settings.appearance"),
              options: [
                for (final a in Appearance.values)
                  context.tr("settings.appearance_${a.name}"),
              ],
              defaultSelectedIndex: appearance.index,
              onChanged: (i) => prefs.appearance.set(Appearance.values[i]),
            );
          },
        ),
        Consumer(
          builder: (context, ref, _) => InsetGroup(
            header: context.tr("settings.other"),
            dividerIndent: ListRow.iconRowIndent,
            children: [
              if (ref.watch(emailLinkAvailableProvider))
                InternalLinkTile(
                  key: const Key("link_email_link"),
                  iconData: Icons.mail_outline_rounded,
                  iconFill: YiviPalette.of(context).squareBlue,
                  labelTranslationKey: "settings.link_email",
                  onTap: () => secureApp(context),
                ),
              Tile(
                key: const Key("change_language_link"),
                isLink: false,
                iconData: Icons.language_rounded,
                iconFill: YiviPalette.of(context).squareGreen,
                labelTranslationKey: "settings.language",
                value: language,
                // Open beside Instellingen.
                selected:
                    ColumnStack.maybeOf(
                      context,
                    )?.isOpen(languageSettingsSource) ??
                    false,
                onTap: () => openLanguageSettings(context),
              ),
              InternalLinkTile(
                key: const Key("change_pin_link"),
                iconData: Icons.lock_outline_rounded,
                iconFill: YiviPalette.of(context).squareRose,
                labelTranslationKey: "settings.change_pin",
                onTap: context.pushChangePinScreen,
              ),
              Tile(
                isLink: false,
                key: const Key("delete_link"),
                iconData: Icons.delete_outline_rounded,
                iconFill: YiviPalette.of(context).squareDanger,
                danger: true,
                labelTranslationKey: "settings.delete",
                onTap: () => showConfirmDeleteDialog(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// What opens Taal beside Instellingen: its row.
const languageSettingsSource = "change_language";

/// Taal: beside Instellingen in the More tab's column stack, else pushed
/// as a page of its own.
void openLanguageSettings(BuildContext context) {
  final stack = ColumnStack.maybeOf(context);
  if (stack == null) return context.pushLanguageSettingsScreen();
  stack.open(
    source: languageSettingsSource,
    builder: (_) => ChangeLanguageScreen(),
  );
}

Future<void> showConfirmDeleteDialog(BuildContext context) async {
  final confirmed = await showConfirmDialog(
    context,
    icon: const ToneDisc(
      icon: Icons.delete_outline_rounded,
      tone: YiviTone.danger,
    ),
    destructive: true,
    titleKey: "settings.confirm_delete_dialog.title",
    messageKey: "settings.confirm_delete_dialog.explanation",
    confirmKey: "settings.confirm_delete_dialog.confirm",
    cancelKey: "settings.confirm_delete_dialog.deny",
  );

  if (confirmed && context.mounted) {
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(irmaRepositoryProvider).bridgedDispatch(ClearAllDataEvent());
  }
}

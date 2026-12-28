import "package:flutter/semantics.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../providers/preferences_provider.dart";
import "../../routing/navigation.dart";
import "../../theme/yivi_motion.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/i18n.dart";
import "../../widgets/sheet/sheet.dart";
import "../pin/providers/biometric_provider.dart";
import "biometric/enrollment_biometric_screen.dart";
import "done/enrollment_done_page.dart";
import "enrollment_failed_screen.dart";
import "enrollment_provider.dart";
import "enrollment_state.dart";
import "error_reports/enrollment_error_reports_screen.dart";
import "pin/enrollment_pin_page.dart";
import "terms/enrollment_terms_screen.dart";
import "welcome/welcome_screen.dart";
import "widgets/enrollment_actions.dart";
import "widgets/enrollment_bar.dart";
import "widgets/enrollment_step_page.dart";
import "widgets/wallet_deleted_confirmation.dart";

class EnrollmentScreen extends ConsumerStatefulWidget {
  const EnrollmentScreen({super.key});

  @override
  ConsumerState<EnrollmentScreen> createState() => _EnrollmentScreenState();
}

class _EnrollmentScreenState extends ConsumerState<EnrollmentScreen> {
  /// The PIN chosen, for the PIN again to compare with. Kept here, not in
  /// build: anything that rebuilds the screen between the two (a theme
  /// change) would otherwise forget it.
  String _chosenPin = "";

  final _navigator = GlobalKey<NavigatorState>();
  final _welcome = GlobalKey<WelcomeScreenState>();

  /// One for as long as the screen is there. Made anew on every build, a
  /// rebuild between a page coming in and the frame after it (the account
  /// already made during Face ID: setting up, then done at once) took the
  /// navigator from the controller that was about to start the flight, and
  /// nothing flew.
  final _heroes = MaterialApp.createMaterialHeroController();

  /// Use Face ID waits for the system prompt.
  var _biometricBusy = false;

  @override
  void initState() {
    super.initState();
    // The default for this value is intentionally
    // different for the fresh install and upgrade flows.
    ref.read(preferencesProvider).longPin.set(false);
  }

  @override
  void dispose() {
    _heroes.dispose();
    super.dispose();
  }

  var _leaving = false;

  /// The Face ID step was shown: the done page comes in over it, and its
  /// tile turns into the lock.
  var _biometricShown = false;

  /// The done page says "You're all set": Continue is there from then on,
  /// not while it still says the app is being set up.
  var _doneRevealed = false;

  /// Continue on the done page: into the app.
  Future<void> _onEnrollmentCompleted(BuildContext context) async {
    if (_leaving) return;
    _leaving = true;
    // LockGate handles displaying the PIN overlay if the app is still
    // locked after enrollment.
    if (context.mounted) context.goHomeScreen();
  }

  /// The steps a back swipe or the system back button may leave: the terms,
  /// error reports and choosing the PIN (back while entering it again goes
  /// back to choosing, on the same page). Face ID can't go back (the account
  /// is being made), nor can setting up.
  static bool _canGoBack(EnrollmentState state) =>
      state is EnrollmentTerms ||
      state is EnrollmentErrorReports ||
      state is EnrollmentChoosePin;

  static bool _hasBack(EnrollmentState state) =>
      _canGoBack(state) || state is EnrollmentConfirmPin;

  Future<void> _useBiometric() async {
    setState(() => _biometricBusy = true);
    await ref
        .read(biometricServiceProvider)
        .confirmAndEnable(
          localizedReason: context.tr(BiometricService.confirmReasonKey),
        );
    if (!mounted) return;
    setState(() => _biometricBusy = false);
    ref.read(enrollmentProvider.notifier).biometricDone();
  }

  void _biometricNotNow() {
    ref.read(biometricServiceProvider).dismissPrompt();
    ref.read(enrollmentProvider.notifier).biometricDone();
  }

  /// The buttons of [step] (null: none, as on the PIN).
  EnrollmentStepActions? _actionsAt(BuildContext context, _Step step) {
    final enrollment = ref.read(enrollmentProvider.notifier);
    switch (step) {
      case _Step.welcome:
        return EnrollmentStepActions(
          primary: context.tr("enrollment.welcome.start"),
          primaryKey: const Key("enrollment_next_button"),
          onPrimary: () => _welcome.currentState?.start(),
        );
      case _Step.terms:
        return EnrollmentStepActions(
          primary: context.tr("enrollment.terms.accept"),
          primaryKey: const Key("enrollment_terms_continue"),
          onPrimary: enrollment.termsAccepted,
        );
      case _Step.errorReports:
        return EnrollmentStepActions(
          primary: context.tr("enrollment.error_reports.share"),
          primaryKey: const Key("error_reports_share"),
          onPrimary: () => enrollment.errorReportsChosen(share: true),
          secondary: context.tr("enrollment.error_reports.dont_share"),
          secondaryKey: const Key("error_reports_dont_share"),
          onSecondary: () => enrollment.errorReportsChosen(share: false),
        );
      case _Step.biometric:
        final kind = biometricKindOf(
          context,
          ref.watch(biometricTypeProvider).value,
        );
        return EnrollmentStepActions(
          primary: context.tr("enrollment.biometric.use_$kind"),
          primaryKey: const Key("biometric_enable"),
          onPrimary: _biometricBusy ? null : _useBiometric,
          secondary: context.tr("enrollment.biometric.not_now"),
          secondaryKey: const Key("biometric_not_now"),
          onSecondary: _biometricBusy ? null : _biometricNotNow,
        );
      case _Step.done:
        // Done: Continue, into the app, once the account is there.
        if (ref.watch(enrollmentProvider) is! EnrollmentCompleted ||
            !_doneRevealed) {
          return null;
        }
        return EnrollmentStepActions(
          primary: context.tr("ui.continue"),
          primaryKey: const Key("enrollment_continue"),
          onPrimary: () => _onEnrollmentCompleted(context),
        );
      case _Step.pin:
        return null;
    }
  }

  List<Page<Object?>> _pages(BuildContext context, EnrollmentState state) {
    final enrollment = ref.read(enrollmentProvider.notifier);
    final at = _Step.of(state);
    final space = enrollmentBarHeight + YiviSpace.x8;
    Widget step(Widget child) =>
        EnrollmentBarSpace(height: space, child: child);
    Page<Object?> page(_Step which, Widget child, {bool canPop = true}) =>
        EnrollmentStepPage(
          key: which.key!,
          child: PopScope(
            canPop: canPop,
            // Entering the PIN again: back goes back to choosing, here.
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop &&
                  state is EnrollmentConfirmPin &&
                  which == _Step.pin) {
                enrollment.back();
              }
            },
            child: child,
          ),
        );

    return [
      page(
        _Step.welcome,
        WelcomeScreen(
          key: _welcome,
          onContinue: () => enrollment.next(language: context.lang),
        ),
      ),
      if (at.reached(_Step.terms))
        page(
          _Step.terms,
          step(EnrollmentTermsScreen(actions: _actionsAt(context, .terms)!)),
          canPop: state is EnrollmentTerms,
        ),
      if (at.reached(_Step.errorReports))
        page(
          _Step.errorReports,
          step(
            EnrollmentErrorReportsScreen(
              actions: _actionsAt(context, .errorReports)!,
            ),
          ),
          canPop: state is EnrollmentErrorReports,
        ),
      if (at.reached(_Step.pin))
        page(
          _Step.pin,
          step(
            EnrollmentPinPage(
              // Chosen until choosing starts over: confirmed, the page
              // stays as it is while the next comes in.
              chosen: state is EnrollmentChoosePin ? null : _chosenPin,
              onChosen: (pin) {
                _chosenPin = pin;
                enrollment.pinChosen(pin);
              },
              onConfirmed: enrollment.pinConfirmed,
              onMismatch: enrollment.pinMismatch,
            ),
          ),
          canPop: state is EnrollmentChoosePin,
        ),
      if (at.reached(_Step.biometric) && state is! EnrollmentFailed)
        page(
          _Step.biometric,
          step(
            EnrollmentBiometricScreen(
              actions: _actionsAt(context, .biometric)!,
            ),
          ),
          canPop: false,
        ),
      if (state case EnrollmentFailed(:final error))
        _FadePage(
          key: const ValueKey("failed"),
          child: PopScope(
            canPop: false,
            child: EnrollmentFailedScreen(
              error: error,
              onPrevious: enrollment.back,
              onRetryEnrollment: enrollment.retry,
            ),
          ),
        )
      else if (at == _Step.done)
        // After the last step: the app sets up around the lock from the
        // PIN, then it's done, and Continue goes into the app.
        _FadePage(
          key: const ValueKey("done"),
          duration: enrollmentDoneFadeDuration,
          child: PopScope(
            canPop: false,
            child: EnrollmentDonePage(
              ready: state is EnrollmentCompleted,
              actions: _actionsAt(context, .done),
              heroTag: _biometricShown
                  ? enrollmentBiometricHeroTag
                  : enrollmentLockHeroTag,
              onRevealed: () {
                if (mounted) setState(() => _doneRevealed = true);
              },
            ),
          ),
        ),
    ];
  }

  /// A page went. When it is the step on screen, the user went back (a back
  /// swipe, or the system back button): the enrollment follows. Pages the
  /// enrollment itself takes away need nothing.
  void _removed(Page<Object?> page) {
    final state = ref.read(enrollmentProvider);
    final key = _Step.of(state).key;
    if (key != null && page.key == key && _canGoBack(state)) {
      ref.read(enrollmentProvider.notifier).back();
    }
  }

  @override
  Widget build(BuildContext context) {
    final enrollment = ref.read(enrollmentProvider.notifier);
    final state = ref.watch(enrollmentProvider);
    if (state is EnrollmentBiometric) _biometricShown = true;
    // Set up again after a failure: the done page starts over.
    if (state is! EnrollmentCompleted) _doneRevealed = false;
    // The bar (back) is there on the steps, not on the welcome page nor
    // while setting up.
    final at = _Step.of(state);
    final onStep = at != _Step.welcome && at != _Step.done;
    final layered = EnrollmentActionsScope.fits(context);

    return WalletDeletedConfirmation(
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        // AnnotatedRegion replaces the whole style; the theme's has readable
        // bar icons for the current brightness (Android 15+ keeps only those).
        value:
            Theme.of(context).appBarTheme.systemOverlayStyle ??
            (YiviPalette.of(context).isDark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark),
        child: EnrollmentActionsScope(
          layered: layered,
          // The page colour under the steps: while one fades out and the
          // next in, neither covers the screen.
          child: ColoredBox(
            color: YiviPalette.of(context).background,
            child: Stack(
              children: [
                // The system back button goes back a step, as the bar's does.
                // A screen reader reads the bar first, then the step.
                Semantics(
                  container: true,
                  sortKey: const OrdinalSortKey(1),
                  child: NavigatorPopHandler(
                    enabled: _hasBack(state),
                    onPopWithResult: (_) => _navigator.currentState?.maybePop(),
                    child: HeroControllerScope(
                      controller: _heroes,
                      // A sheet goes over the bar and the buttons too.
                      child: SheetsOverEverything(
                        child: Navigator(
                          key: _navigator,
                          pages: _pages(context, state),
                          onDidRemovePage: _removed,
                        ),
                      ),
                    ),
                  ),
                ),
                // Over the pages, so it stays put while they change under it.
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: Semantics(
                    container: true,
                    sortKey: const OrdinalSortKey(0),
                    child: EnrollmentBar(
                      visible: onStep,
                      onBack: _hasBack(state) ? enrollment.back : null,
                    ),
                  ),
                ),
                // The buttons too, on a phone held upright.
                if (layered)
                  EnrollmentActionsLayer(actions: _actionsAt(context, at)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The steps of the enrollment, in order. The pages up to the one on
/// screen are stacked, so each step comes in over the one before and back
/// takes it away. The PIN is one page, chosen and then entered again on it.
enum _Step {
  welcome,
  terms,
  errorReports,
  pin,
  biometric,

  /// Setting up or failed: over the last step.
  done;

  /// Where [state] is.
  static _Step of(EnrollmentState state) => switch (state) {
    EnrollmentWelcome() => welcome,
    EnrollmentTerms() => terms,
    EnrollmentErrorReports() => errorReports,
    EnrollmentChoosePin() || EnrollmentConfirmPin() => pin,
    EnrollmentBiometric() => biometric,
    Enrolling() || EnrollmentCompleted() || EnrollmentFailed() => done,
  };

  /// The step's page key; none after the last step (its page is not a
  /// step).
  ValueKey<String>? get key => switch (this) {
    welcome => const ValueKey("welcome"),
    terms => const ValueKey("terms"),
    errorReports => const ValueKey("error_reports"),
    pin => const ValueKey("pin"),
    biometric => const ValueKey("biometric"),
    done => null,
  };

  /// Whether [step] is this one or one before it.
  bool reached(_Step step) => index >= step.index;
}

/// A page that comes in over the steps (setting up, a failure) without
/// sliding: it is not a step. The step under it fades away first and only
/// then the page's own content comes in, so the two are never read through
/// each other; what flies between them (the lock) is all that is seen to
/// move.
class _FadePage extends Page<void> {
  final Widget child;
  final Duration duration;

  const _FadePage({
    super.key,
    required this.child,
    this.duration = YiviMotion.standard,
  });

  @override
  Route<void> createRoute(BuildContext context) => _FadeRoute(this);
}

/// Builds from the page it has now, not the one it was made with: the done
/// page turns ready while it is on screen.
class _FadeRoute extends EnrollmentRoute {
  _FadeRoute(_FadePage page) : super(settings: page);

  _FadePage get _page => settings as _FadePage;

  @override
  Duration get duration => _page.duration;

  @override
  Widget get child => _page.child;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => Stack(
    fit: StackFit.expand,
    children: [
      // The page colour over the step: the step going.
      FadeTransition(
        opacity: CurveTween(curve: enrollmentOldOut).animate(animation),
        child: ColoredBox(color: YiviPalette.of(context).background),
      ),
      FadeTransition(
        opacity: CurveTween(
          curve: const Interval(0.4, 1, curve: YiviMotion.ease),
        ).animate(animation),
        child: child,
      ),
    ],
  );
}

import "package:flutter/foundation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";

import "src/data/device_risk.dart";
import "src/providers/device_protection_providers.dart";
import "src/providers/pane_selection_provider.dart";
import "src/providers/preferences_provider.dart";
import "src/providers/redirect_state_provider.dart";
import "src/routing/adaptive_page.dart";
import "src/routing/navigation.dart";
import "src/routing/route_paths.dart";
import "src/screens/activity/activity_detail_screen.dart";
import "src/screens/app_integrity/app_integrity_blocked_screen.dart";
import "src/screens/change_language/change_language_screen.dart";
import "src/screens/change_pin/change_pin_screen.dart";
import "src/screens/debug/debug_screen.dart";
import "src/screens/device_lock/device_lock_required_screen.dart";
import "src/screens/enrollment/enrollment_screen.dart";
import "src/screens/error/error_screen.dart";
import "src/screens/home/home_screen.dart";
import "src/screens/home/pane_handoffs.dart";
import "src/screens/loading/loading_screen.dart";
import "src/screens/name_changed/name_changed_screen.dart";
import "src/screens/need_help/help_problem.dart";
import "src/screens/need_help/need_help_screen.dart";
import "src/screens/required_update/required_update_screen.dart";
import "src/screens/reset_pin/reset_pin_screen.dart";
import "src/screens/rooted_warning/rooted_warning_screen.dart";
import "src/screens/session/session_screen.dart";
import "src/screens/settings/settings_screen.dart";

final RouteObserver<PageRoute> routeObserver = RouteObserver<PageRoute>();

/// A route whose screen is presented by [mode] on tablets and comes in with
/// [phone] on phones (see [AdaptivePage]).
GoRoute _adaptive({
  required PresentationMode mode,
  PhoneTransition phone = PhoneTransition.push,
  required String path,
  required GoRouterWidgetBuilder builder,
  List<RouteBase> routes = const [],
}) => GoRoute(
  path: path,
  routes: routes,
  pageBuilder: (context, state) => AdaptivePage<void>(
    key: state.pageKey,
    name: state.uri.path,
    mode: mode,
    phoneTransition: phone,
    child: builder(context, state),
  ),
);

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

/// The app's router. It goes where [redirectStateProvider] says, again on
/// every change of it.
final routerProvider = Provider<GoRouter>((ref) {
  final redirectState = ValueNotifier(RedirectState.initial);
  ref.listen(redirectStateProvider, (_, next) {
    if (next.value case final state?) redirectState.value = state;
  });
  final router = _createRouter(ref, redirectState);
  ref.onDispose(() {
    router.dispose();
    redirectState.dispose();
  });
  return router;
});

GoRouter _createRouter(Ref ref, ValueListenable<RedirectState> redirectState) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    observers: [routeObserver],
    initialLocation: RoutePaths.loading,
    refreshListenable: redirectState,
    errorBuilder: (context, state) => RouteNotFoundScreen(),
    routes: [
      _adaptive(
        mode: PresentationMode.sheet,
        path: RoutePaths.error,
        builder: (context, state) => ErrorScreen(
          details: ErrorRouteArgs.fromState(state).message,
          onTapClose: context.pop,
        ),
      ),
      GoRoute(
        path: RoutePaths.loading,
        pageBuilder: (context, state) =>
            NoTransitionPage(name: RoutePaths.loading, child: LoadingScreen()),
      ),
      _adaptive(
        mode: PresentationMode.full,
        path: RoutePaths.resetPin,
        builder: (context, state) => ResetPinScreen(),
      ),
      // Not under /home/settings: the screen has a navigator of its own.
      _adaptive(
        mode: PresentationMode.sheet,
        path: "/change_pin",
        builder: (context, state) => ChangePinScreen(),
      ),
      // The enrollment lays itself out for every size (two columns when the
      // window is wider than high), so it gets the whole window.
      _adaptive(
        mode: PresentationMode.window,
        path: RoutePaths.enrollment,
        builder: (context, state) => EnrollmentScreen(),
      ),
      GoRoute(
        path: RoutePaths.home,
        pageBuilder: (context, state) {
          final instant =
              TransitionStyleProvider.shouldPerformInstantTransitionToHome(
                context,
              );
          if (instant) {
            TransitionStyleProvider.resetInstantTransitionToHomeMark(context);
          }
          return _HomePage(
            key: state.pageKey,
            instant: instant,
            child: HomeScreen(),
          );
        },
        routes: [
          // An ordinary page, pushed from the side. On tablets the details
          // show in the pane instead.
          _adaptive(
            mode: PresentationMode.full,
            path: "activity_details",
            builder: (context, state) {
              final log = ActivityRouteArgs.fromState(state).log;
              return activityHandoff(
                log,
                ActivityDetailsScreen(
                  args: ActivityDetailsScreenArgs(logEntry: log),
                ),
              );
            },
          ),
          // Hulp nodig? and its steps: beside the rail in the More tab's
          // columns (the pages hand themselves over), else pages of their
          // own.
          _adaptive(
            mode: PresentationMode.full,
            path: "need_help",
            // Opened with what the app knows (from an activity or an
            // error), it stays a page of its own: the pane would lose that.
            builder: (context, state) => switch (state.extra) {
              final HelpContext helpContext => NeedHelpScreen(
                helpContext: helpContext,
              ),
              _ => morePageHandoff(MorePage.needHelp, const NeedHelpScreen()),
            },
            routes: [
              for (final path in ["answer", "contact", "search"])
                _adaptive(
                  mode: PresentationMode.full,
                  path: path,
                  builder: (context, state) => switch (state.extra) {
                    final NeedHelpStep step when step.onItsOwn =>
                      needHelpStepPage(path, step),
                    final NeedHelpStep step => moreSubpageHandoff(
                      MorePage.needHelp,
                      source: needHelpStepSource(path, step),
                      column: (_) => needHelpStepPage(path, step),
                      child: needHelpStepPage(path, step),
                    ),
                    _ => const NeedHelpScreen(),
                  },
                ),
            ],
          ),
          _adaptive(
            mode: PresentationMode.sheet,
            path: "debug",
            builder: (context, state) => const DebugScreen(),
          ),
          // Instellingen and Taal: beside the rail in the More tab's
          // columns, else pages of their own.
          _adaptive(
            mode: PresentationMode.full,
            path: "settings",
            builder: (context, state) =>
                morePageHandoff(MorePage.settings, const SettingsScreen()),
            routes: [
              _adaptive(
                mode: PresentationMode.full,
                path: "change_language",
                builder: (context, state) => moreSubpageHandoff(
                  MorePage.settings,
                  source: languageSettingsSource,
                  column: (_) => ChangeLanguageScreen(),
                  child: ChangeLanguageScreen(),
                ),
              ),
            ],
          ),
        ],
      ),
      _adaptive(
        mode: PresentationMode.window,
        phone: PhoneTransition.rise,
        path: "/session",
        builder: (context, state) {
          final args = SessionRouteParams.fromState(state);
          return SessionScreen(
            sessionId: args.sessionId,
            hasUnderlyingSession: args.hasUnderlyingSession,
          );
        },
      ),
      _adaptive(
        mode: PresentationMode.full,
        path: RoutePaths.deviceLockRequired,
        builder: (context, state) {
          final requirement = ref.read(deviceLockRequirementProvider);
          return DeviceLockRequiredScreen(
            onOpenSettingsPressed: requirement.openSecuritySettings,
            onCheckAgainPressed: requirement.recheck,
            onContinueAnywayPressed: requirement.skipForDebugging,
          );
        },
      ),
      _adaptive(
        mode: PresentationMode.full,
        path: RoutePaths.appIntegrityBlocked,
        builder: (context, state) => const AppIntegrityBlockedScreen(),
      ),
      _adaptive(
        mode: PresentationMode.full,
        path: RoutePaths.rootedWarning,
        // The warning follows the risk that is due, so accepting the first
        // makes way for the second without leaving the route.
        builder: (context, state) => Consumer(
          builder: (context, ref, _) {
            final risk =
                ref.watch(pendingDeviceRiskProvider).value ?? DeviceRisk.rooted;
            // The button accepts the risk the screen explains, and only
            // that one.
            return RootedWarningScreen(
              key: ValueKey(risk),
              risk: risk,
              onAccept: () =>
                  acceptDeviceRisk(ref.read(preferencesProvider), risk),
            );
          },
        ),
      ),
      _adaptive(
        mode: PresentationMode.full,
        path: "/name_changed",
        builder: (context, state) {
          return NameChangedScreen(
            onContinuePressed: () => ref
                .read(preferencesProvider)
                .showNameChangedNotification
                .set(false),
          );
        },
      ),
      _adaptive(
        mode: PresentationMode.full,
        path: RoutePaths.updateRequired,
        builder: (context, state) => RequiredUpdateScreen(),
      ),
    ],
    redirect: (context, state) =>
        redirectState.value.redirect(state.matchedLocation),
  );
}

class RouteNotFoundScreen extends StatelessWidget {
  const RouteNotFoundScreen();

  @override
  Widget build(BuildContext context) {
    if (kDebugMode) {
      throw Exception(
        "Route not found. Invalid route or invalid arguments were specified.",
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text("Page not found")),
      body: const Center(child: Text("")),
    );
  }
}

/// The home page: comes in at once ([instant], after loading, a PIN
/// change or an issuance) or pushed. One kind of page either way, so that
/// building it again (a card opened over it) updates the route home is in
/// instead of replacing it, which would build home anew with its lists back
/// at the top.
class _HomePage extends MaterialPage<void> {
  final bool instant;

  const _HomePage({
    required super.key,
    required this.instant,
    required super.child,
  }) : super(name: RoutePaths.home);

  @override
  Route<void> createRoute(BuildContext context) => instant
      ? PageRouteBuilder<void>(
          settings: this,
          pageBuilder: (_, _, _) => child,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        )
      : super.createRoute(context);
}

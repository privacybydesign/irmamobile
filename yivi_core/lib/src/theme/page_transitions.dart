import "package:material_ui/material_ui.dart";

import "back_swipe_transitions.dart";

/// Wraps the platform's page transitions so that "Reduce motion" turns every
/// push into a cross-fade.
class _YiviPageTransitionsBuilder extends PageTransitionsBuilder {
  final PageTransitionsBuilder platform;

  const _YiviPageTransitionsBuilder(this.platform);

  @override
  Duration get transitionDuration => platform.transitionDuration;

  @override
  Duration get reverseTransitionDuration => platform.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      platform.delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return FadeTransition(opacity: animation, child: child);
    }
    return platform.buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}

/// The iOS page transitions on iOS and Android, with a back swipe (or
/// Android's back gesture) that finishes smoothly
/// ([YiviCupertinoPageTransitionsBuilder]); elsewhere the platform's own.
/// Each wrapped in [_YiviPageTransitionsBuilder].
const yiviPageTransitionsTheme = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: _YiviPageTransitionsBuilder(
      YiviCupertinoPageTransitionsBuilder(),
    ),
    TargetPlatform.iOS: _YiviPageTransitionsBuilder(
      YiviCupertinoPageTransitionsBuilder(),
    ),
    TargetPlatform.macOS: _YiviPageTransitionsBuilder(
      YiviCupertinoPageTransitionsBuilder(),
    ),
    TargetPlatform.linux: _YiviPageTransitionsBuilder(
      ZoomPageTransitionsBuilder(),
    ),
    TargetPlatform.windows: _YiviPageTransitionsBuilder(
      ZoomPageTransitionsBuilder(),
    ),
    TargetPlatform.fuchsia: _YiviPageTransitionsBuilder(
      ZoomPageTransitionsBuilder(),
    ),
  },
);

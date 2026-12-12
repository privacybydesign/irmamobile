import "package:flutter/widgets.dart";

/// Pages a screen pushed over itself, taken away with it: a request that
/// ends while one of them is open must not leave it on screen.
class PushedRoutes {
  /// Push on the app's own navigator, over a flow with a navigator of its
  /// own (and its bar).
  final bool root;

  PushedRoutes({this.root = false});

  final _routes = <Route<dynamic>>{};

  /// Pushes [route] on [context]'s navigator and keeps it until it is gone.
  Future<T?> push<T>(BuildContext context, Route<T> route) {
    _routes.add(route);
    return Navigator.of(
      context,
      rootNavigator: root,
    ).push(route).whenComplete(() => _routes.remove(route));
  }

  /// Pushes [route] with [routes] when there are, else on [context]'s
  /// navigator.
  static Future<T?> pushOn<T>(
    PushedRoutes? routes,
    BuildContext context,
    Route<T> route,
  ) => routes?.push(context, route) ?? Navigator.of(context).push(route);

  /// Takes the pages still open away, after this frame (the navigator may
  /// be building).
  void dispose() {
    final routes = [..._routes];
    _routes.clear();
    if (routes.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final route in routes) {
        if (route.isActive) route.navigator?.removeRoute(route);
      }
    });
  }
}

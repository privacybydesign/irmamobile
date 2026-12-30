import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "../../routing.dart";
import "../util/rebuild_when_safe.dart";

/// For the gates around the app, above the router's own widgets: rebuilds
/// on every navigation ([rebuildWhenSafe]) and knows where the app is
/// ([currentPath]).
mixin RebuildOnNavigation<T extends ConsumerStatefulWidget>
    on ConsumerState<T>, RebuildWhenSafe<T> {
  late final GoRouter _router = ref.read(routerProvider);

  /// The path of the page on screen.
  String get currentPath =>
      _router.routerDelegate.currentConfiguration.uri.path;

  @override
  void initState() {
    super.initState();
    _router.routerDelegate.addListener(rebuildWhenSafe);
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(rebuildWhenSafe);
    super.dispose();
  }
}

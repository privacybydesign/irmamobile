import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:rxdart/rxdart.dart";

import "../../../models/error_event.dart";
import "../../../providers/irma_repository_provider.dart";
import "../../../util/after_frame.dart";
import "../../error/error_screen.dart";

/// A debug management screen that shows the error screen for every
/// [ErrorEvent] while it is open.
mixin ShowsErrorEvents<T extends StatefulWidget> on State<T> {
  StreamSubscription? _errorSubscription;

  @override
  void initState() {
    super.initState();

    afterFrame(() async {
      final repo = repositoryOf(context);
      _errorSubscription = repo.getEvents().whereType<ErrorEvent>().listen(
        _onErrorEvent,
      );
    });
  }

  Future<void> _onErrorEvent(ErrorEvent event) async {
    final navigator = Navigator.of(context);
    // ErrorEvents are automatically reported by the IrmaRepository if error reporting is enabled.
    final errorReported = await repositoryOf(
      context,
    ).preferences.reportErrors.stream.first;

    if (!mounted) return;

    navigator.push(
      MaterialPageRoute(
        builder: (context) => ErrorScreen.fromEvent(
          error: event,
          onTapClose: navigator.pop,
          reportable: !errorReported,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _errorSubscription?.cancel();
    super.dispose();
  }
}

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../models/email_code_pointer.dart";
import "../models/session.dart";
import "../models/session_events.dart";
import "../providers/email_issuance_provider.dart";
import "../providers/irma_repository_provider.dart";
import "navigation.dart";

/// First handles the issue wizard if one is present, and subsequently the session is handled.
/// If no wizard is specified, only the session will be performed.
/// If no session is specified, the user will be returned to the HomeScreen after completing the wizard.
/// If pushReplacement is true, then the current screen is being replaced with the handler screen.
Future<void> handlePointer(
  BuildContext context,
  Pointer pointer, {
  bool pushReplacement = false,
}) async {
  try {
    await pointer.validate(irmaRepository: IrmaRepositoryProvider.of(context));
    if (pointer is EmailCodePointer && context.mounted) {
      await _openEmailLink(context, pointer);
    }
  } catch (e) {
    if (!context.mounted) {
      return;
    }
    final message = "error starting session or wizard: $e";
    if (pushReplacement) {
      context.pushReplacementErrorScreen(message: message);
    } else {
      context.pushErrorScreen(message: message);
    }
    return;
  }

  if (pointer is SessionPointer && context.mounted) {
    _startSession(context, pointer, pushReplacement: pushReplacement);
  }
}

/// Continues adding the e-mail address the user asked a code for. When no
/// address is known the code is dropped and the user starts by entering one:
/// a link that someone else sent must not add an address by itself.
Future<void> _openEmailLink(
  BuildContext context,
  EmailCodePointer pointer,
) async {
  final repo = IrmaRepositoryProvider.of(context);
  final container = ProviderScope.containerOf(context, listen: false);

  // A pointer that stays queued is handled again after every unlock.
  repo.setPendingPointer(null);

  final flowOpen = container.exists(emailIssuanceProvider);
  final request = repo.preferences.emailRequest;

  if (request == null) {
    // Used or expired. An open flow already shows what to do next.
    if (flowOpen) return;

    final store = await repo.getCredentialStoreItems().first;
    final issueUrl = store
        .map((item) => item.credential)
        .firstWhere((cred) => cred.credentialId == pointer.credentialId)
        .issueURL!;
    if (!context.mounted) return;
    container
        .read(emailIssuerUrlProvider.notifier)
        .set(Uri.parse(issueUrl).origin);
    context.pushEmailIssuanceScreen();
    return;
  }

  container.read(emailIssuerUrlProvider.notifier).set(request.issuerUrl);
  container.read(emailLinkProvider.notifier).set((
    email: request.email,
    code: pointer.code,
  ));
  if (flowOpen) {
    // Restarts the open flow at the code, see EmailIssuer.build.
    container.invalidate(emailIssuanceProvider);
  } else {
    context.pushEmailIssuanceScreen();
  }
}

/// Dispatches a NewSessionEvent to Go and pushes [SessionScreen] synchronously.
/// The session id is allocated Dart-side so the screen can mount immediately
/// and render its existing "no state yet" loading branch while Go contacts
/// the relying party.
void _startSession(
  BuildContext context,
  SessionPointer sessionPointer, {
  bool pushReplacement = false,
}) {
  final repo = IrmaRepositoryProvider.of(context);

  final sessionId = repo.allocateSessionId();
  // Any session active at this moment is "underlying" — ours does not exist on
  // the Go side yet, so we don't need to exclude it.
  final hasUnderlying = repo.hasActiveSessions();

  repo.bridgedDispatch(
    NewSessionEvent(sessionId: sessionId, request: sessionPointer),
  );

  final params = SessionRouteParams(
    sessionId: sessionId,
    hasUnderlyingSession: hasUnderlying,
  );
  if (pushReplacement) {
    context.pushReplacementSessionScreen(params);
  } else {
    context.pushSessionScreen(params);
  }
}

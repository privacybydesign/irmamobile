import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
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

/// The credentials that the e-mail screens can add. A link that names another
/// one must not point these screens at the issuer of that credential.
const _emailCredentialIds = {
  "pbdf.sidn-pbdf.email",
  "pbdf-staging.sidn-pbdf.email",
};

/// Continues adding the e-mail address the user asked a code for. When no
/// address is known the code is dropped and the user starts by entering one:
/// a link that someone else sent must not add an address by itself.
Future<void> _openEmailLink(
  BuildContext context,
  EmailCodePointer pointer,
) async {
  final repo = IrmaRepositoryProvider.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final issuerUrl = container.read(emailIssuerUrlProvider.notifier);
  final currentPath = GoRouter.of(context).state.uri.path;
  final inEmailFlow = currentPath.startsWith("/issue_email");

  // A pointer that stays queued is handled again after every unlock.
  repo.setPendingPointer(null);

  // The code works once: checking it again would fail and drop the first check.
  if (currentPath == "/issue_email/verify" &&
      container.read(emailIssuanceProvider).enteredCode == pointer.code) {
    return;
  }

  final request = repo.preferences.emailRequest;
  if (request != null) {
    issuerUrl.set(request.issuerUrl);
    final params = VerifyEmailRouteParams(
      email: request.email,
      code: pointer.code,
    );
    if (inEmailFlow) {
      context.pushReplacementVerifyEmailScreen(params);
    } else {
      context.pushVerifyEmailScreen(params);
    }
    return;
  }

  // A used link that is opened again must not cover the session it started.
  if (inEmailFlow || currentPath == "/session") return;
  if (!_emailCredentialIds.contains(pointer.credentialId)) return;

  final store = await repo.getCredentialStoreItems().first;
  final issueUrl = store
      .map((item) => item.credential)
      .where((cred) => cred.credentialId == pointer.credentialId)
      .firstOrNull
      ?.issueURL;
  // Not in the store: for example a staging link without the staging scheme.
  if (issueUrl == null || !context.mounted) return;
  issuerUrl.set(Uri.parse(issueUrl).origin);
  context.pushEmailIssuanceScreen();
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
  if (sessionPointer.dcApi != null) {
    // The platform is waiting on this session, so its ending has to be reported
    // back. Record the id now: the session state that [SessionScreen] sees says
    // nothing about the request having arrived through the Digital Credentials
    // API, except on the success leg.
    repo.markDigitalCredentialsSession(sessionId);
  }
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

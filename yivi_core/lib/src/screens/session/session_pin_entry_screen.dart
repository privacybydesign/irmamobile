import "package:collection/collection.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../models/credential.dart";
import "../../models/session_state.dart";
import "../../providers/session_flow_provider.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/haptics.dart";
import "../../util/i18n.dart";
import "../../widgets/bars/app_bar.dart";
import "../../widgets/buttons/close_button.dart";
import "../../widgets/flight/flight.dart";
import "../pin/pin_entry.dart";
import "../pin/pin_feedback.dart";
import "../pin/yivi_pin_screen.dart";
import "models/session_view.dart";
import "requestor/requestor_card.dart";
import "result/done_flight.dart";

/// Session PIN entry. A thin wrapper around the shared [YiviPinScreen]: it owns
/// only the session-specific bits (close button, submitting spinner, and the
/// wrong-PIN / blocked line driven by [SessionPinPage]). The entry is cleared
/// after a wrong attempt by bumping a [ValueKey], which remounts
/// [YiviPinScreen] with an empty buffer. No biometrics here — sessions always
/// require the PIN.
class SessionPinEntryScreen extends ConsumerStatefulWidget {
  final String title;

  /// What the PIN is for, under the title: "to share your data with …".
  final String? detail;
  final int? remainingAttempts;
  final int? blockedTimeSeconds;
  final bool submitting;
  final ValueChanged<String> onPinEntered;
  final VoidCallback onCancel;

  /// Who the request is from, or who gives the cards being added: their
  /// logo with its trust badge over the PIN.
  final TrustedParty? requestor;

  /// Whether the logo flies on from here into the done screen (sharing and
  /// signing); adding ends on the cards, without the logo.
  final bool logoGoesOn;

  /// Back to what the PIN confirms (the share screen), without stopping the
  /// session; no back button when null.
  final VoidCallback? onBack;

  /// Only the PIN pad, without the screen around it: for a page in a sheet,
  /// which has its own title bar and close button.
  final bool inSheet;

  const SessionPinEntryScreen({
    super.key,
    required this.title,
    required this.onPinEntered,
    required this.onCancel,
    this.detail,
    this.remainingAttempts,
    this.blockedTimeSeconds,
    this.submitting = false,
    this.inSheet = false,
    this.requestor,
    this.logoGoesOn = true,
    this.onBack,
  });

  @override
  ConsumerState<SessionPinEntryScreen> createState() =>
      _SessionPinEntryScreenState();
}

class _SessionPinEntryScreenState extends ConsumerState<SessionPinEntryScreen> {
  int? _previousRemainingAttempts;
  int? _previousBlockedTimeSeconds;

  /// What the pad is told: one more [PinFeedback.clearCount] per wrong PIN
  /// or block, the wrong PIN until the next try, and the block's end.
  PinFeedback _feedback = const PinFeedback();

  /// On the requestor's logo: the share screen's flies here, and the done
  /// screen's from here.
  final _logoKey = GlobalKey(debugLabel: "session_pin_logo");

  @override
  void initState() {
    super.initState();
    // The logo the user just shared with flies over the switch from the
    // share screen; the place stays hidden until it lands.
    final requestor = widget.requestor;
    if (requestor != null) {
      Flight.hide([_logoKey]);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !DoneFlight.flyLogo(
              context,
              logo: _logoKey,
              copy: RequestorLogo(
                requestor: requestor,
                style: RequestorTrustStyle.of(context, requestor),
                size: YiviPinScreen.markSize,
              ),
            )) {
          Flight.show([_logoKey]);
        }
        // Nothing lands what was noted after this page.
        if (!widget.logoGoesOn) DoneFlight.reset();
      });
    }
  }

  @override
  void didUpdateWidget(SessionPinEntryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Blocked: a fresh pad and a countdown; the keypad is off until the
    // block is over.
    if (widget.blockedTimeSeconds != null &&
        _previousBlockedTimeSeconds == null) {
      Haptics.error();
      _feedback = PinFeedback(
        clearCount: _feedback.clearCount + 1,
        wrong: _feedback.wrong,
        left: widget.remainingAttempts,
        blockedUntil: DateTime.now().add(
          Duration(seconds: widget.blockedTimeSeconds!),
        ),
      );
    }
    // Wrong PIN: a fresh pad, saying so (unless blocked, which takes
    // priority).
    else if (widget.remainingAttempts != null &&
        widget.remainingAttempts != _previousRemainingAttempts &&
        widget.blockedTimeSeconds == null) {
      Haptics.error();
      _feedback = PinFeedback(
        clearCount: _feedback.clearCount + 1,
        wrong: true,
        left: widget.remainingAttempts,
        blockedUntil: _feedback.blockedUntil,
      );
    }

    _previousRemainingAttempts = widget.remainingAttempts;
    _previousBlockedTimeSeconds = widget.blockedTimeSeconds;
  }

  void _submit(String pin) {
    // The wrong PIN is said until the next try.
    if (_feedback.wrong) {
      setState(
        () => _feedback = PinFeedback(
          clearCount: _feedback.clearCount,
          left: _feedback.left,
          blockedUntil: _feedback.blockedUntil,
        ),
      );
    }
    // Into the done screen from here, once the PIN is right.
    if (widget.logoGoesOn) DoneFlight.moveLogo(context, _logoKey);
    widget.onPinEntered(pin);
  }

  @override
  Widget build(BuildContext context) {
    final pad = PinEntry(
      mode: SessionEntry(
        detail: widget.detail,
        requestor: widget.requestor,
        logoKey: _logoKey,
      ),
      feedback: PinFeedback(
        clearCount: _feedback.clearCount,
        wrong: _feedback.wrong,
        left: widget.remainingAttempts,
        blockedUntil: _feedback.blockedUntil,
        busy: widget.submitting,
      ),
      onSubmit: _submit,
    );
    if (widget.inSheet) return pad;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: YiviAppBar(
        // The logo and the line under it say what this is: no title.
        titleTranslationKey: widget.title,
        titleVisibility: const AlwaysStoppedAnimation(false),
        leading: switch (widget.onBack) {
          final onBack? => YiviBackButton(onTap: onBack),
          null => const SizedBox.shrink(),
        },
        actions: [YiviCloseButton(onTap: widget.onCancel)],
      ),
      backgroundColor: YiviPalette.of(context).background,
      body: SafeArea(
        bottom: false,
        child: Container(
          alignment: Alignment.center,
          margin: const EdgeInsets.symmetric(horizontal: YiviSpace.pageSide),
          child: pad,
        ),
      ),
    );
  }
}

/// The PIN of session [sessionId], from its [SessionFlow]: the title and
/// what it is for by the session's type, the attempts left, the spinner
/// while the PIN is checked. The PIN goes to the flow.
class SessionPinPage extends ConsumerWidget {
  final int sessionId;

  /// Only the PIN pad, for a page in a sheet.
  final bool inSheet;

  /// Instead of dismissing the session.
  final VoidCallback? onCancel;

  /// Back to the share screen the PIN confirms, the session going on; no
  /// back button when null.
  final VoidCallback? onBack;

  const SessionPinPage({
    super.key,
    required this.sessionId,
    this.inSheet = false,
    this.onCancel,
    this.onBack,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(sessionFlowProvider(sessionId));
    final flow = ref.read(sessionFlowProvider(sessionId).notifier);
    final state = view.state;
    final type = state?.type ?? SessionType.issuance;
    return SessionPinEntryScreen(
      inSheet: inSheet,
      title: sessionTitleKey(type),
      detail: state == null
          ? null
          : _sessionPinDetail(
              context,
              type: type,
              // Adding: who gives the cards, as the offer said (the first
              // card's issuer); else who asks.
              requestor: switch (state.offeredCredentials?.firstOrNull) {
                final card? when type == SessionType.issuance =>
                  card.issuer.name,
                _ => state.requestor.name,
              },
            ),
      remainingAttempts: state?.remainingPinAttempts,
      blockedTimeSeconds: state?.pinBlockedTimeSeconds,
      submitting: view is SessionPin && view.submitting,
      onPinEntered: flow.enterPin,
      onCancel: onCancel ?? flow.dismiss,
      // Sharing or signing: who asks, as on the share screen. Adding: who
      // gives the cards, as on the offer.
      requestor: type == SessionType.issuance
          ? state?.offeredCredentials?.firstOrNull?.issuer
          : state?.requestor,
      logoGoesOn: type != SessionType.issuance,
      onBack: onBack,
    );
  }
}

/// What a session's PIN is for, under its title: "to share your data with
/// {requestor}", "to add data from …" or "to sign for …".
String? _sessionPinDetail(
  BuildContext context, {
  required SessionType type,
  required String requestor,
}) {
  if (requestor.isEmpty) return null;
  return context.tr("session_pin.detail.${type.name}", {
    "requestor": requestor,
  });
}

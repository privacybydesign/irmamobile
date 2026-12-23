import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_svg/svg.dart";
import "package:material_ui/material_ui.dart";
import "package:vcmrtd/vcmrtd.dart";

import "../../../../package_name.dart";
import "../../../models/mrz.dart";
import "../../../providers/nfc_availability_provider.dart";
import "../../../providers/nfc_settings_provider.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/after_frame.dart";
import "../../../util/i18n.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/feedback/spinner.dart";
import "../../../widgets/text/translated_text.dart";
import "document_flow.dart";
import "document_issuance.dart";
import "document_step_in_sheet.dart";
import "document_translation_keys.dart";
import "widgets/document_flow_footer.dart";
import "widgets/nfc_error_dialog.dart";
import "widgets/nfc_stage_pictures.dart";
import "widgets/nfc_stage_view.dart";

/// Where a chip read is, as the stage shows it (`DocumentScanHost`).
enum NfcChipState {
  /// Not listening yet: on iOS until Start.
  waiting,

  /// Listening for the chip (on iOS the system's sheet is up).
  listening,

  /// The chip is being read.
  reading,

  /// The connection with the chip dropped while it was read, and the reader
  /// tries again: the ring keeps its progress and the stage asks to take the
  /// document away and hold it back.
  reconnecting,

  /// iOS ended the NFC session during the read (its sheet is gone): the ring
  /// keeps its progress and the stage offers to read on.
  sessionEnded,

  /// iOS keeps NFC to itself for a moment after reading on was tapped; the
  /// reader tries again by itself.
  waitingForNfc,

  /// Read.
  done,

  /// The read was cancelled (on iOS: the system's sheet).
  cancelled,

  /// NFC is off, the read failed, adding it failed, or the data is being
  /// fetched after the face check: [NfcReadingScreen] shows that itself.
  other,
}

/// Where the read of [reader] is while adding it is [issuance].
NfcChipState nfcChipStateOf(
  DocumentIssuanceState issuance,
  DocumentReaderState reader,
) {
  if (issuance is! IssuanceIdle) return NfcChipState.other;
  return switch (reader) {
    DocumentReaderPending() => NfcChipState.waiting,
    DocumentReaderConnecting() => NfcChipState.listening,
    DocumentReaderAuthenticating() ||
    DocumentReaderReadingCardAccess() ||
    DocumentReaderReadingCOM() ||
    DocumentReaderReadingDataGroup() ||
    DocumentReaderReadingSOD() ||
    DocumentReaderActiveAuthentication() => NfcChipState.reading,
    DocumentReaderSuccess() => NfcChipState.done,
    DocumentReaderCancelled() ||
    DocumentReaderCancelling() => NfcChipState.cancelled,
    DocumentReaderReconnecting(waitingForNfc: true) =>
      NfcChipState.waitingForNfc,
    // Before the chip answered it is still the wait for it; after, the read
    // is interrupted.
    DocumentReaderReconnecting(:final previousState) => switch (nfcChipStateOf(
      issuance,
      previousState,
    )) {
      NfcChipState.waiting || NfcChipState.listening => NfcChipState.listening,
      _ => NfcChipState.reconnecting,
    },
    DocumentReaderSessionEnded() => NfcChipState.sessionEnded,
    _ => NfcChipState.other,
  };
}

/// The request to take the document away and hold it back: while the reader
/// tries again after the connection dropped, and under a read that failed
/// for that.
const nfcRepositionKey = "document_flow.nfc.reposition";

/// Shown when the chip refused the key derived from the scanned or entered
/// details: they are not this document's, so they have to be read again.
const _keyRejectedTitleKey = "document_flow.nfc.key_rejected_title";
const _keyRejectedTipKey = "document_flow.nfc.key_rejected_tip";

/// The chip read of the stage: it starts the read at once, from Start on
/// the chip introduction (on iOS that opens Apple's NFC sheet),
/// carries on when NFC is switched on in the settings, and hands the read
/// to [DocumentIssuance]. While the stage shows the read (the ring, see
/// [nfcChipStateOf]) it shows nothing itself; NFC off, a failed read, a
/// failure to add it and the loader after the face check are its own
/// layouts.
class NfcReadingScreen extends ConsumerStatefulWidget {
  final ScannedMrz mrz;

  /// Which read of [mrz] this is: reading again starts a new one.
  final int attempt;

  const NfcReadingScreen({required this.mrz, this.attempt = 0, super.key});

  @override
  ConsumerState<NfcReadingScreen> createState() => NfcReadingScreenState();
}

/// The error pictures' size in the stage's picture area.
const _errorPictureSize = 240.0;

/// The stages this page shows itself.
enum _NfcStage { waiting, reading, reconnecting, done, nfcOff }

class NfcReadingScreenState extends ConsumerState<NfcReadingScreen>
    with WidgetsBindingObserver {
  // Android polls for the tag and starts a new read by itself, also after a
  // cancel or once NFC is switched on; on iOS each read opens Apple's own
  // NFC sheet, so it only starts as this opens (from Start).
  bool get _listensAtOnce => defaultTargetPlatform == .android;

  ChipRead get _read => (mrz: widget.mrz, attempt: widget.attempt);

  NotifierProvider<DocumentIssuance, DocumentIssuanceState> get _issuance =>
      documentIssuanceProvider(_read);

  /// The reader of [NfcReadingScreen.mrz]'s document.
  NotifierProvider<DocumentReader, DocumentReaderState> get _reader =>
      documentReaderOf(widget.mrz);

  /// A text of this document's chip screen: `{document}.nfc.[part]`.
  String _k(String part) => widget.mrz.documentType.nfcKey(part);

  /// The last read failed right after the connection dropped. vcmrtd reports
  /// that as [DocumentReadingError.unknown], so this is how the page knows to
  /// ask for the document to be held back.
  bool _failedAfterConnectionLoss = false;

  /// NFC was switched off during the read that failed: the page shows the
  /// NFC-off stage and reads again once it is on.
  bool _nfcSwitchedOff = false;

  /// Shown when the chip turns out to be the other card in ID-card format: a
  /// residence permit read as an ID card, or the other way round. Only the ID
  /// card and residence permit flows have them.
  bool get _hasWrongDocumentTexts => widget.mrz is ScannedIdCardMrz;

  /// The document's name, for the `{document}` placeholder.
  String _documentName(BuildContext context) =>
      context.tr(widget.mrz.documentType.nameKey);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    afterFrame(_startAtOnce);
  }

  /// The read, as this opens from Start on the chip introduction: on iOS
  /// also a new one after a cancelled read of the same document.
  void _startAtOnce() {
    if (_listensAtOnce) return _autoStartScanning();
    if (!mounted || ref.read(_issuance) is! IssuanceIdle) return;
    switch (ref.read(_reader)) {
      case DocumentReaderPending():
        _startScanning();
      case DocumentReaderCancelled() || DocumentReaderCancelling():
        _retry();
      default:
        break;
    }
  }

  /// Starts the read without a tap on Android.
  void _autoStartScanning() {
    if (!_listensAtOnce || !mounted) return;
    if (ref.read(_issuance) is! IssuanceIdle) return;
    if (ref.read(_reader) is! DocumentReaderPending) return;

    _startScanning();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == .resumed) _recheckNfc();
  }

  /// Back from the system settings: carry on once NFC is on. The reader keeps
  /// reporting NFC as unavailable, or the read that NFC being switched off
  /// broke as failed, until it is reset.
  Future<void> _recheckNfc() async {
    if (!_waitsForNfc) return;

    final status = await ref
        .read(nfcStatusReaderProvider)()
        .catchError((_) => NfcStatus.notSupported);
    if (!mounted || !_waitsForNfc || status != NfcStatus.enabled) return;

    setState(() => _nfcSwitchedOff = false);
    ref.read(_reader.notifier).reset();
  }

  bool get _waitsForNfc => switch (ref.read(_reader)) {
    DocumentReaderNfcUnavailable() => true,
    DocumentReaderFailed() => _nfcSwitchedOff,
    _ => false,
  };

  /// After a failed read: was NFC switched off during it? vcmrtd takes that
  /// for a chip that moved away. A failing status check counts as on, so
  /// the page keeps the error and its retry.
  Future<void> _checkNfcSwitchedOff() async {
    final status = await ref
        .read(nfcStatusReaderProvider)()
        .catchError((_) => NfcStatus.enabled);
    if (!mounted || status != NfcStatus.disabled) return;
    if (ref.read(_reader) is! DocumentReaderFailed) return;
    setState(() => _nfcSwitchedOff = true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _startScanning() {
    ref
        .read(_issuance.notifier)
        .start(
          messages: _createStageNfcMessageMapper(),
          language: context.lang,
          // The liveness screen can tear this page down; the root outlives it.
          root: Navigator.of(context, rootNavigator: true).context,
        );
  }

  void _retry() {
    ref.read(_issuance.notifier).cancel();
    _startScanning();
  }

  @override
  Widget build(BuildContext context) {
    final issuance = ref.watch(_issuance);
    // Not now on the face check: the reader was dropped while the loader
    // showed, and the new one starts in Pending, which the listen on the
    // reader does not report.
    ref.listen(_issuance, (previous, next) {
      if (previous is IssuancePreparing && next is IssuanceIdle) {
        afterFrame(_autoStartScanning);
      }
    });

    // In a sheet its bar says the data is being fetched while the loader
    // shows: once the face check over it is gone (the loader is switched on
    // under it). After the build: it rebuilds the sheet's bar.
    final flowProvider = documentFlowProvider(widget.mrz.documentType);
    final flow = ref.exists(flowProvider)
        ? ref.read(flowProvider.notifier)
        : null;
    final shown =
        issuance is IssuancePreparing &&
        (ModalRoute.isCurrentOf(context) ?? true);
    if (flow != null) {
      // Still here then, so the sheet step around it is too.
      afterFrame(() => flow.preparing(shown));
    }

    switch (issuance) {
      // After the face check the issuer is called; a loader leads into
      // adding it rather than the finished read.
      case IssuancePreparing():
        return _buildPreparing(context);
      case IssuanceError(error: final WrongDocument error):
        return _buildError(
          context,
          _UiState(
            stateKey: _k(_hasWrongDocumentTexts ? "wrong_document" : "error"),
            tipKey: _k(
              _hasWrongDocumentTexts ? "wrong_document_tip" : "error_generic",
            ),
          ),
          error.details,
        );
      case IssuanceError(:final error):
        return _buildError(
          context,
          _UiState(stateKey: _k("error"), tipKey: _k("error_generic")),
          error.details,
          illustrationAsset: error is FaceRejected
              ? "error/failed_face_verification.svg"
              : "error/general_error_illustration.svg",
        );
      case IssuanceIdle():
        break;
    }

    final passportState = ref.watch(_reader);

    ref.listen(_reader, (previous, next) {
      if (next is DocumentReaderFailed) {
        _failedAfterConnectionLoss = previous is DocumentReaderReconnecting;
        _checkNfcSwitchedOff();
      } else if (_nfcSwitchedOff) {
        setState(() => _nfcSwitchedOff = false);
      }
      if (next is DocumentReaderPending && previous is! DocumentReaderPending) {
        _autoStartScanning();
      }
    });

    // The stage shows the wait, the read and the end; on iOS also a
    // cancelled read (the chip introduction again).
    final onStage = nfcChipStateOf(issuance, passportState);
    if (onStage != NfcChipState.other &&
        (onStage != NfcChipState.cancelled || !_listensAtOnce)) {
      return const SizedBox.shrink();
    }
    if (_stageFor(passportState) == _NfcStage.nfcOff ||
        (passportState is DocumentReaderFailed && _nfcSwitchedOff)) {
      return _buildNfcOff(context);
    }

    final uiState = _passportReadingStateToUiState(passportState);

    if (passportState case DocumentReaderFailed(
      :final error,
      :final logs,
      :final sensitiveLogs,
    )) {
      return _buildError(
        context,
        uiState,
        logs,
        sensitiveLogs: sensitiveLogs,
        // The chip refused the key made from the details: the same details
        // are refused again, so going back to them takes the retry's place.
        onGoBack: error == .accessKeyRejected && flow != null
            ? () {
                ref.read(_issuance.notifier).cancel();
                flow.captureAgain();
              }
            : null,
      );
    }

    // Cancelled, or still cancelling.
    return _buildError(context, uiState, null);
  }

  _NfcStage? _stageFor(DocumentReaderState state) => switch (state) {
    DocumentReaderNfcUnavailable() => _NfcStage.nfcOff,
    // Connecting is the wait for the tag, so the phone has not touched the
    // document yet.
    DocumentReaderPending() || DocumentReaderConnecting() => _NfcStage.waiting,
    DocumentReaderAuthenticating() ||
    DocumentReaderReadingCardAccess() ||
    DocumentReaderReadingCOM() ||
    DocumentReaderReadingDataGroup() ||
    DocumentReaderReadingSOD() ||
    DocumentReaderActiveAuthentication() => _NfcStage.reading,
    DocumentReaderSuccess() => _NfcStage.done,
    // Without a session (ended, or iOS still keeping NFC) no sheet shows
    // this; a new one asks the same as the first.
    DocumentReaderReconnecting(waitingForNfc: true) ||
    DocumentReaderSessionEnded() => _NfcStage.waiting,
    DocumentReaderReconnecting(:final previousState) => switch (_stageFor(
      previousState,
    )) {
      _NfcStage.waiting => _NfcStage.waiting,
      _ => _NfcStage.reconnecting,
    },
    _ => null,
  };

  /// NFC is off: a way to the settings on Android.
  Widget _buildNfcOff(BuildContext context) {
    const keys = "document_flow.nfc";
    // On a tablet (an Android one: an iPad has no NFC) it says tablet.
    final device = useFormSheet(context) ? "_tablet" : "";
    return NfcStageScaffold(
      picture: const NfcOffIllustration(),
      titleKey: "$keys.off_title",
      bodyKey: "$keys.off_body$device",
      textParams: {"document": _documentName(context)},
      actions: [
        if (defaultTargetPlatform == .android)
          DocumentFlowButton(
            labelKey: "$keys.open_settings",
            onPressed: () => ref.read(nfcSettingsOpenerProvider).open(),
          ),
      ],
    );
  }

  /// "One moment, preparing your data…" under a spinner, centred, as on
  /// the canvas.
  Widget _buildPreparing(BuildContext context) {
    final palette = YiviPalette.of(context);
    // The sheet's bar has the title.
    return DocumentStepScaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x48),
          child: Semantics(
            liveRegion: true,
            child: Column(
              mainAxisSize: .min,
              spacing: YiviSpace.x24,
              children: [
                Spinner(size: 44, color: palette.primary, track: true),
                TranslatedText(
                  "face_verification.preparing",
                  textAlign: .center,
                  style: palette.lead.copyWith(color: palette.heading),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The failed or cancelled read, or adding it failed: a stage with the
  /// error's picture and "Try again". With [logs] (a failure), a link under
  /// the text shows them.
  Widget _buildError(
    BuildContext context,
    _UiState uiState,
    String? logs, {
    String? sensitiveLogs,
    String illustrationAsset = "error/general_error_illustration.svg",
    VoidCallback? onGoBack,
  }) {
    return NfcStageScaffold(
      picture: SvgPicture.asset(
        yiviAsset(illustrationAsset),
        width: _errorPictureSize,
        height: _errorPictureSize,
      ),
      titleKey: uiState.stateKey,
      bodyKey: uiState.tipKey,
      textParams: {"document": _documentName(context)},
      actions: [
        onGoBack != null
            ? DocumentFlowButton(labelKey: "ui.go_back", onPressed: onGoBack)
            : DocumentFlowButton(labelKey: "ui.retry", onPressed: _retry),
      ],
      below: logs == null
          ? null
          : TextLink(
              label: context.tr("error.button_show_error"),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) =>
                    NfcErrorDialog(logs: logs, sensitiveLogs: sensitiveLogs),
              ),
            ),
    );
  }

  _UiState _passportReadingStateToUiState(DocumentReaderState state) {
    final stateKey = _getTranslationKeyForState(state);
    final tipKey = _getTipKeyForState(state);

    return _UiState(tipKey: tipKey, stateKey: stateKey);
  }

  String _getTipKeyForState(DocumentReaderState state) {
    // The states with a stage of their own (see [_stageFor]) never get here.
    return switch (state) {
      DocumentReaderFailed(:final error) => _readingErrorToHintKey(error),
      DocumentReaderCancelling() => _k("cancelled_by_user"),
      DocumentReaderCancelled() => _k("cancelled_by_user"),
      _ => throw Exception("unexpected state: $state"),
    };
  }

  String _getTranslationKeyForState(DocumentReaderState state) {
    // The states with a stage of their own (see [_stageFor]) never get here.
    return switch (state) {
      DocumentReaderCancelled() => _k("cancelled"),
      DocumentReaderCancelling() => _k("cancelled_by_user"),
      DocumentReaderFailed(error: .accessKeyRejected) => _keyRejectedTitleKey,
      DocumentReaderFailed() => _k("error"),
      _ => "",
    };
  }

  /// The text on Apple's NFC sheet, in step with the stage, e.g. "Hold
  /// still. Reading the chip: 62%" while reading.
  IosNfcMessageMapper _createStageNfcMessageMapper() {
    const keys = "document_flow.stage.sheet";

    return (state) => switch (_stageFor(state)) {
      _NfcStage.waiting => context.tr("$keys.waiting"),
      _NfcStage.reading => context.tr("$keys.reading", {
        "percent": "${(progressForState(state) * 100).round()}",
      }),
      _NfcStage.reconnecting => context.tr(nfcRepositionKey, {
        "document": _documentName(context),
      }),
      _NfcStage.done => context.tr("$keys.done"),
      _ => context.tr(_getTranslationKeyForState(state)),
    };
  }

  String _readingErrorToHintKey(DocumentReadingError error) {
    return switch (error) {
      // A lost connection: the same request as while the reader tried again.
      .tagLost || .timeoutWaitingForTag => nfcRepositionKey,
      .unknown when _failedAfterConnectionLoss => nfcRepositionKey,
      .unknown => _k("error_generic"),
      .failedToInitiateSession => _k("failed_to_initiate_session"),
      .invalidatedByUser => "",
      .accessKeyRejected => _keyRejectedTipKey,
    };
  }
}

class _UiState {
  final String tipKey;
  final String stateKey;

  _UiState({required this.tipKey, required this.stateKey});
}

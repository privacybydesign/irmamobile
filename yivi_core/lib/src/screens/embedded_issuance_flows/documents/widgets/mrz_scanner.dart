import "package:camera/camera.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:mrz_parser/mrz_parser.dart";

import "../../../../providers/ocr_processor_provider.dart";
import "../../../../util/adaptive_layout.dart";
import "../../../../util/after_frame.dart";
import "../../../../util/mrz_glare.dart";
import "../../../../util/test_detection.dart";
import "../mrz/mrz_reading.dart";
import "mrz_camera_feed.dart";

/// What the camera sees, for the words beside it.
enum MrzLook {
  /// No lines to read yet.
  looking,

  /// A reflection washes out the lines at the bottom of the document.
  glare,

  /// The lines are in view and read once: they must read the same again.
  steady,

  /// Read: [MrzScanner.onSuccess] follows a moment later.
  found,
}

class MrzScanner extends ConsumerStatefulWidget {
  const MrzScanner({
    super.key,
    required this.onSuccess,
    required this.mrzParser,
    this.onLook,
  });
  final void Function(MrzResult mrzResult) onSuccess;
  final MrzParser mrzParser;

  /// Told when what the camera sees changes.
  final ValueChanged<MrzLook>? onLook;

  @override
  MrzScannerState createState() => MrzScannerState();
}

/// Reads the MRZ from the camera. The camera runs only while the scanner is
/// on screen: its route is the current one, its tickers are on (a page in a
/// sheet under another is not), and the app is in the foreground. Otherwise,
/// and when the scanner goes away, the camera is released.
class MrzScannerState extends ConsumerState<MrzScanner>
    with WidgetsBindingObserver {
  bool _canProcess = true;
  bool _isBusy = false;
  bool _showSuccessCheck = false;
  final _confirmation = MrzReadingConfirmation();
  final _glareHint = GlareHint();
  bool _showGlareHint = false;

  late final MrzCameraFeed _feed = ref.read(mrzCameraFeedProvider)();
  bool _routeShown = true;
  bool _tickersOn = true;
  bool _appActive = true;

  /// The camera is wanted now.
  bool get _wanted =>
      mounted && _routeShown && _tickersOn && _appActive && _canProcess;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    afterFrame(_sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Both change when a route is pushed over this one or popped off it,
    // and when the page goes under another one or offstage.
    _routeShown = ModalRoute.of(context)?.isCurrent ?? true;
    _tickersOn = TickerMode.valuesOf(context).enabled;
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _canProcess = false;
    // Releases the camera: without this it stayed on after the flow.
    _feed.stop();
    super.dispose();
  }

  /// Starts or stops the camera to match [_wanted].
  Future<void> _sync() async {
    // Inside integration tests there is no camera to use.
    if (mounted && TestContext.isRunningIntegrationTest(context)) return;
    if (_wanted) {
      if (_feed.running) return;
      _confirmation.reset();
      _glareHint.reset();
      _showGlareHint = false;
      await _feed.start(_processImage);
      if (!_wanted) {
        // Covered (or gone) while starting.
        await _feed.stop();
        return;
      }
      if (mounted) setState(() {});
    } else {
      await _feed.stop();
      if (mounted) setState(() {});
    }
  }

  /// What the camera sees now, as last told.
  MrzLook? _told;

  /// How long after one reading the camera is told to be held steady.
  static const _steadyFor = Duration(seconds: 2);

  /// How long the check stands before the result is passed on.
  static const _successHold = Duration(seconds: 1);

  /// When the lines were last read once, without the second reading yet.
  DateTime? _seen;

  void _tell() {
    final now = DateTime.now();
    final seen = _seen;
    final look = _showSuccessCheck
        ? MrzLook.found
        : seen != null && now.difference(seen) < _steadyFor
        ? MrzLook.steady
        : _showGlareHint
        ? MrzLook.glare
        : MrzLook.looking;
    if (look == _told) return;
    _told = look;
    widget.onLook?.call(look);
  }

  /// The camera's picture, filling the room it gets and cut to it; dark
  /// until it arrives.
  @override
  Widget build(BuildContext context) {
    final preview = _feed.preview();
    if (preview == null) return const SizedBox.expand();
    // The preview reports its size sideways; upright it is the other way.
    final upright = !isWiderThanHigh(context);
    final ratio = upright ? 1 / _feed.aspectRatio : _feed.aspectRatio;
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(width: 1000 * ratio, height: 1000, child: preview),
      ),
    );
  }

  Future<void> _processImage(CameraImage inputImage) async {
    // A frame can still come in after the camera was asked to stop.
    if (!_wanted) return;
    if (_isBusy) return;
    _isBusy = true;

    try {
      final rotation = _feed.imageRotation();
      if (rotation == null) {
        return;
      }

      final ocr = await ref
          .read(ocrProcessorProvider)!
          .processImage(inputImage: inputImage, imageRotation: rotation);
      final lines = ocr.lines;

      final showGlareHint = _glareHint.update(ocr.reflection);
      if (showGlareHint != _showGlareHint && mounted) {
        setState(() => _showGlareHint = showGlareHint);
      }
      if (mounted) _tell();

      final parsed = widget.mrzParser.tryParse(
        lines == null ? null : correctDocumentNumber(lines),
      );
      final result = parsed == null ? null : _confirmation.confirm(parsed);
      if (parsed != null && result == null) _seen = DateTime.now();

      if (result != null && mounted) {
        // show success checkmark for a moment and then call the onSuccess callback
        setState(() {
          _showSuccessCheck = true;
        });
        _tell();
        await Future.delayed(_successHold);
        if (!mounted) return;
        setState(() {
          _showSuccessCheck = false;
        });
        widget.onSuccess(result);
      }
    } finally {
      _isBusy = false;
    }
  }
}

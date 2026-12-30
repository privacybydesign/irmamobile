import "dart:async";
import "dart:math" as math;

import "package:flutter/semantics.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/session.dart";
import "../../../providers/qr_scanner_factory_provider.dart";
import "../../../theme/yivi_motion.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../../util/test_detection.dart";
import "../../../widgets/bars/floating_bar_placement.dart";
import "../../../widgets/layout/entrance.dart";
import "qr_overlay.dart";
import "scan_pill.dart";
import "torch_button.dart";

/// Behind the camera's picture, until it shows.
const _cameraBackground = Color(0xFF15181C);

/// The camera with the scan window and, under the window, what the scanner
/// says in a pill; the torch in the middle of a panel on the sheet itself:
/// under the camera upright (and in a tablet's sheet), in a column at the
/// left sideways ([side]).
class QRScanner extends StatefulWidget {
  final void Function(Pointer) onFound;

  /// Laid out sideways: the torch's column at the left, the camera at the
  /// right.
  final bool side;

  const QRScanner({super.key, required this.onFound, this.side = false});

  @override
  State<StatefulWidget> createState() => QRScannerState();
}

class QRScannerState extends State<QRScanner>
    with SingleTickerProviderStateMixin {
  bool _found = false;
  bool _error = false;
  Timer? _errorTimer;

  final _torch = ScannerTorch();

  /// The brackets' shake after a code that is not a Yivi QR code.
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void dispose() {
    _errorTimer?.cancel();
    _shake.dispose();
    _torch.dispose();
    super.dispose();
  }

  /// How long the error stays after a code that is not a Yivi QR code.
  static const _errorHold = Duration(milliseconds: 2000);

  /// How long the tick shows before the scanned code is handled.
  static const _successDelay = Duration(milliseconds: 500);

  /// The width of the sideways torch column.
  static const sideColumn = 140.0;

  /// The room under the window for the pill: its gap and its height.
  static const pillRoom = 24.0 + 40;

  /// Where the window is in a camera of [size]: at most 264 square, at
  /// least 32 from the edges, and with the pill under it the two in the
  /// middle.
  static Rect windowFor(Size size) {
    final s = [
      264.0,
      size.width - 64,
      size.height - 64 - pillRoom,
    ].reduce(math.min).clamp(120.0, 264.0);
    return Rect.fromLTWH(
      (size.width - s) / 2,
      math.max(16, (size.height - s - pillRoom) / 2),
      s,
      s,
    );
  }

  ScanState get _state => switch ((_found, _error)) {
    (true, _) => ScanState.found,
    (_, true) => ScanState.error,
    _ => ScanState.scanning,
  };

  /// The brackets' sideways offset during the shake: a few swings that die
  /// out.
  double get _shakeOffset {
    final t = _shake.value;
    if (t == 0 || t == 1) return 0;
    return 7 * math.sin(t * 4 * math.pi) * (1 - t);
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final camera = ClipRect(
      child: ColoredBox(
        color: _cameraBackground,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final window = windowFor(constraints.biggest);
            return Stack(
              fit: StackFit.expand,
              children: [
                Consumer(
                  builder: (context, ref, _) => ref
                      .watch(qrScannerFactoryProvider)
                      .build(onCodeFound: _foundQR, torch: _torch),
                ),
                AnimatedBuilder(
                  animation: _shake,
                  builder: (context, _) => CustomPaint(
                    painter: QROverlay(
                      window: window,
                      found: _found,
                      error: _error,
                      shake: _shakeOffset,
                    ),
                  ),
                ),
                Positioned.fromRect(
                  rect: window,
                  child: IgnorePointer(
                    child: _found || _error
                        ? _ResultDisc(success: _found)
                        : const SizedBox.shrink(),
                  ),
                ),
                Positioned(
                  left: YiviSpace.pageSide,
                  right: YiviSpace.pageSide,
                  top: window.bottom + YiviSpace.x24,
                  child: Center(child: ScanPill(state: state)),
                ),
              ],
            );
          },
        ),
      ),
    );
    final bottom = FloatingBarPlacement.buttonBottom(context);
    final torch = TorchButton(torch: _torch);
    if (widget.side) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // No torch, no column: the camera takes the width. The row stays,
          // so the camera is not built again.
          ListenableBuilder(
            listenable: _torch,
            builder: (context, child) => SizedBox(
              width: _torch.available ? sideColumn : 0,
              child: child,
            ),
            child: Padding(
              padding: EdgeInsets.only(bottom: bottom),
              child: Center(child: torch),
            ),
          ),
          Expanded(child: camera),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: camera),
        Padding(
          padding: EdgeInsets.only(top: YiviSpace.x16, bottom: bottom),
          child: Center(child: torch),
        ),
      ],
    );
  }

  Future<void> _foundQR(String qr) async {
    // If we already found a correct QR, cancel the current error message
    _errorTimer?.cancel();

    // Don't continue if this screen has already been 'used'
    if (_found) {
      return;
    }

    // Decode QR and determine if it's valid
    Pointer? pointer;
    try {
      pointer = Pointer.fromString(qr);
    } catch (e) {
      SemanticsService.sendAnnouncement(
        View.of(context),
        context.tr("qr_scanner.error.semantic"),
        TextDirection.ltr,
      );
      // The brackets shake once as the code is rejected, not again while
      // the same code stays in view.
      if (!_error && !motionStill(context)) {
        _shake.forward(from: 0);
      }
      setState(() {
        _error = true;
      });
      _errorTimer = Timer(_errorHold, () {
        if (mounted) {
          setState(() {
            _error = false;
          });
        }
      });
      return;
    }

    // Signal success after a small timeout
    SemanticsService.sendAnnouncement(
      View.of(context),
      context.tr("qr_scanner.success.semantic"),
      TextDirection.ltr,
    );
    setState(() {
      _found = true;
      _error = false;
    });

    Future.delayed(_successDelay, () {
      // Widget might have disposed during the timeout, so check for this first.
      if (mounted) {
        widget.onFound(pointer!);
      }
    });
  }
}

/// The green tick (or red cross) that pops in the middle of the window.
class _ResultDisc extends StatelessWidget {
  final bool success;

  const _ResultDisc({required this.success});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Entrance(
        duration: YiviMotion.standard,
        curve: YiviMotion.overshoot,
        // Grows from 0.4 and pops a little past full size.
        builder: (context, t, child) => Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.scale(scale: 0.4 + 0.6 * t, child: child),
        ),
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: success
                ? YiviPalette.dark.successInk
                : YiviPalette.dark.dangerFill,
          ),
          child: Icon(
            success ? Icons.check_rounded : Icons.close_rounded,
            color: Colors.white,
            size: success ? 44 : 40,
          ),
        ),
      ),
    );
  }
}

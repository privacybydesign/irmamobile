import "package:material_ui/material_ui.dart";
import "package:vcmrtd/vcmrtd.dart";

import "../../../../util/test_detection.dart";
import "document_scan_scene.dart";

/// The picture of the instruction screen, as on the canvas (Document scan
/// animation): the document on a table, seen at an angle, and a phone that
/// comes in over it, frames it, reads the machine readable lines once,
/// succeeds and lifts away (see [DocumentScanScene]). An ID card or
/// residence permit is turned over first, a passport opened.
///
/// One loop per document ([DocumentScanTimeline]). It stands still on the
/// moment the lines have been read when the platform asks for less motion
/// and under integration tests (so `pumpAndSettle` can finish).
class DocumentInstructionIllustration extends StatefulWidget {
  const DocumentInstructionIllustration({
    required this.documentType,
    super.key,
  });

  final DocumentType documentType;

  @override
  State<DocumentInstructionIllustration> createState() =>
      _DocumentInstructionIllustrationState();
}

class _DocumentInstructionIllustrationState
    extends State<DocumentInstructionIllustration>
    with SingleTickerProviderStateMixin {
  late DocumentScanTimeline _timeline = DocumentScanTimeline.of(
    widget.documentType,
  );

  /// The place in the loop, 0 to 1.
  late final _loop = AnimationController(vsync: this);

  /// The same in ms.
  late Animation<double> _ms;

  bool _still = false;

  void _setTimeline() {
    _timeline = DocumentScanTimeline.of(widget.documentType);
    _loop.duration = Duration(milliseconds: _timeline.loop.round());
    _ms = _loop.drive(Tween(begin: 0, end: _timeline.loop));
  }

  /// Runs the loop from its start, or rests on the "read" moment.
  void _run() {
    _loop.stop();
    if (_still) {
      _loop.value = _timeline.readAt / _timeline.loop;
    } else {
      _loop
        ..value = 0
        ..repeat();
    }
  }

  @override
  void initState() {
    super.initState();
    _setTimeline();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = motionStill(context);
    if (still != _still || !(_still || _loop.isAnimating)) {
      _still = still;
      _run();
    }
  }

  @override
  void didUpdateWidget(DocumentInstructionIllustration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (DocumentScanTimeline.of(widget.documentType) != _timeline) {
      _setTimeline();
      _run();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Purely decorative: the screen's image label and texts say the same.
    return ExcludeSemantics(
      child: DocumentScanScene(documentType: widget.documentType, ms: _ms),
    );
  }
}

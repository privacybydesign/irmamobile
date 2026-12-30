part of "document_scan_host.dart";

/// The title and the line under it, centred over the top of the picture;
/// when they change they fade and rise.
class _Words extends StatelessWidget {
  const _Words({
    required this.title,
    required this.body,
    required this.still,
    this.split = false,
    super.key,
  });

  final String title;
  final String body;
  final bool still;

  /// In the start column of a sheet with two columns: left-aligned, the
  /// split heading.
  final bool split;

  /// Room over the title, and between the title and the line, in one
  /// column; the stage's layout reserves them with the two styles' line
  /// heights ([titleLine], [bodyLine]).
  static const double titleTop = 10;
  static const double gap = YiviSpace.x8;
  static const double titleLine = 30;
  static const double bodyLine = 24;

  /// The height of a title of [titleLines] lines and a line of two.
  static double heightOf(TextScaler text, {required int titleLines}) =>
      titleTop +
      titleLines * text.scale(titleLine) +
      gap +
      2 * text.scale(bodyLine);

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final words = Column(
      key: ValueKey((title, body)),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title.isNotEmpty)
          Padding(
            padding: split
                ? EdgeInsets.zero
                : const EdgeInsets.fromLTRB(26, titleTop, 26, 0),
            child: Text(
              title,
              textAlign: split ? TextAlign.start : TextAlign.center,
              style: split
                  ? documentSplitHeadingStyle(palette)
                  : palette.titleStep,
            ),
          ),
        if (body.isNotEmpty)
          Padding(
            padding: split
                ? const EdgeInsets.only(top: gap)
                : const EdgeInsets.fromLTRB(30, gap, 30, 0),
            child: Text(
              body,
              textAlign: split ? TextAlign.start : TextAlign.center,
              style: split ? documentSplitBodyStyle(palette) : palette.lead,
            ),
          ),
      ],
    );
    return Semantics(
      liveRegion: true,
      header: true,
      container: true,
      child: AnimatedSwitcher(
        duration: still ? Duration.zero : _ScanTimes.words,
        // One after the other: the old words fade and drop away in the
        // first half, the new ones rise in the second.
        switchInCurve: const Interval(0.5, 1, curve: Curves.easeOut),
        switchOutCurve: const Interval(0.5, 1, curve: Curves.easeIn),
        layoutBuilder: (current, previous) => Stack(
          alignment: split ? Alignment.topLeft : Alignment.topCenter,
          children: [...previous, ?current],
        ),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: AnimatedBuilder(
            animation: animation,
            child: child,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, 7 * (1 - animation.value)),
              child: child,
            ),
          ),
        ),
        child: words,
      ),
    );
  }
}

/// The word on the drawn passport's cover: its name in the app's language,
/// in capitals (PASSPORT, PASPOORT, REISEPASS, PASSEPORT).
String _coverWord(BuildContext context) =>
    context.tr(DocumentType.passport.nameKey).toUpperCase();

/// A small reminder under the ring when the read stalls: the device with
/// the document behind it, small and quiet, and one line. It fades in and
/// out without moving the ring.
class _Reminder extends StatelessWidget {
  const _Reminder({
    required this.shown,
    required this.still,
    required this.type,
    required this.device,
    required this.text,
  });

  final bool shown;
  final bool still;
  final DocumentType type;
  final StageDevice device;
  final String text;

  /// About a third of the stage: drawn at a stage's size, scaled down.
  static const _picture = Size(120, 100);
  static const _drawn = Size(372, 310);

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    const k = StageScene.unitsPerPoint;
    final scene = StageScene(
      type: type,
      device: device,
      start: ChipStart.atOnce,
      size: Size(_drawn.width * k, _drawn.height * k),
      safe: EdgeInsets.zero,
    );
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: shown ? 1 : 0,
        duration: still ? Duration.zero : YiviMotion.standard,
        child: Semantics(
          liveRegion: shown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: YiviSpace.x8,
            children: [
              SizedBox.fromSize(
                size: _picture,
                child: ClipRect(
                  child: FittedBox(
                    child: SizedBox.fromSize(
                      size: _drawn,
                      child: DocumentStage(
                        scene: scene,
                        // From the side, so the document shows behind
                        // the device (a tablet hides it from the front).
                        pose: () => scene.chipAt(ChipTimes.there),
                        look: StageLook.of(
                          palette,
                          startLabel: "",
                          sheetTitle: "",
                          sheetCancel: "",
                          coverWord: _coverWord(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                shown ? text : "",
                textAlign: TextAlign.center,
                style: palette.paragraphLoose,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

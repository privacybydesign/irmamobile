part of "yivi_pin_screen.dart";

/// A "back" ease-out with a bigger overshoot than [Curves.easeOutBack] (~10%):
/// the filled dot jumps ~58% past its size before settling, so the fill reads
/// as a pop. `s` is the overshoot strength.
class _DotPopCurve extends Curve {
  const _DotPopCurve();

  @override
  double transformInternal(double t) {
    const s = 5.5;
    final u = t - 1.0;
    return u * u * ((s + 1) * u + s) + 1.0;
  }
}

const _dotPop = _DotPopCurve();

/// The short PIN's rings and dots, and the gap between them; smaller from
/// six slots on. The chosen PIN's grey row while it is entered again
/// matches them.
const _dotSize = 16.0, _smallDotSize = 10.0;
const _dotGap = 16.0, _smallDotGap = 7.0;

/// The long PIN's dots, without rings.
const _longDotSize = 6.0;

const _dotPopDuration = Duration(milliseconds: 420);

/// A single PIN dot. Pops in with [_dotPop]'s overshoot when [filled] turns
/// true and shrinks cleanly back out when it turns false (digit removed).
/// Controller-driven so the two directions can use different curves and
/// durations — `TweenAnimationBuilder` only allows one. A dot that mounts
/// already filled (a freshly typed long-PIN digit) pops in on mount; a long-PIN
/// dot is simply unmounted on backspace, so only the short PIN (fixed slots)
/// plays the shrink.
class _PinDot extends StatefulWidget {
  final bool filled;
  final Widget child;

  const _PinDot({required this.filled, required this.child});

  @override
  State<_PinDot> createState() => _PinDotState();
}

class _PinDotState extends State<_PinDot> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _dotPopDuration, // pop in
    reverseDuration: YiviMotion.quick, // shrink out
  );

  late final Animation<double> _scale = CurvedAnimation(
    parent: _controller,
    curve: _dotPop,
    reverseCurve: Curves.easeIn,
  );

  @override
  void initState() {
    super.initState();
    if (widget.filled) _controller.forward();
  }

  @override
  void didUpdateWidget(_PinDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.filled != oldWidget.filled) {
      widget.filled ? _controller.forward() : _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _scale, child: widget.child);
}

class _PinIndicator extends StatelessWidget {
  final int maxPinSize;
  final ValueNotifier<bool> pinVisibilityValue;
  final EnterPinState pinState;

  /// The rings' colour: the text colour, or red after a wrong PIN.
  final Color? ring;

  /// The rings and the dots in another colour: green once the PIN entered
  /// again matches. Null: the text colour.
  final Color? ink;

  /// A fixed number of slots, each with its ring, as for the short PIN: the
  /// chosen PIN's length while it is entered again. Null: the short PIN's
  /// five, or the long PIN's dots as they come.
  final int? slots;

  const _PinIndicator({
    required this.maxPinSize,
    required this.pinVisibilityValue,
    required this.pinState,
    this.ring,
    this.ink,
    this.slots,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: pinVisibilityValue,
      builder: (context, visibility, _) =>
          _togglePinIndicators(context, visibility),
    );
  }

  Widget _togglePinIndicators(BuildContext context, bool isPinVisible) {
    // Black (white in dark mode), like the keypad's digits.
    final palette = YiviPalette.of(context);

    final textColor = isPinVisible ? palette.heading : Colors.transparent;

    // Fixed slots, each with a ring: the short PIN's five, or as many as the
    // chosen PIN while it is entered again (smaller from six on, to fit).
    final fixedSlots = slots != null || maxPinSize == shortPinSize;
    final slotCount = slots ?? shortPinSize;
    final small = slotCount > shortPinSize;
    final pinSize = pinState.pin.length;

    // Long PIN shrinks as it fills, so a full 16-digit PIN lands at 12px while
    // shorter entries stay ~20px. Short PIN is a fixed 24px.
    final fontSize = fixedSlots
        ? (small ? 16.0 : 24.0)
        : 20 - (pinSize - 1).clamp(0, longPinSize - 1) / (longPinSize - 1) * 8;
    final style = palette
        .body(fontSize, weight: FontWeight.w700)
        .copyWith(height: 30 / 24, color: textColor);
    // Each digit's box tracks the glyph size so the row fits without clipping.
    final boxWidth = fixedSlots ? (small ? 10.0 : 14.0) : fontSize * 0.8;

    // The design's 16 pt rings for the short PIN, small dots for the long.
    final double scaledEdgeSize = fixedSlots
        ? (small ? _smallDotSize : _dotSize)
        : _longDotSize;

    final circleFilledDecoration = BoxDecoration(
      color: isPinVisible ? Colors.transparent : ink ?? palette.text,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.transparent, width: 2.0),
    );

    final circleOutlinedDecoration = BoxDecoration(
      color: Colors.transparent,
      shape: BoxShape.circle,
      border: Border.all(color: ring ?? ink ?? palette.text, width: 2.0),
    );

    // An empty long PIN: nothing (fixed slots show their rings from the
    // start). The field it sits in has a fixed height.
    if (pinSize == 0 && !fixedSlots) {
      return const SizedBox.shrink();
    }

    final constraints = BoxConstraints.tightFor(
      width: scaledEdgeSize,
      height: scaledEdgeSize,
    );

    final joinedPin = pinState.pin.join();

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      // 16 between the short PIN's rings, as in the design.
      spacing: fixedSlots ? (small ? _smallDotGap : _dotGap) : 0,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: List.generate(
        fixedSlots ? slotCount : pinSize,
        (i) => Stack(
          key: ValueKey("pin_dot_$i"),
          alignment: Alignment.center,
          children: [
            // SizedBox ensures that all the relevant
            // glyphs have a uniform size, that prevents realignment
            SizedBox(
              width: boxWidth,
              height: fixedSlots ? _shortDotSlot : 30,
              child: Text(
                '${i < pinSize ? pinState.pin.elementAt(i) : ''}',
                style: i >= pinSize
                    ? style.copyWith(color: Colors.transparent)
                    : style,
              ),
            ),
            // Short PIN: a static ring sits under every slot; the solid
            // dot grows in over it (and shrinks back out on backspace).
            // Long PIN: no ring, and each dot just pops in on its own
            // mount — backspace unmounts it, so no exit animation there.
            // Skip the empty-slot ring under a revealed digit — otherwise
            // the ring overlaps the number and it's hard to read.
            if (fixedSlots && !(isPinVisible && i < pinSize))
              Container(
                constraints: constraints,
                decoration: circleOutlinedDecoration,
              ),
            if (fixedSlots || i < pinSize)
              _PinDot(
                filled: i < pinSize,
                child: Container(
                  constraints: constraints,
                  decoration: circleFilledDecoration,
                ),
              ),
          ],
        ),
        growable: false,
      ),
    );

    return Semantics(
      // container: the entry state has to be a node of its own. Without it this
      // annotation has no node boundary and folds into whatever ancestor node
      // exists, which fused it with the screen's instruction heading and left
      // the digits-entered label unreachable on its own.
      container: true,
      label: joinedPin.isEmpty
          ? context.tr("pin_accessibility.empty_pin_input")
          : isPinVisible
          ? joinedPin
          : context.plural(
              "pin_accessibility.digits_entered",
              pinState.pin.length,
            ),
      child: ExcludeSemantics(
        // Long PIN can hold up to 16 entries: scale the row down to fit the
        // field width instead of overflowing. Short PIN's five rings always
        // fit, so it isn't fitted.
        child: fixedSlots ? row : FittedBox(fit: BoxFit.scaleDown, child: row),
      ),
    );
  }
}

/// The chosen PIN while it is entered again: grey dots, never its digits.
class _ChosenPinRow extends StatelessWidget {
  final int length;
  final bool long;

  const _ChosenPinRow({required this.length, required this.long});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final size = long ? _smallDotSize : _dotSize;
    return Row(
      key: const Key("pin_chosen_row"),
      mainAxisSize: MainAxisSize.min,
      spacing: long ? _smallDotGap : _dotGap,
      children: [
        for (var i = 0; i < length; i++)
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: palette.faint,
              shape: BoxShape.circle,
            ),
          ),
      ],
    );
  }
}

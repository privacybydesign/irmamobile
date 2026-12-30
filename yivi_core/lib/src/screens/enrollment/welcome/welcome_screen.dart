import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_space.dart";
import "../../../util/i18n.dart";
import "../../../util/test_detection.dart";
import "../../../widgets/surfaces/inset_group.dart";
import "../widgets/enrollment_actions.dart";
import "../widgets/enrollment_layout.dart";
import "../widgets/enrollment_page.dart";
import "../widgets/enrollment_point_row.dart";
import "welcome_card_fan.dart";

/// The first page of the enrollment: what Yivi is, and Get started. The
/// terms come next, as the first step.
///
/// Get started first flies the cards up and out of view while the rest
/// fades, and only then goes on. When the terms go again (back, or a back
/// swipe), the cards fly back in.
class WelcomeScreen extends StatefulWidget {
  final VoidCallback onContinue;

  const WelcomeScreen({super.key, required this.onContinue});

  /// Its button, Get started.
  static EnrollmentStepActions actions(
    BuildContext context, {
    required VoidCallback onStart,
  }) => EnrollmentStepActions(
    primary: context.tr("enrollment.welcome.start"),
    primaryKey: const Key("enrollment_next_button"),
    onPrimary: onStart,
  );

  @override
  State<WelcomeScreen> createState() => WelcomeScreenState();
}

/// Public for the enrollment's button layer, which starts it ([start]).
class WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  /// 0: the cards in their fan; 1: flown out.
  late final _flight = AnimationController(vsync: this);

  static const _out = Duration(milliseconds: 560);
  static const _in = Duration(milliseconds: 600);

  Animation<double>? _covered;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The terms over this page: their pop (or a back swipe) brings the cards
    // back; a swipe let go before the end sends them off again.
    final covered = ModalRoute.of(context)?.secondaryAnimation;
    if (covered != _covered) {
      _covered?.removeStatusListener(_coverChanged);
      _covered = covered?..addStatusListener(_coverChanged);
    }
  }

  void _coverChanged(AnimationStatus status) {
    if (status == AnimationStatus.reverse && _flight.value > 0) {
      _flight.animateBack(0, duration: _in, curve: _inCurve);
    } else if (status == AnimationStatus.forward && _flight.value < 1) {
      _flyOut();
    }
  }

  @override
  void dispose() {
    _covered?.removeStatusListener(_coverChanged);
    _flight.dispose();
    super.dispose();
  }

  /// The cards flying out, gathering speed; back in, settling.
  static const _outCurve = Cubic(.5, 0, .8, .4);
  static const _inCurve = Cubic(.2, .6, .5, 1);

  TickerFuture _flyOut() =>
      _flight.animateTo(1, duration: _out, curve: _outCurve);

  /// Get started: the cards fly out first, then on to the terms.
  Future<void> start() async {
    if (_flight.isAnimating) return;
    if (!motionStill(context)) {
      await _flyOut();
    }
    if (mounted) widget.onContinue();
  }

  static const _values = [
    (
      Icons.person_rounded,
      "enrollment.welcome.value_1_title",
      "enrollment.welcome.value_1_text",
    ),
    (
      Icons.check_rounded,
      "enrollment.welcome.value_2_title",
      "enrollment.welcome.value_2_text",
    ),
    (
      Icons.lock_rounded,
      "enrollment.welcome.value_3_title",
      "enrollment.welcome.value_3_text",
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final layout = EnrollmentLayout.of(context);
    // A phone held sideways: the values scroll, the button stays at the
    // bottom of the column.
    final scrollValues = layout == EnrollmentLayout.phoneSideways;

    // On a tablet a quarter larger upright and a fifth sideways, smaller
    // when the column is too narrow for it.
    final cardWidth = switch (layout) {
      EnrollmentLayout.uprightPhone => 240.0,
      EnrollmentLayout.uprightTablet => 375.0,
      EnrollmentLayout.phoneSideways => 180.0,
      EnrollmentLayout.tabletSideways => 360.0,
    };
    final gap = layout.tablet ? enrollmentTabletGap : null;
    final about = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // A little higher above the title: more room under the fan.
        Transform.translate(
          offset: const Offset(0, -32),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: WelcomeCardFan(width: cardWidth, flight: _flight),
          ),
        ),
        SizedBox(height: gap ?? YiviSpace.x16),
        _fades(
          const EnrollmentTitle(
            "enrollment.welcome.title",
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );

    final values = _fades(
      InsetGroup(
        dividerIndent: EnrollmentPointRow.dividerIndent,
        children: [
          for (final (icon, title, text) in _values)
            EnrollmentPointRow(icon: icon, titleKey: title, textKey: text),
        ],
      ),
    );

    // Upright on a phone the button is the enrollment's (it turns into the
    // next step's) and this keeps its room; else this page's own, fading
    // with the rest.
    final startButton = _fades(
      EnrollmentStepButtons(
        actions: WelcomeScreen.actions(context, onStart: start),
      ),
    );

    final action = scrollValues
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(
                    top: YiviSpace.x16,
                    bottom: YiviSpace.x12,
                  ),
                  child: values,
                ),
              ),
              startButton,
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              values,
              SizedBox(height: gap ?? YiviSpace.x24),
              startButton,
            ],
          );

    return EnrollmentPage(about: about, action: action, fillAction: true);
  }

  /// [child] fades out (and a little down) as the cards fly out, and back.
  Widget _fades(Widget child) => AnimatedBuilder(
    animation: _flight,
    builder: (context, child) {
      final gone = (_flight.value * 1.6).clamp(0.0, 1.0);
      return Opacity(
        opacity: 1 - gone,
        child: Transform.translate(offset: Offset(0, 16 * gone), child: child),
      );
    },
    child: child,
  );
}

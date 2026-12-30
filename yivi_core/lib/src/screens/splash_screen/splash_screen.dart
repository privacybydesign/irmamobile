import "package:flutter_svg/svg.dart";
import "package:material_ui/material_ui.dart";

import "../../theme/yivi_motion.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/i18n.dart";
import "../../util/test_detection.dart";
import "../../widgets/feedback/spinner.dart";

/// The Yivi logo on the plain background, growing in, with the slogan at the
/// bottom, in the dark theme in the colours of the dark app icon, and a
/// spinner under the logo.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final still = motionStill(context);

    final logo = SvgPicture.asset(
      YiviPalette.of(context).logoAsset,
      width: 168,
      semanticsLabel: context.tr("accessibility.yivi_logo"),
    );

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  still
                      ? logo
                      : TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: 1),
                          duration: const Duration(milliseconds: 900),
                          curve: YiviMotion.ease,
                          child: logo,
                          builder: (context, t, child) => Opacity(
                            opacity: (t * 1.6).clamp(0.0, 1.0),
                            child: Transform.scale(
                              scale: 0.86 + 0.14 * t,
                              child: child,
                            ),
                          ),
                        ),
                  Padding(
                    padding: const EdgeInsets.only(top: YiviSpace.x48),
                    child: Spinner(),
                  ),
                ],
              ),
            ),
            Positioned(
              left: YiviSpace.x24,
              right: YiviSpace.x24,
              bottom: YiviSpace.x48,
              child: Text(
                context.tr("more_tab.slogan"),
                textAlign: TextAlign.center,
                style: palette.paragraphSmallSnug.copyWith(
                  color: palette.secondaryText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

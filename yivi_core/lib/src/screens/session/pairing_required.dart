import "package:material_ui/material_ui.dart";

import "../../models/credential.dart";
import "../../theme/yivi_corners.dart";
import "../../theme/yivi_edges.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/i18n.dart";
import "../../util/pushed_routes.dart";
import "../../widgets/surfaces/icon_square.dart";
import "layout/session_scaffold.dart";
import "requestor/requestor_card.dart";
import "requestor/requestor_trust_page.dart";

/// The pairing code to type on the website: who asks for it (or a shield
/// when that is not known), what to do, the code in four large boxes, and
/// a spinner while the website has not confirmed it.
class PairingRequired extends StatefulWidget {
  final String pairingCode;
  final TrustedParty? requestor;
  final Function() onDismiss;

  const PairingRequired({
    super.key,
    required this.pairingCode,
    this.requestor,
    required this.onDismiss,
  });

  @override
  State<PairingRequired> createState() => _PairingRequiredState();
}

class _PairingRequiredState extends State<PairingRequired> {
  /// The requestor's page, while it is open: it goes with this screen.
  final _routes = PushedRoutes();

  @override
  void dispose() {
    _routes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final requestor = widget.requestor;
    final pairingCode = widget.pairingCode;
    final onDismiss = widget.onDismiss;
    // A requestor without a name is not known: the shield, not an empty
    // card that says it is unchecked.
    final who = (requestor?.name.trim().isNotEmpty ?? false) ? requestor : null;
    final instruction = who == null
        ? context.tr("session.pairing.instruction")
        : context.tr("session.pairing.explanation", {"requestor": who.name});
    final edge = YiviEdges.block(context);

    return SessionScaffold(
      appBarTitle: "session.pairing.title",
      onDismiss: onDismiss,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            YiviSpace.x32,
            YiviSpace.x24,
            YiviSpace.x32,
            YiviSpace.x32,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (who != null)
                // Who asks, as on the share screen; the card opens their page.
                RequestorCard(
                  requestor: who,
                  logoHeroTag: requestorLogoHeroTag(who),
                  onInfo: () => pushRequestorTrustPage(
                    context: context,
                    requestor: who,
                    onDontShare: onDismiss,
                    logoHeroTag: requestorLogoHeroTag(who),
                    routes: _routes,
                  ),
                )
              else
                ExcludeSemantics(
                  child: IconSquare(
                    icon: Icons.verified_user_rounded,
                    fill: palette.surface,
                    ink: palette.link,
                    size: 96,
                    iconSize: 48,
                    radius: YiviCorners.iconTile,
                    side: edge,
                  ),
                ),
              const SizedBox(height: YiviSpace.x24),
              if (who != null) ...[
                Semantics(
                  header: true,
                  child: Text(
                    context.tr("session.pairing.heading"),
                    key: const Key("pairing_heading"),
                    textAlign: TextAlign.center,
                    style: palette.titleStep.copyWith(color: palette.text),
                  ),
                ),
                const SizedBox(height: YiviSpace.x12),
              ],
              Text(
                instruction,
                textAlign: TextAlign.center,
                style: palette
                    .body(who == null ? 16 : 15)
                    .copyWith(
                      height: who == null ? 24 / 16 : 22 / 15,
                      color: who == null ? null : palette.heading,
                    ),
              ),
              const SizedBox(height: YiviSpace.x32),
              // Read out as one code, character by character.
              Semantics(
                label: pairingCode.split("").join(" "),
                excludeSemantics: true,
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final (i, char) in pairingCode.split("").indexed)
                      Container(
                        key: Key("pairing_code_box_$i"),
                        width: 60,
                        height: 76,
                        alignment: Alignment.center,
                        decoration: ShapeDecoration(
                          color: palette.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: YiviCorners.cardRadius,
                            side: edge,
                          ),
                        ),
                        child: Text(
                          char,
                          style: palette
                              .display(34, weight: FontWeight.w700)
                              .copyWith(color: palette.heading),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

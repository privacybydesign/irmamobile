import "package:material_ui/material_ui.dart";

import "../../models/credential.dart";
import "../../models/credential_store.dart";
import "../../theme/yivi_palette.dart";
import "../surfaces/corner_badge.dart";
import "card_art/credential_card_art.dart";

/// The card of [descriptor] as an example, drawn from the type alone: no
/// values, no instances. What the user gets when they add it. With
/// [withFields] it has the type's attributes (still without values), so a
/// card template can show their labels and slots.
Credential _exampleCredentialOf(
  CredentialDescriptor descriptor, {
  bool withFields = false,
}) => Credential(
  credentialId: descriptor.credentialId,
  hash: descriptor.credentialId,
  name: descriptor.name,
  issuer: descriptor.issuer,
  image: descriptor.image,
  credentialInstanceIds: const {},
  batchInstanceCountsRemaining: const {},
  attributes: withFields ? descriptor.attributes : const [],
  revoked: false,
  revocationSupported: false,
  issueUrl: descriptor.issueURL,
);

/// A credential type as a small card: [CredentialTypeCard] (its own card
/// art with a dashed slot where each value will be), in place of the round
/// logo. [owned] puts a green check on its corner (the user has one
/// already). Excluded from semantics: the row around it says what it is.
class CredentialTypeThumbnail extends StatelessWidget {
  final CredentialDescriptor descriptor;

  /// The width it has unless given.
  static const double defaultWidth = 56;

  final double width;
  final bool owned;
  final bool greyedOut;

  const CredentialTypeThumbnail({
    super.key,
    required this.descriptor,
    this.width = defaultWidth,
    this.owned = false,
    this.greyedOut = false,
  });

  /// The height of a card [width] wide.
  static double heightOf(double width) =>
      width * CredentialCardArt.designHeight / CredentialCardArt.designWidth;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final height = heightOf(width);
    final check = height * 0.56;
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            CredentialTypeCard(
              descriptor: descriptor,
              width: width,
              greyedOut: greyedOut,
            ),
            if (owned)
              Positioned(
                key: Key("${descriptor.credentialId}_owned_check"),
                right: -check * 0.3,
                top: -check * 0.3,
                child: CornerBadge(
                  icon: Icons.check_rounded,
                  fill: palette.successInk,
                  size: check,
                  iconSize: check * 0.6,
                  ink: palette.surface,
                  ring: palette.surface,
                  ringWidth: 2,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A credential type as a full-size card, as it will be in the app once
/// added: its own card art with every field's label and, where its value
/// will be, an empty dashed slot ([CredentialCardArt.placeholders]). Every
/// card that has no values yet is drawn this way: the hero of the details
/// of a card to add, and small as [CredentialTypeThumbnail]. Excluded from
/// semantics: the page names the card and lists its fields.
class CredentialTypeCard extends StatelessWidget {
  final CredentialDescriptor descriptor;
  final double width;
  final bool greyedOut;

  const CredentialTypeCard({
    super.key,
    required this.descriptor,
    required this.width,
    this.greyedOut = false,
  });

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CredentialCardArt(
      credential: _exampleCredentialOf(descriptor, withFields: true),
      width: width,
      greyedOut: greyedOut,
      placeholders: true,
    ),
  );
}

import "package:collection/collection.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart" hide Notification;

import "../../../models/credential.dart";
import "../../../models/notification.dart";
import "../../../providers/wallet_cards_provider.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_tone.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/date_formatter.dart";
import "../../../util/i18n.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/surfaces/avatar.dart";
import "../../../widgets/surfaces/base64_image.dart";
import "../../../widgets/surfaces/corner_badge.dart";
import "../../../widgets/surfaces/party_list_row.dart";
import "../../../widgets/surfaces/party_row.dart";
import "../../activity/widgets/activity_card.dart" show activityRowTimestamp;
import "../../data/card_transition/card_slots.dart";

/// One notification as a row of the Notifications tab, as a row of the
/// Activity tab: the card's picture with the kind on its corner (a small
/// badge, the row's one colour), the card's name with when it happened
/// beside it, and one grey line that says what is going on. Rows sit edge
/// to edge on a white band, a divider between them; pressed, a row turns
/// grey.
class NotificationCard extends ConsumerWidget {
  final Notification notification;

  /// Called with the context of the card picture, so the detail view can
  /// open from it.
  final void Function(BuildContext pictureContext) onTap;

  /// Whether the detail pane shows this notification's card: the row is
  /// tinted.
  final bool selected;

  /// A divider under the row, from the text to the edge: all but the last
  /// row of a band.
  final bool divider;

  const NotificationCard({
    super.key,
    required this.notification,
    required this.onTap,
    this.selected = false,
    this.divider = false,
  });

  /// The card's picture at the start of the row.
  static const double pictureWidth = 64;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = YiviPalette.of(context);
    final card = ref
        .watch(walletCardsProvider)
        .firstWhereOrNull((c) => c.hash == notification.credentialHash);
    final time = activityRowTimestamp(context, notification.timestamp);
    final line = _line(context, card);
    final (icon, tone) = notification.kind.look;
    final (badgeFill, badgeInk) = palette.troubleBadge(tone);

    final Widget picture;
    if (card != null) {
      final greyed = notification.kind != NotificationKind.expiringSoon;
      picture = CardSlot(
        hash: card.hash,
        view: CardSlotView.notifications,
        // An expired card is shown washed out; opened, the card flies as it
        // is in the wallet (the grey goes at take-off).
        child: CardSlotPicture(
          child: CredentialCardArt(
            credential: card,
            width: pictureWidth,
            greyedOut: greyed,
          ),
        ),
      );
    } else {
      // The card is gone: its issuer's logo stands where it would.
      picture = SizedBox(
        width: pictureWidth,
        child: Center(
          child: Avatar(
            size: PartyRow.logoSize,
            initials: "i",
            logoImage: notification.logoImage == null
                ? null
                : Base64Image(
                    base64: notification.logoImage!.base64,
                    mimeType: notification.logoImage!.mimeType,
                    fit: BoxFit.cover,
                  ),
          ),
        ),
      );
    }
    final badgeInset = card == null
        ? (pictureWidth - PartyRow.logoSize) / 2 - 6
        : -6.0;

    final spoken = [
      notification.credentialName,
      line,
      time,
    ].where((s) => s.isNotEmpty).join(", ");
    return Material(
      color: selected ? palette.pickedFill : palette.surface,
      child: Builder(
        builder: (pictureContext) => Semantics(
          container: true,
          button: true,
          selected: selected,
          label: spoken,
          excludeSemantics: true,
          onTap: () => onTap(pictureContext),
          child: PartyListRow(
            onTap: () => onTap(pictureContext),
            // Not in a tablet's list column, held beside the card.
            chevron: !isTabletWindow(context),
            divider: divider,
            time: time,
            lead: Stack(
              clipBehavior: Clip.none,
              children: [
                picture,
                PositionedDirectional(
                  end: badgeInset,
                  bottom: -6,
                  child: CornerBadge(
                    icon: icon,
                    fill: badgeFill,
                    ink: badgeInk,
                    size: 20,
                    iconSize: 12,
                    ring: palette.surface,
                    ringWidth: 2,
                  ),
                ),
              ],
            ),
            leadWidth: pictureWidth,
            title: notification.credentialName,
            second: Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PartyRow.secondStyle(palette),
            ),
          ),
        ),
      ),
    );
  }

  /// What is going on with the card, in one line: "Expires in 3 days",
  /// "Expired on 14 December", "Revoked by …". Without a date to go by
  /// (the card is gone and it had not expired yet) the kind's own words.
  String _line(BuildContext context, Credential? card) {
    final expiry =
        card?.expiresAt ??
        // The moment a card expired is when its notification happened.
        (notification.kind == NotificationKind.expired
            ? notification.timestamp
            : null);
    switch (notification.kind) {
      case NotificationKind.revoked:
        return context.tr("notifications.row.revoked_by", {
          "issuerName": notification.issuerName,
        });
      case NotificationKind.expired:
        if (expiry == null) break;
        return context.tr("notifications.row.expired_on", {
          "date": printableDayMonth(expiry, context.lang),
        });
      case NotificationKind.expiringSoon:
        if (expiry == null) break;
        final now = DateTime.now();
        final days = DateTime(
          expiry.year,
          expiry.month,
          expiry.day,
        ).difference(DateTime(now.year, now.month, now.day)).inDays;
        if (days < 0) break;
        return days == 0
            ? context.tr("notifications.row.expires_today")
            : context.plural("notifications.row.expires_in", days);
    }
    return context.tr(notification.titleKey, {
      "credentialName": notification.credentialName,
    });
  }
}

/// The icon and tone of each kind of notification: on its row and in the
/// picture of the empty Notifications tab.
extension NotificationLook on NotificationKind {
  (IconData, YiviTone) get look => switch (this) {
    NotificationKind.expiringSoon => (Icons.schedule, YiviTone.warning),
    NotificationKind.expired => (Icons.priority_high_rounded, YiviTone.danger),
    NotificationKind.revoked => (Icons.block, YiviTone.danger),
  };
}

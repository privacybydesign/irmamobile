import "package:material_ui/material_ui.dart";

import "../../../util/i18n.dart";
import "../../home/widgets/empty_pictures.dart";
import "../../home/widgets/empty_tab.dart";

/// The Notifications tab before there is anything in it, without the
/// tab's title, as the empty Data and Activity tabs: a card with a bell,
/// "No notifications", and what they are about.
class NoNotifications extends StatelessWidget {
  const NoNotifications({super.key});

  @override
  Widget build(BuildContext context) => EmptyTabWords(
    key: const Key("notifications_empty"),
    picture: EmptyPictureKind.notifications,
    title: context.tr("notifications.empty"),
    text: context.tr("notifications.empty_text"),
  );
}

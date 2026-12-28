import "package:flutter/semantics.dart";
import "package:flutter/widgets.dart";

/// Says [text] to someone using a screen reader, for a change they cannot
/// see and that no control they are on tells them about (a result count, a
/// warning that came, something that was sent). Nothing happens without a
/// screen reader.
void announce(BuildContext context, String text) {
  if (text.isEmpty) return;
  final view = View.maybeOf(context);
  if (view == null) return;
  SemanticsService.sendAnnouncement(
    view,
    text,
    Directionality.maybeOf(context) ?? TextDirection.ltr,
  );
}

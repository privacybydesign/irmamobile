import "dart:async";

import "package:flutter/widgets.dart";

import "../../util/announce.dart";

/// Says [text] to a screen reader when it changes: how many results a search
/// has, that it found nothing. Not when it is first built, and not while the
/// text keeps changing (per letter typed): only once it has stood for a
/// moment. Takes no room.
class Announced extends StatefulWidget {
  /// What to say; null: nothing (no search going on).
  final String? text;

  const Announced({super.key, required this.text});

  @override
  State<Announced> createState() => _AnnouncedState();
}

class _AnnouncedState extends State<Announced> {
  static const _settle = Duration(milliseconds: 700);

  Timer? _timer;

  @override
  void didUpdateWidget(Announced old) {
    super.didUpdateWidget(old);
    final text = widget.text;
    if (text == old.text) return;
    _timer?.cancel();
    _timer = text == null
        ? null
        : Timer(_settle, () {
            if (mounted) announce(context, text);
          });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

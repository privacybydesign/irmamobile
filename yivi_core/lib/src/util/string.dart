extension StringFormattingExtension on String {
  String replaceBreakingHyphens() {
    const breakingHyphen = "-";
    const nonBreakingHyphen = "\u2011";

    return replaceAll(breakingHyphen, nonBreakingHyphen);
  }

  /// A host name as people say it: without "www.".
  String withoutWww() => startsWith("www.") ? substring(4) : this;
}

/// The host of [url] as people say it (without "www."), also for a URL
/// without a scheme; null when there is none.
String? hostOfUrl(String? url) {
  if (url == null || url.isEmpty) return null;
  final uri = Uri.tryParse(url.contains("://") ? url : "https://$url");
  final host = uri?.host ?? "";
  if (host.isEmpty) return null;
  return host.withoutWww();
}

/// [text] with its first letter as a capital ("Twee mogelijkheden").
String capitalised(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

/// The order of [a] and [b] in a list, whatever their case; 0 when only the
/// case differs.
int compareIgnoringCase(String a, String b) =>
    a.toLowerCase().compareTo(b.toLowerCase());

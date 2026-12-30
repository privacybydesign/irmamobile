import "package:intl/intl.dart";

String printableDate(DateTime date, String lang) {
  return DateFormat.yMMMMd(lang).format(date);
}

/// The day and month, with the year only when it is not this year
/// ("December 18", "January 3, 2028").
String printableDayMonth(DateTime date, String lang, {DateTime? now}) {
  final year = (now ?? DateTime.now()).year;
  return date.year == year
      ? DateFormat.MMMMd(lang).format(date)
      : printableDate(date, lang);
}

/// Whether [a] and [b] fall on the same calendar day, local time.
bool isSameDay(DateTime a, DateTime b) {
  final x = a.toLocal(), y = b.toLocal();
  return x.year == y.year && x.month == y.month && x.day == y.day;
}

/// Whether [date] falls on today's calendar day, local time.
bool isToday(DateTime date, {DateTime? now}) =>
    isSameDay(date, now ?? DateTime.now());

/// The moment [seconds] after the epoch (irmago's timestamps), local time.
DateTime fromEpochSeconds(int seconds) =>
    DateTime.fromMillisecondsSinceEpoch(seconds * 1000);

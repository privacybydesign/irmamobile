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
      : DateFormat.yMMMMd(lang).format(date);
}

/// Whether [date] falls on today's calendar day, local time.
bool isToday(DateTime date, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final d = date.toLocal();
  return d.year == n.year && d.month == n.month && d.day == n.day;
}

import 'package:intl/intl.dart';

/// The ways the apps write a date or a time: day first, the month as a word,
/// no comma after the weekday.
abstract final class AppTimeFormatters {
  static final DateFormat _month = DateFormat('MMM');
  static final DateFormat _monthLong = DateFormat('MMMM');
  static final DateFormat _weekdayShort = DateFormat('E');
  static final DateFormat _weekdayLong = DateFormat('EEEE');
  static final DateFormat _weekdayDayMonth = DateFormat('EEE d MMM');
  static final DateFormat _longDate = DateFormat('EEEE d MMM');
  static final DateFormat _monthDay = DateFormat('d MMM');
  static final DateFormat _monthDayLong = DateFormat('d MMMM');
  static final DateFormat _monthDayTime = DateFormat('d MMM, h:mm a');
  static final DateFormat _monthDayYear = DateFormat('d MMM y');
  static final DateFormat _timeOfDay = DateFormat('h:mm a');
  static final DateFormat _clock = DateFormat('h:mm');
  static final DateFormat _hour = DateFormat('h a');
  static final DateFormat _dateTime = DateFormat('d MMM yyyy · h:mm a');

  static String shortMonth(DateTime dateTime) => _month.format(dateTime);

  static String longMonth(DateTime dateTime) => _monthLong.format(dateTime);

  static String shortWeekday(DateTime dateTime) =>
      _weekdayShort.format(dateTime);

  static String longWeekday(DateTime dateTime) => _weekdayLong.format(dateTime);

  /// Sat 12 Dec
  static String weekdayDayMonth(DateTime dateTime) =>
      _weekdayDayMonth.format(dateTime);

  /// Saturday 12 Dec
  static String longDate(DateTime dateTime) => _longDate.format(dateTime);

  /// 12 Dec
  static String monthDay(DateTime dateTime) => _monthDay.format(dateTime);

  /// 12 December
  static String monthDayLong(DateTime dateTime) =>
      _monthDayLong.format(dateTime);

  /// 12 Dec, 6:30 PM
  static String monthDayTime(DateTime dateTime) =>
      _monthDayTime.format(dateTime);

  /// 12 Dec 2026
  static String monthDayYear(DateTime dateTime) =>
      _monthDayYear.format(dateTime);

  static String time(DateTime dateTime) => _timeOfDay.format(dateTime);

  /// 9:00 to 9:20 AM, 8:00 PM to 1:00 AM, and 9:00 AM to Sun 13 Dec, 8:00 AM.
  static String timeSpan(DateTime start, DateTime end) {
    if (endsAnotherDay(start, end)) {
      return '${time(start)} to ${weekdayDayMonth(end)}, ${time(end)}';
    }
    final sameHalf =
        start.day == end.day && (start.hour < 12) == (end.hour < 12);
    return '${sameHalf ? clock(start) : time(start)} to ${time(end)}';
  }

  /// Whether an end names its day: one on another day does, except a night that
  /// ends by 6:00 AM the next morning and lasts less than 12 hours. It reads
  /// what the clocks say, as the two may be in the event's time zone and not
  /// this phone's.
  static bool endsAnotherDay(DateTime start, DateTime end) {
    DateTime clockOf(DateTime time) =>
        DateTime.utc(time.year, time.month, time.day, time.hour, time.minute);
    final from = clockOf(start);
    final to = clockOf(end);
    final midnight = DateTime.utc(start.year, start.month, start.day + 1);
    if (to.isBefore(midnight)) return false;
    return to.isAfter(midnight.add(const Duration(hours: 6))) ||
        to.difference(from) >= const Duration(hours: 12);
  }

  /// 6:30, for the narrow time column of a row.
  static String clock(DateTime dateTime) => _clock.format(dateTime);

  /// 6 PM, for an axis of whole hours.
  static String hour(DateTime dateTime) => _hour.format(dateTime);

  static String chatTimestamp(DateTime? dateTime, {DateTime? now}) {
    if (dateTime == null) return '';
    final effectiveNow = now ?? DateTime.now();
    final age = effectiveNow.difference(dateTime);
    if (age.inDays == 0) return time(dateTime);
    if (age.inDays < 7) return shortWeekday(dateTime);
    return monthDay(dateTime);
  }

  /// Dense relative timestamp used by operational thread lists.
  ///
  /// Unlike [chatTimestamp], which keeps same-day clock time for the consumer
  /// inbox, this mirrors the Host design's recency labels (`12m`, `3h`, `2d`).
  static String compactRelativeTime(DateTime? dateTime, {DateTime? now}) {
    if (dateTime == null) return '';
    final effectiveNow = now ?? DateTime.now();
    final age = effectiveNow.difference(dateTime);
    if (age.isNegative) return chatTimestamp(dateTime, now: effectiveNow);
    if (age.inMinutes < 1) return 'now';
    if (age.inMinutes < 60) return '${age.inMinutes}m';
    if (age.inHours < 24) return '${age.inHours}h';
    if (age.inDays < 7) return '${age.inDays}d';
    return monthDay(dateTime);
  }

  /// 12 Dec, and 12 Dec 2025 once that was another year.
  static String pastDate(DateTime dateTime, {DateTime? now}) =>
      dateTime.year == (now ?? DateTime.now()).year
      ? monthDay(dateTime)
      : monthDayYear(dateTime);

  /// 12 Dec 2026 · 6:30 PM
  static String dateTime(DateTime dateTime) => _dateTime.format(dateTime);
}

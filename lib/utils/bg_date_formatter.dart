class BgDateFormatter {
  BgDateFormatter._();

  static const List<String> _weekdays = [
    'Понеделник',
    'Вторник',
    'Сряда',
    'Четвъртък',
    'Петък',
    'Събота',
    'Неделя',
  ];

  static const List<String> _monthsGenitive = [
    'януари',
    'февруари',
    'март',
    'април',
    'май',
    'юни',
    'юли',
    'август',
    'септември',
    'октомври',
    'ноември',
    'декември',
  ];

  static String weekdayName(DateTime date) {
    return _weekdays[date.weekday - 1];
  }

  static String monthName(int month) {
    return _monthsGenitive[month - 1];
  }

  static bool isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static String dayLabel(DateTime date, DateTime referenceNow) {
    if (isSameDay(date, referenceNow)) {
      return 'Днес';
    }
    return weekdayName(date);
  }

  /// e.g. "Четвъртък, 31 декември"
  static String fullDate(DateTime date) {
    return '${weekdayName(date)}, ${date.day} ${monthName(date.month)}';
  }

  /// e.g. "31.12"
  static String dayMonth(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d.$m';
  }

  /// e.g. "31.12.2026"
  static String dayMonthYear(DateTime date) {
    return '${dayMonth(date)}.${date.year}';
  }

  /// e.g. "18:00"
  static String hourMinute(DateTime date) {
    final h = date.hour.toString().padLeft(2, '0');
    final m = date.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Formats a DateTime as ISO date string "YYYY-MM-DD" for API queries.
  static String apiDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

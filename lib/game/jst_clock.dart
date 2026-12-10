// Day and week boundaries for daily limits: 0:00 Japan time (UTC+9),
// weeks start on Monday 0:00 (spec on Notion, 5.5). Uses the device clock.

const Duration _jstOffset = Duration(hours: 9);

/// Days since 1970-01-01 in Japan time. Two times share a day key when
/// they fall between the same two 0:00 JST.
int jstDayKey(DateTime time) {
  final jst = time.toUtc().add(_jstOffset);
  return DateTime.utc(
    jst.year,
    jst.month,
    jst.day,
  ).difference(DateTime.utc(1970)).inDays;
}

/// Monday-based week number in Japan time. 1970-01-01 was a Thursday, so
/// day 4 (1970-01-05) is the first Monday.
int jstWeekKey(DateTime time) => (jstDayKey(time) - 4) ~/ 7;

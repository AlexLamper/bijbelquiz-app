/// Calendar maths in the Europe/Amsterdam time zone, in plain Dart.
///
/// The quiz of the day changes at midnight in the Netherlands, not at UTC
/// midnight and not at the phone's own midnight (a player abroad still gets
/// the same quiz as everybody else). Amsterdam follows the EU summer-time
/// rule: UTC+1, and UTC+2 from 01:00 UTC on the last Sunday of March until
/// 01:00 UTC on the last Sunday of October. That is small enough to compute
/// directly, which keeps this independent of the time zone database being
/// initialised (it is not, in tests or before `main` has run).
class AmsterdamTime {
  const AmsterdamTime._();

  static DateTime _lastSundayAt01Utc(int year, int month) {
    // Day 31 exists in both March and October.
    final last = DateTime.utc(year, month, 31);
    // weekday: Monday 1 .. Sunday 7, so `% 7` is the days since Sunday.
    final day = 31 - (last.weekday % 7);
    return DateTime.utc(year, month, day, 1);
  }

  /// Whether summer time is in force at this instant.
  static bool isSummerTime(DateTime instant) {
    final utc = instant.toUtc();
    final start = _lastSundayAt01Utc(utc.year, 3);
    final end = _lastSundayAt01Utc(utc.year, 10);
    return !utc.isBefore(start) && utc.isBefore(end);
  }

  /// Offset of Amsterdam from UTC at this instant.
  static Duration offsetAt(DateTime instant) =>
      Duration(hours: isSummerTime(instant) ? 2 : 1);

  /// The Amsterdam wall clock at this instant. The result is flagged as UTC
  /// only so that its fields are not shifted again; read year, month, day,
  /// hour and minute from it and nothing else.
  static DateTime wallClock(DateTime instant) {
    final utc = instant.toUtc();
    return utc.add(offsetAt(utc));
  }

  /// The Amsterdam calendar date as `YYYY-MM-DD`, the quiz of the day's key.
  static String dayKey(DateTime instant) {
    final w = wallClock(instant);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${w.year.toString().padLeft(4, '0')}-${two(w.month)}-${two(w.day)}';
  }

  /// Whole days since the Unix epoch of the Amsterdam calendar date.
  static int dayNumber(DateTime instant) {
    final w = wallClock(instant);
    return DateTime.utc(w.year, w.month, w.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
  }

  /// The next Amsterdam midnight after [instant], as a UTC instant.
  static DateTime nextMidnight(DateTime instant) {
    final w = wallClock(instant);
    // Midnight as wall clock; DateTime.utc rolls the day over month ends.
    final wallMidnight = DateTime.utc(w.year, w.month, w.day + 1);
    // Summer time never starts or ends at midnight, so one of the two
    // possible offsets is always right for the midnight itself.
    final asSummer = wallMidnight.subtract(const Duration(hours: 2));
    if (isSummerTime(asSummer)) return asSummer;
    return wallMidnight.subtract(const Duration(hours: 1));
  }

  /// Time left until the next Amsterdam midnight.
  static Duration untilMidnight(DateTime instant) =>
      nextMidnight(instant).difference(instant.toUtc());
}

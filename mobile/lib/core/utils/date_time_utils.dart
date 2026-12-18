/// Timezone contract with the API: the server stores and returns UTC instants (ISO 8601).
/// The app always sends UTC and always shows local time.
String toApiDateTime(DateTime dateTime) => dateTime.toUtc().toIso8601String();

DateTime? parseApiDateTime(Object? value) =>
    value is String ? DateTime.parse(value).toLocal() : null;

/// The due moment for a local [day] and an optional "HH:mm" [time].
/// Without a time the task is due at the end of that local day.
DateTime combineDueDate(DateTime day, String? time) {
  if (time == null) return DateTime(day.year, day.month, day.day, 23, 59, 59);
  final parts = time.split(':');
  return DateTime(
      day.year, day.month, day.day, int.parse(parts[0]), int.parse(parts[1]));
}

/// Start and end of a local calendar day, for the API's ?from=&to= filters.
({DateTime from, DateTime to}) localDayRange(DateTime day) {
  final start = DateTime(day.year, day.month, day.day);
  return (
    from: start,
    to: DateTime(day.year, day.month, day.day + 1)
        .subtract(const Duration(milliseconds: 1))
  );
}

/// 90 -> "1h 30m", 45 -> "45m", 120 -> "2h".
String formatMinutes(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '${m}m';
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Calendar days from [from] to [to], unaffected by daylight-saving shifts.
int daysBetween(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day)
        .difference(DateTime.utc(from.year, from.month, from.day))
        .inDays;

/// The same day number [months] months away, clamped to that month's length
/// (Jan 31 + 1 month -> Feb 28).
DateTime shiftMonth(DateTime day, int months) {
  final lastDay = DateTime(day.year, day.month + months + 1, 0).day;
  return DateTime(
      day.year, day.month + months, day.day > lastDay ? lastDay : day.day);
}

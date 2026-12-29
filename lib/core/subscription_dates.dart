/// Adds calendar months while clamping the day to the target month's last day.
///
/// The returned value is UTC, matching subscription timestamps stored by Supabase.
DateTime addMonthsClamped(DateTime date, int months) {
  if (months < 0) {
    throw ArgumentError.value(months, 'months', 'Must not be negative.');
  }

  final firstOfTargetMonth = DateTime.utc(date.year, date.month + months, 1);
  final lastDay = DateTime.utc(
    firstOfTargetMonth.year,
    firstOfTargetMonth.month + 1,
    0,
  ).day;

  return DateTime.utc(
    firstOfTargetMonth.year,
    firstOfTargetMonth.month,
    date.day.clamp(1, lastDay).toInt(),
    date.hour,
    date.minute,
    date.second,
    date.millisecond,
    date.microsecond,
  );
}

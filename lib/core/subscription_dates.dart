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

/// Starts a new subscription now, or after the latest still-active subscription.
///
/// Both values are normalized to UTC so comparisons are independent of device
/// timezone. An expired or equal end date never delays the new subscription.
DateTime subscriptionStartAfterCurrent(
  DateTime now, {
  DateTime? latestActiveEnd,
}) {
  final utcNow = now.toUtc();
  if (latestActiveEnd == null) return utcNow;
  final utcEnd = latestActiveEnd.toUtc();
  return utcEnd.isAfter(utcNow) ? utcEnd : utcNow;
}

/// Returns the number of calendar-style 24-hour periods remaining, rounded up.
/// Returns zero when the trial has ended or has no end timestamp.
int trialRemainingDays(DateTime? endsAt, DateTime now) {
  if (endsAt == null) return 0;
  final remaining = endsAt.toUtc().difference(now.toUtc());
  if (remaining <= Duration.zero) return 0;
  const day = Duration(days: 1);
  return (remaining.inMicroseconds + day.inMicroseconds - 1) ~/
      day.inMicroseconds;
}

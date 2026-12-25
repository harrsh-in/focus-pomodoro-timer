import 'date_only.dart';

// Countdown text such as `25:00` or `1:30:00`, the same format as the notification's system Chronometer. Seconds round up so a freshly started 25 minute timer shows `25:00`, not `24:59`.
String formatCountdown(int remainingMs) {
  final totalSeconds = (remainingMs / 1000).ceil();
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds ~/ 60) % 60;
  final seconds = totalSeconds % 60;
  String two(int part) => part.toString().padLeft(2, '0');
  if (hours > 0) return '$hours:${two(minutes)}:${two(seconds)}';
  return '${two(minutes)}:${two(seconds)}';
}

// Compact human duration such as `45m`, `1h 30m` or `0m`.
String formatDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;
  if (hours == 0) return '${minutes}m';
  if (minutes == 0) return '${hours}h';
  return '${hours}h ${minutes}m';
}

// A count with its word, such as `1 session` or `4 sessions`.
String countOf(int count, String word) =>
    '$count $word${count == 1 ? '' : 's'}';

// Spoken form for screen readers, such as `1 hour 5 minutes`.
String spokenDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;
  if (hours == 0) return countOf(minutes, 'minute');
  if (minutes == 0) return countOf(hours, 'hour');
  return '${countOf(hours, 'hour')} ${countOf(minutes, 'minute')}';
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

// Short weekday name such as `Mon`.
String weekdayShort(DateTime day) => _weekdays[day.weekday - 1];

// Short month name such as `Dec`.
String monthShort(DateTime day) => _months[day.month - 1];

// `Tue, Dec 2`.
String formatDayShort(DateTime day) =>
    '${weekdayShort(day)}, ${monthShort(day)} ${day.day}';

// `Today`, `Yesterday`, `Mon, Dec 8`, or `Mon, Dec 8, 2025` for other years.
String formatDayHeader(DateTime day, DateTime today) {
  final date = dateOnly(day);
  if (date == dateOnly(today)) return 'Today';
  if (date == DateTime(today.year, today.month, today.day - 1)) {
    return 'Yesterday';
  }
  final base = formatDayShort(day);
  return day.year == today.year ? base : '$base, ${day.year}';
}

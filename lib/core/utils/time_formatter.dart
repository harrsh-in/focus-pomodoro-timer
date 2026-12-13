/// Countdown text such as `25:00` or `90:00`. Seconds round up so a freshly
/// started 25 minute timer shows `25:00`, not `24:59`.
String formatCountdown(int remainingMs) {
  final totalSeconds = (remainingMs / 1000).ceil();
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:'
      '${seconds.toString().padLeft(2, '0')}';
}

/// Compact human duration such as `45m`, `1h 30m` or `0m`.
String formatDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;
  if (hours == 0) return '${minutes}m';
  if (minutes == 0) return '${hours}h';
  return '${hours}h ${minutes}m';
}

/// Spoken form for screen readers, such as `1 hour 5 minutes`.
String spokenDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;
  String unit(int n, String word) => '$n $word${n == 1 ? '' : 's'}';
  if (hours == 0) return unit(minutes, 'minute');
  if (minutes == 0) return unit(hours, 'hour');
  return '${unit(hours, 'hour')} ${unit(minutes, 'minute')}';
}

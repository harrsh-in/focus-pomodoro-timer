import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/core/utils/time_formatter.dart';

void main() {
  test('formatCountdown rounds partial seconds up', () {
    expect(formatCountdown(25 * 60 * 1000), '25:00');
    expect(formatCountdown(25 * 60 * 1000 - 1), '25:00');
    expect(formatCountdown(25 * 60 * 1000 - 1000), '24:59');
    expect(formatCountdown(90 * 60 * 1000), '1:30:00');
    expect(formatCountdown(60 * 60 * 1000), '1:00:00');
    expect(formatCountdown(60 * 60 * 1000 - 1000), '59:59');
    expect(formatCountdown(1), '00:01');
    expect(formatCountdown(0), '00:00');
  });

  test('formatDuration', () {
    expect(formatDuration(Duration.zero), '0m');
    expect(formatDuration(const Duration(minutes: 45)), '45m');
    expect(formatDuration(const Duration(hours: 2)), '2h');
    expect(formatDuration(const Duration(minutes: 95)), '1h 35m');
  });

  test('spokenDuration', () {
    expect(spokenDuration(const Duration(minutes: 1)), '1 minute');
    expect(spokenDuration(const Duration(minutes: 25)), '25 minutes');
    expect(spokenDuration(const Duration(minutes: 61)), '1 hour 1 minute');
  });

  test('formatDayHeader', () {
    final today = DateTime(2026, 12, 13, 18);
    expect(formatDayHeader(DateTime(2026, 12, 13, 1), today), 'Today');
    expect(formatDayHeader(DateTime(2026, 12, 12), today), 'Yesterday');
    expect(formatDayHeader(DateTime(2026, 12, 8), today), 'Tue, Dec 8');
    expect(formatDayHeader(DateTime(2025, 12, 8), today), 'Mon, Dec 8, 2025');
  });
}

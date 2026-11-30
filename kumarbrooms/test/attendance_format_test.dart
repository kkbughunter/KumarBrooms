import 'package:flutter_test/flutter_test.dart';
import 'package:kumarbrooms/features/attendance/attendance_service.dart';

void main() {
  test('times include seconds and distinguish noon and midnight', () {
    expect(timeText('00:05:09'), '12:05:09 AM');
    expect(timeText('12:00:00'), '12:00:00 PM');
    expect(timeText('18:31:45'), '06:31:45 PM');
    expect(timeText(null), '--:--:--');
  });
  test('audit instants cross midnight in IST and display dates day first', () {
    expect(displayDate('2026-11-30'), '30-11-2026');
    expect(
      displayInstant('2026-11-30T20:00:09Z'),
      '01-12-2026 01:30:09 AM IST',
    );
    expect(
      displayAuditValue('AUTO [09:00, 18:05:09]'),
      'AUTO [09:00:00 AM, 06:05:09 PM]',
    );
  });
}

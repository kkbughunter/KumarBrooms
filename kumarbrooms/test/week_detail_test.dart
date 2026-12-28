import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kumarbrooms/app/theme.dart';
import 'package:kumarbrooms/features/attendance/attendance_service.dart';
import 'package:kumarbrooms/features/attendance/week_detail_screen.dart';

class WeekFake extends AttendanceService {
  WeekFake() : super(Dio());
  final requested = <String>[];

  @override
  Future<Map<String, dynamic>> weekDetail(DateTime monday) async {
    requested.add(dateText(monday));
    return {
      'weekStart': dateText(monday),
      'weekEnd': dateText(monday.add(const Duration(days: 6))),
      'currentWeek': false,
      'employees': [
        {
          'id': 'ravi',
          'name': 'Ravi',
          'weeklyUsed': 1,
          'days': [
            {
              'date': dateText(monday),
              'punches': ['09:20:00', '13:00:00', '13:30:00', '18:00:00'],
              'status': 'LATE',
              'late': true,
              'leave': false,
              'count': 1,
              'waived': false,
              'future': false,
            },
            {
              'date': dateText(monday.add(const Duration(days: 1))),
              'punches': ['09:02:00', '18:00:00'],
              'status': 'PRESENT',
              'late': false,
              'leave': false,
              'count': 0,
              'waived': false,
              'future': false,
            },
          ],
        },
      ],
    };
  }
}

void main() {
  testWidgets('week detail shows totals, late status and red late punch',
      (tester) async {
    final service = WeekFake();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: WeekDetailScreen(service: service),
    ));
    await tester.pumpAndSettle();

    expect(service.requested.length, 1);
    expect(find.text('Ravi'), findsOneWidget);
    expect(find.text('This week leave: 1'), findsOneWidget);
    expect(find.text('Late'), findsOneWidget);
    expect(find.text('No late'), findsOneWidget);
    final latePunch = tester.widget<Text>(find.text('IN 09:20:00 AM'));
    expect(latePunch.style?.color, Colors.red.shade700);
    final normalPunch = tester.widget<Text>(find.text('OUT 01:00:00 PM'));
    expect(normalPunch.style?.color, isNull);

    // Current week is the default, so Next week is disabled.
    expect(
        tester
            .widget<IconButton>(
                find.widgetWithIcon(IconButton, Icons.chevron_right))
            .onPressed,
        isNull);

    await tester.tap(find.widgetWithIcon(IconButton, Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(service.requested.length, 2);
    expect(service.requested.last, isNot(service.requested.first));
    expect(
        tester
            .widget<IconButton>(
                find.widgetWithIcon(IconButton, Icons.chevron_right))
            .onPressed,
        isNotNull);
  });
}

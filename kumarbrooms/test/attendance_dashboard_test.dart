import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kumarbrooms/core/api/api_exception.dart';
import 'package:kumarbrooms/features/attendance/attendance_dashboard.dart';
import 'package:kumarbrooms/features/attendance/employee_card.dart';
import 'package:kumarbrooms/features/attendance/attendance_service.dart';

class FakeAttendance extends AttendanceService {
  FakeAttendance() : super(Dio());
  bool inside = false;
  bool fail = false;
  int punches = 0;
  Map<String, dynamic> get value => {
        'in': inside,
        'date': '2026-11-28',
        'revision': punches,
        'year': 2026,
        'bonusUsed': 27,
        'bonusLimit': 48,
        'employees': [
          {
            'id': '1',
            'name': 'Kumar',
            'type': 'FULL_TIME',
            'in': inside,
            'redThisWeek': true,
          },
          {
            'id': '2',
            'name': 'Ravi',
            'type': 'PART_TIME',
            'in': true,
            'redThisWeek': false,
          },
        ],
        'schedule': {
          'working': true,
          'inTime': '09:00:00',
          'outTime': '18:00:00',
          'lunchStart': '12:30:00',
          'lunchEnd': '15:00:00',
          'lunchMinutes': 60,
          'permissionMinutes': 30,
        },
        'today': {
          'result': {'status': 'PRESENT', 'bonusCount': 0},
          'punches': [],
        },
      };
  @override
  Future<Map<String, dynamic>> dashboard() async => value;
  @override
  Future<Map<String, dynamic>> punch(
    bool expectedIn, {
    required String expectedDate,
    required int expectedRevision,
  }) async {
    expect(expectedDate, '2026-11-28');
    expect(expectedRevision, punches);
    if (fail) throw const ApiException('Connection lost. Please retry.');
    punches++;
    inside = !inside;
    return value;
  }
}

void main() {
  testWidgets(
    'single action toggles and preserves presence and personal allowance',
    (tester) async {
      final service = FakeAttendance();
      await tester.pumpWidget(
        MaterialApp(
          home: AttendanceDashboard(
            service: service,
            name: 'Kumar',
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Check In'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('employee-2'))).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const ValueKey('employee-1'))).dy,
        ),
      );
      final redCard = tester.widget<Card>(
        find.byKey(const ValueKey('employee-1')),
      );
      expect(redCard.color, const Color(0xFFFFE8E8));
      final inBadge = tester.widget<Container>(
        find.byKey(const ValueKey('status-2')),
      );
      expect(
        (inBadge.decoration as BoxDecoration).color,
        const Color(0xFFDCF5E3),
      );
      await tester.tap(find.text('Check In'));
      await tester.pumpAndSettle();
      expect(service.punches, 1);
      expect(find.text('Check Out'), findsOneWidget);
      // The app bar also shows the name, so read the name inside the team card.
      final name = tester.widget<Text>(
        find.descendant(
            of: find.byType(EmployeeCard), matching: find.text('Kumar')),
      );
      expect(name.style?.color, Colors.red.shade700);
      expect(find.text('2026 late: 27/48'), findsOneWidget);
      expect(find.text('Ravi'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'failed punch keeps state and offers retry without reporting success',
    (tester) async {
      final service = FakeAttendance()..fail = true;
      await tester.pumpWidget(
        MaterialApp(
          home: AttendanceDashboard(
            service: service,
            name: 'Kumar',
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Check In'));
      await tester.pumpAndSettle();
      expect(find.text('Connection lost. Please retry.'), findsOneWidget);
      expect(find.text('Check Out'), findsNothing);
      expect(service.punches, 0);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kumarbrooms/core/api/api_exception.dart';
import 'package:kumarbrooms/features/attendance/admin_attendance_screen.dart';
import 'package:kumarbrooms/features/attendance/attendance_service.dart';
import 'package:kumarbrooms/features/attendance/leave_requests_screen.dart';
import 'package:kumarbrooms/features/attendance/opening_counts_screen.dart';

class NavigationService extends AttendanceService {
  NavigationService() : super(Dio());
  DateTime? requestedDate;
  Map<String, dynamic>? sent;
  final employee = <String, dynamic>{
    'id': '1',
    'name': 'Kumar',
    'type': 'FULL_TIME',
    'in': true,
    'redThisWeek': false,
    'yearUsed': 12,
    'remaining': 36,
    'weeklyLate': 1,
    'weeklyFullLeave': 0,
    'weeklyHalfLeave': 0,
    'weeklyUsed': 0,
    'weeklyWaived': 1,
    'weeklyRemainingIncidents': 0,
    'waivedDate': '2026-11-24',
    'openingCount': 12,
    'openingYear': 2026,
    'yearLeave': 0,
    'startDate': '2026-11-01',
    'day': {
      'date': '2026-11-30',
      'override': 'AUTO',
      'punches': ['09:00:00'],
      'result': {'status': 'PRESENT'},
    },
  };
  @override
  Future<Map<String, dynamic>> dashboard() async => {
    'date': dateText(businessToday()),
    'employees': [employee],
  };
  @override
  Future<Map<String, dynamic>> team(DateTime date) async {
    requestedDate = date;
    return {
      'date': dateText(date),
      'employees': [employee],
    };
  }

  @override
  Future<void> requestLeave(DateTime date, String type, String reason) async {
    sent = {'date': dateText(date), 'type': type, 'reason': reason};
    throw const ApiException('Request could not be sent');
  }

  @override
  Future<void> decideLeave(String id, String status, String reason) async {
    sent = {'id': id, 'status': status, 'reason': reason};
    throw const ApiException('Decision could not be saved');
  }

  @override
  Future<void> saveOpening(
    String id,
    int year,
    int count,
    String reason,
  ) async {
    sent = {'id': id, 'year': year, 'count': count, 'reason': reason};
    throw const ApiException('Count could not be saved');
  }
}

void main() {
  testWidgets(
    'admin tabs, log date arrows, weekly waiver and setup fit a phone',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = NavigationService();
      await tester.pumpWidget(
        MaterialApp(
          home: AdminAttendanceScreen(
            service: service,
            name: 'Admin',
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Leave available: 36  •  Used: 12'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.event_note_outlined));
      await tester.pumpAndSettle();
      expect(service.requestedDate, businessToday());
      await tester.tap(find.byTooltip('Previous day'));
      await tester.pumpAndSettle();
      expect(
        service.requestedDate,
        businessToday().subtract(const Duration(days: 1)),
      );
      expect(find.text('IN 09:00:00 AM'), findsOneWidget);
      await tester.tap(find.byTooltip('Next day'));
      await tester.pumpAndSettle();
      expect(service.requestedDate, businessToday());
      await tester.tap(find.byIcon(Icons.bar_chart));
      await tester.pumpAndSettle();
      expect(find.text('Team totals'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Sunday waiver: 24-11-2026'),
        200,
      );
      expect(find.text('Week: no late / leave'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Manage employees'), findsOneWidget);
      expect(find.text('Opening leave counts'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'leave request requires reason, sends half day and keeps form on failure',
    (tester) async {
      final service = NavigationService();
      await tester.pumpWidget(
        MaterialApp(home: LeaveRequestForm(service: service)),
      );
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      expect(service.sent, isNull);
      await tester.tap(find.text('Half day'));
      await tester.enterText(find.byType(TextFormField), 'Family event');
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      expect(service.sent?['type'], 'HALF_DAY');
      expect(find.text('Request could not be sent'), findsOneWidget);
      expect(find.text('Family event'), findsOneWidget);
    },
  );
  testWidgets(
    'admin approval and opening imports retain entered values on errors',
    (tester) async {
      final service = NavigationService();
      await tester.pumpWidget(
        MaterialApp(
          home: LeaveRequestForm(
            service: service,
            request: const {
              'id': 'r1',
              'name': 'Kumar',
              'date': '2026-11-30',
              'type': 'FULL_DAY',
              'reason': 'Travel',
            },
          ),
        ),
      );
      await tester.enterText(find.byType(TextFormField), 'Approved');
      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      expect(service.sent?['status'], 'APPROVED');
      expect(find.text('Decision could not be saved'), findsOneWidget);
      await tester.pumpWidget(
        MaterialApp(
          home: OpeningCountForm(service: service, employee: service.employee),
        ),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Days already used'),
        '20',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Reason / source of count'),
        'Old register',
      );
      await tester.tap(find.text('Save count'));
      await tester.pumpAndSettle();
      expect(service.sent?['count'], 20);
      expect(service.sent?['year'], 2026);
      expect(find.text('Count could not be saved'), findsOneWidget);
    },
  );
}

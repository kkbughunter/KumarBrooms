import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kumarbrooms/core/api/api_exception.dart';
import 'package:kumarbrooms/features/attendance/attendance_service.dart';
import 'package:kumarbrooms/features/attendance/employees_screen.dart';
import 'package:kumarbrooms/features/attendance/history_screen.dart';

class AdminService extends AttendanceService {
  AdminService() : super(Dio());
  Map<String, dynamic>? submitted;
  @override
  Future<void> createEmployee(Map<String, dynamic> value) async {
    submitted = value;
    throw const ApiException('Phone number is already assigned');
  }

  @override
  Future<void> correct(
    String id,
    String date,
    Map<String, dynamic> value,
  ) async {
    submitted = value;
    throw const ApiException('Network unavailable');
  }
}

void main() {
  testWidgets(
    'create employee preserves leading-zero PIN and form on server rejection',
    (tester) async {
      final service = AdminService();
      await tester.pumpWidget(
        MaterialApp(home: EmployeeForm(service: service)),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Employee name'),
        'Kumar',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Phone number'),
        '9876543210',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, '6-digit login PIN'),
        '012345',
      );
      await tester.ensureVisible(find.text('Save employee'));
      await tester.tap(find.text('Save employee'));
      await tester.pumpAndSettle();
      expect(service.submitted?['pin'], '012345');
      expect(service.submitted?['type'], 'FULL_TIME');
      expect(find.text('Phone number is already assigned'), findsOneWidget);
      expect(find.text('Kumar'), findsOneWidget);
    },
  );
  testWidgets('correction requires a reason and preserves it on failure', (
    tester,
  ) async {
    final service = AdminService();
    await tester.pumpWidget(
      MaterialApp(
        home: CorrectionScreen(
          service: service,
          employee: const {'id': '1', 'name': 'Kumar'},
          day: const {
            'date': '2026-11-28',
            'punches': <String>[],
            'override': 'HALF_DAY',
          },
        ),
      ),
    );
    await tester.ensureVisible(find.text('Save correction'));
    await tester.tap(find.text('Save correction'));
    await tester.pumpAndSettle();
    expect(service.submitted, isNull);
    await tester.enterText(
      find.byType(TextFormField),
      'Approved half-day leave',
    );
    await tester.ensureVisible(find.text('Save correction'));
    await tester.tap(find.text('Save correction'));
    await tester.pumpAndSettle();
    expect(service.submitted?['override'], 'HALF_DAY');
    expect(service.submitted?['reason'], 'Approved half-day leave');
    expect(find.text('Network unavailable'), findsOneWidget);
    expect(find.text('Approved half-day leave'), findsOneWidget);
  });
}

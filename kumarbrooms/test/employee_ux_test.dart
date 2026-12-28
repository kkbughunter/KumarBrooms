import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kumarbrooms/app/theme.dart';
import 'package:kumarbrooms/core/api/api_client.dart';
import 'package:kumarbrooms/core/api/api_exception.dart';
import 'package:kumarbrooms/features/attendance/attendance_dashboard.dart';
import 'package:kumarbrooms/features/attendance/attendance_service.dart';
import 'package:kumarbrooms/features/auth/auth_service.dart';
import 'package:kumarbrooms/features/auth/login_screen.dart';

class EmployeeFake extends AttendanceService {
  EmployeeFake({this.dashboardError, this.punchError}) : super(Dio());
  final ApiException? dashboardError;
  final ApiException? punchError;
  bool inside = false;
  int revision = 0;

  Map<String, dynamic> get value => {
        'in': inside,
        'date': '2026-11-28',
        'revision': revision,
        'bonusUsed': 3,
        'bonusLimit': 48,
        'employees': [
          {
            'id': 'me-id',
            'name': 'Kumar',
            'type': 'FULL_TIME',
            'in': inside,
            'redThisWeek': false,
            'weeklyRemainingIncidents': 0,
            'weeklyWaived': 0,
          },
          {
            'id': 'other-id',
            'name': 'Ravi',
            'type': 'PART_TIME',
            'in': true,
            'redThisWeek': true,
            'weeklyRemainingIncidents': 2,
            'weeklyWaived': 0,
          },
        ],
        'today': {
          'result': {'status': 'PRESENT', 'bonusCount': 0},
          'punches': <String>[],
        },
      };

  @override
  Future<Map<String, dynamic>> dashboard() async {
    if (dashboardError != null) throw dashboardError!;
    return value;
  }

  @override
  Future<Map<String, dynamic>> punch(
    bool expectedIn, {
    required String expectedDate,
    required int expectedRevision,
  }) async {
    if (punchError != null) throw punchError!;
    revision++;
    inside = !inside;
    return value;
  }
}

Widget _dashboard(EmployeeFake service, {VoidCallback? onLogout}) =>
    MaterialApp(
      theme: AppTheme.light,
      home: AttendanceDashboard(
        service: service,
        name: 'Kumar',
        currentUserId: 'me-id',
        onLogout: () async => onLogout?.call(),
      ),
    );

void main() {
  testWidgets('marks the signed-in person\'s own row with "You"', (
    tester,
  ) async {
    await tester.pumpWidget(_dashboard(EmployeeFake()));
    await tester.pumpAndSettle();
    expect(find.text('You'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('week status uses plain words', (tester) async {
    await tester.pumpWidget(_dashboard(EmployeeFake()));
    await tester.pumpAndSettle();
    expect(find.text('Late or leave: 2 days'), findsOneWidget);
    expect(find.text('On time this week'), findsOneWidget);
    expect(find.textContaining('waived'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a failed check-in shows a plain message and stays tappable', (
    tester,
  ) async {
    final service = EmployeeFake(
      punchError: ApiException.fromDio(
        DioException(
          requestOptions: RequestOptions(path: '/api/attendance/punch'),
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(
            requestOptions: RequestOptions(path: '/api/attendance/punch'),
            statusCode: 409,
            data: {
              'success': false,
              'message':
                  'Attendance changed. Refresh before checking in or out.',
            },
          ),
        ),
      ),
    );
    await tester.pumpWidget(_dashboard(service));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check In'));
    await tester.pumpAndSettle();
    expect(
      find.text('Your status was just updated. Please try again.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('attendance-action')))
          .onPressed,
      isNotNull,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'an ended sign-in offers "Sign in again" instead of endless retries', (
    tester,
  ) async {
    var loggedOut = false;
    final service = EmployeeFake(
      dashboardError: const ApiException('Session ended', statusCode: 401),
    );
    await tester.pumpWidget(
      _dashboard(service, onLogout: () => loggedOut = true),
    );
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsNothing);
    expect(
      find.text('Your sign-in has ended. Sign in again to continue.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Sign in again'));
    await tester.pumpAndSettle();
    expect(loggedOut, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sign out asks for confirmation first', (tester) async {
    var loggedOut = false;
    await tester.pumpWidget(
      _dashboard(EmployeeFake(), onLogout: () => loggedOut = true),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out?'), findsOneWidget);
    await tester.tap(find.text('No, stay'));
    await tester.pumpAndSettle();
    expect(loggedOut, isFalse);

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes, sign out'));
    await tester.pumpAndSettle();
    expect(loggedOut, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'employee login shows only the sign-in; admin links sit behind one option',
      (
    tester,
  ) async {
    // The API client stores cookies under the app support folder.
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      pathChannel,
      (call) async => Directory.systemTemp.createTempSync('kb_login').path,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        pathChannel,
        null,
      ),
    );
    final auth = (await tester.runAsync(
      () async => AuthService(await ApiClient.create()),
    ))!;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LoginScreen(authService: auth),
      ),
    );
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Create organization'), findsNothing);
    expect(find.text('Set up PIN (existing admin)'), findsNothing);

    await tester.tap(find.text('Admin options'));
    await tester.pumpAndSettle();
    expect(find.text('Create organization'), findsOneWidget);
    expect(find.text('Set up PIN (existing admin)'), findsOneWidget);
  });
}

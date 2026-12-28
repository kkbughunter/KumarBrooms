import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kumarbrooms/core/api/api_exception.dart';
import 'package:kumarbrooms/features/attendance/attendance_service.dart';

DioException _badResponse(int status, String message) {
  final options = RequestOptions(path: '/api/x');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(
      requestOptions: options,
      statusCode: status,
      data: {'success': false, 'message': message},
    ),
  );
}

void main() {
  test('developer-style server messages become short sentences', () {
    expect(
      ApiException.fromDio(
        _badResponse(
          401,
          'Invalid phone or PIN. Contact your admin if your phone is shared by accounts.',
        ),
      ).message,
      'Wrong phone number or PIN. Ask your admin if you forgot your PIN.',
    );
    expect(
      ApiException.fromDio(
        _badResponse(
            409, 'Attendance changed. Refresh before checking in or out.'),
      ).message,
      'Your status was just updated. Please try again.',
    );
  });

  test('messages without a plain version are kept as they are', () {
    expect(
      ApiException.fromDio(
              _badResponse(409, 'Phone number is already assigned'))
          .message,
      'Phone number is already assigned',
    );
  });

  test('keeps the status code so an expired sign-in can be detected', () {
    final expired = ApiException.fromDio(_badResponse(401, 'Unauthorized'));
    expect(expired.statusCode, 401);
    expect(expired.sessionEnded, isTrue);
    expect(
      ApiException.fromDio(_badResponse(400, 'Bad input')).sessionEnded,
      isFalse,
    );
  });

  test('a lost connection explains what to do', () {
    final error = DioException(
      requestOptions: RequestOptions(path: '/api/x'),
      type: DioExceptionType.connectionError,
    );
    expect(
      ApiException.fromDio(error).message,
      'Could not reach the server. Check your internet and try again.',
    );
  });

  test('status words are readable', () {
    expect(attendanceStatusLabel('HALF_DAY'), 'Half-day leave');
    expect(attendanceStatusLabel('FULL_DAY'), 'Full-day leave');
    expect(attendanceStatusLabel('PRESENT'), 'Present');
    expect(attendanceStatusLabel('SOMETHING_NEW'), 'Something new');
    expect(leaveStatusLabel('PENDING'), 'Waiting for answer');
    expect(leaveStatusLabel('APPROVED'), 'Approved');
    expect(leaveStatusLabel('REJECTED'), 'Not approved');
  });

  test('day counts read naturally', () {
    expect(dayCount(1), '1 day');
    expect(dayCount(0), '0 days');
    expect(dayCount(2), '2 days');
  });
}

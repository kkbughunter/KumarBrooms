import 'package:dio/dio.dart';
import '../../core/api/api_exception.dart';

class AttendanceService {
  AttendanceService(this.dio);
  final Dio dio;
  Future<List<Map<String, dynamic>>> leaveRequests({
    bool admin = false,
  }) async =>
      (await request(
        'GET',
        '/api/${admin ? 'admin/' : ''}attendance/leave-requests',
      ) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
  Future<void> requestLeave(DateTime date, String type, String reason) async {
    await request('POST', '/api/attendance/leave-requests', {
      'date': dateText(date),
      'type': type,
      'reason': reason,
    });
  }

  Future<void> decideLeave(String id, String status, String reason) async {
    await request('PUT', '/api/admin/attendance/leave-requests/$id', {
      'status': status,
      'reason': reason,
    });
  }

  Future<dynamic> request(String method, String path, [Object? data]) async {
    try {
      final response = await dio.request<dynamic>(
        path,
        data: data,
        options: Options(method: method),
      );
      if (response.data is! Map || response.data['success'] != true) {
        throw const ApiException('The server returned an invalid response.');
      }
      return response.data['data'];
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<Map<String, dynamic>> dashboard() async => Map<String, dynamic>.from(
        await request('GET', '/api/attendance/dashboard') as Map,
      );

  /// The signed-in employee's late days in [year].
  Future<Map<String, dynamic>> yearSummary(int year) async =>
      Map<String, dynamic>.from(
        await request('GET', '/api/attendance/year-summary?year=$year') as Map,
      );

  /// Every employee's day-by-day record for the week starting on [monday].
  Future<Map<String, dynamic>> weekDetail(DateTime monday) async =>
      Map<String, dynamic>.from(
        await request('GET', '/api/attendance/week?date=${dateText(monday)}')
            as Map,
      );
  Future<Map<String, dynamic>> punch(
    bool expectedIn, {
    required String expectedDate,
    required int expectedRevision,
  }) async =>
      Map<String, dynamic>.from(
        await request('POST', '/api/attendance/punch', {
          'expectedIn': expectedIn,
          'expectedDate': expectedDate,
          'expectedRevision': expectedRevision,
        }) as Map,
      );

  /// An employee's own home page, as the admin may view it (read-only).
  Future<Map<String, dynamic>> employeeDashboard(String id) async =>
      Map<String, dynamic>.from(
        await request('GET', '/api/admin/attendance/employees/$id/dashboard')
            as Map,
      );
  Future<List<Map<String, dynamic>>> employees() async =>
      (await request('GET', '/api/admin/attendance/employees') as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
  Future<void> createEmployee(Map<String, dynamic> value) async {
    await request('POST', '/api/admin/attendance/employees', value);
  }

  /// Deactivated employees cannot sign in and are left out of the team list.
  Future<void> setEmployeeActive(String id, bool active) async {
    await request('PUT', '/api/admin/attendance/employees/$id/active', {
      'active': active,
    });
  }

  Future<void> resetPin(String id, String pin) async {
    await request('PUT', '/api/admin/attendance/employees/$id/pin', {
      'pin': pin,
    });
  }

  Future<Map<String, dynamic>> team(DateTime date) async =>
      Map<String, dynamic>.from(
        await request(
          'GET',
          '/api/admin/attendance/team?date=${dateText(date)}',
        ) as Map,
      );

  Future<void> saveOpening(
    String id,
    int year,
    int count,
    String reason,
  ) async {
    await request('PUT', '/api/admin/attendance/employees/$id/opening', {
      'year': year,
      'count': count,
      'reason': reason,
    });
  }

  Future<Map<String, dynamic>> settings() async => Map<String, dynamic>.from(
        await request('GET', '/api/admin/attendance/settings') as Map,
      );
  Future<List<Map<String, dynamic>>> settingsHistory() async =>
      (await request('GET', '/api/admin/attendance/settings/history') as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
  Future<void> saveSettings(Map<String, dynamic> value) async {
    await request('PUT', '/api/admin/attendance/settings', value);
  }

  Future<Map<String, dynamic>> history(
    String id,
    String from,
    String to,
  ) async =>
      Map<String, dynamic>.from(
        await request(
                'GET', '/api/admin/attendance/history/$id?from=$from&to=$to')
            as Map,
      );
  Future<void> correct(
    String id,
    String date,
    Map<String, dynamic> value,
  ) async {
    await request('PUT', '/api/admin/attendance/days/$id/$date', value);
  }
}

String dateText(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
DateTime businessToday() {
  final now = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
  return DateTime(now.year, now.month, now.day);
}

String readableStatus(Object? value) =>
    (value?.toString() ?? '').replaceAll('_', ' ').toLowerCase();

/// Day result shown to people, e.g. HALF_DAY -> "Half-day leave".
String attendanceStatusLabel(Object? value) {
  switch (value?.toString()) {
    case 'PRESENT':
      return 'Present';
    case 'LATE':
      return 'Late';
    case 'HALF_DAY':
      return 'Half-day leave';
    case 'FULL_DAY':
      return 'Full-day leave';
    case 'OFF_DAY':
      return 'Day off';
    case 'MISSING_OUT':
      return 'No check out';
    default:
      final text = readableStatus(value);
      return text.isEmpty ? '--' : text[0].toUpperCase() + text.substring(1);
  }
}

/// Leave request state, written so an employee knows whether to wait.
String leaveStatusLabel(Object? value) {
  switch (value?.toString()) {
    case 'PENDING':
      return 'Waiting for answer';
    case 'APPROVED':
      return 'Approved';
    case 'REJECTED':
      return 'Not approved';
    default:
      return readableStatus(value);
  }
}

String dayCount(int count) => count == 1 ? '1 day' : '$count days';
String timeText(Object? value) {
  if (value == null) return '--:--:--';
  final parts = value.toString().split(':');
  if (parts.length < 2) return '--:--:--';
  final hour = int.tryParse(parts[0]);
  if (hour == null || hour < 0 || hour > 23) return '--:--:--';
  final second =
      parts.length > 2 ? parts[2].split('.').first.padLeft(2, '0') : '00';
  return '${(hour % 12 == 0 ? 12 : hour % 12).toString().padLeft(2, '0')}:${parts[1].padLeft(2, '0')}:$second ${hour < 12 ? 'AM' : 'PM'}';
}

String displayDate(Object? value) {
  final date =
      value is DateTime ? value : DateTime.tryParse(value?.toString() ?? '');
  if (date == null) return '--';
  return '${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}';
}

String displayInstant(Object? value) {
  final date = DateTime.tryParse(value?.toString() ?? '');
  if (date == null) return '--';
  final ist = date.toUtc().add(const Duration(hours: 5, minutes: 30));
  return '${displayDate(ist)} ${timeText('${ist.hour}:${ist.minute}:${ist.second}')} IST';
}

String displayAuditValue(Object? value) =>
    (value?.toString() ?? '').replaceAllMapped(
      RegExp(r'\b\d{2}:\d{2}(?::\d{2}(?:\.\d+)?)?\b'),
      (match) => timeText(match[0]),
    );

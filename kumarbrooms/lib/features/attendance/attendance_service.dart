import 'package:dio/dio.dart';
import '../../core/api/api_exception.dart';

class AttendanceService {
  AttendanceService(this.dio);
  final Dio dio;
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
  Future<Map<String, dynamic>> punch(
    bool expectedIn, {
    required String expectedDate,
    required int expectedRevision,
  }) async => Map<String, dynamic>.from(
    await request('POST', '/api/attendance/punch', {
          'expectedIn': expectedIn,
          'expectedDate': expectedDate,
          'expectedRevision': expectedRevision,
        })
        as Map,
  );
  Future<List<Map<String, dynamic>>> employees() async =>
      (await request('GET', '/api/admin/attendance/employees') as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
  Future<void> createEmployee(Map<String, dynamic> value) async {
    await request('POST', '/api/admin/attendance/employees', value);
  }

  Future<void> resetPin(String id, String pin) async {
    await request('PUT', '/api/admin/attendance/employees/$id/pin', {
      'pin': pin,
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
  ) async => Map<String, dynamic>.from(
    await request('GET', '/api/admin/attendance/history/$id?from=$from&to=$to')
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
String timeText(Object? value) => value?.toString().substring(0, 5) ?? '--:--';

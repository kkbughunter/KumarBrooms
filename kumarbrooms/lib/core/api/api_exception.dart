import 'package:dio/dio.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  /// The server no longer accepts this sign-in (401/403) even after renewal.
  bool get sessionEnded => statusCode == 401 || statusCode == 403;

  factory ApiException.fromDio(DioException error) {
    final body = error.response?.data;
    final message = body is Map && body['message'] is String
        ? plainMessage(body['message'] as String)
        : error.type == DioExceptionType.connectionError ||
                error.type == DioExceptionType.connectionTimeout
            ? 'Could not reach the server. Check your internet and try again.'
            : 'Something went wrong. Please try again.';
    return ApiException(message, statusCode: error.response?.statusCode);
  }

  @override
  String toString() => message;
}

/// Replaces developer-style server messages with short sentences that staff
/// can act on. Messages that are not listed here are returned unchanged.
String plainMessage(String message) => _plainMessages[message] ?? message;

const _plainMessages = <String, String>{
  'Invalid phone or PIN. Contact your admin if your phone is shared by accounts.':
      'Wrong phone number or PIN. Ask your admin if you forgot your PIN.',
  'Invalid phone or PIN':
      'Wrong phone number or PIN. Ask your admin if you forgot your PIN.',
  'Too many failed attempts. Try again in 15 minutes or contact your admin.':
      'Too many wrong tries. Wait 15 minutes, or ask your admin.',
  'Attendance changed. Refresh before checking in or out.':
      'Your status was just updated. Please try again.',
  'Please wait a moment before the next check in or out':
      'Please wait a few seconds, then try again.',
  'Attendance has not started': 'Attendance has not started for you yet.',
  'Daily punch limit reached. Contact your administrator.':
      'Too many check-ins today. Ask your admin.',
  'Invalid request. Check dates, times and required values.':
      'Please check the details and try again.',
  'An unexpected error occurred': 'Something went wrong. Please try again.',
  'Access denied: insufficient permissions': 'You are not allowed to do this.',
  'This request has already been decided': 'This request was already answered.',
  'Attendance was already adjusted. Review it in Log before approving.':
      'This day was already changed. Check the Log first.',
};

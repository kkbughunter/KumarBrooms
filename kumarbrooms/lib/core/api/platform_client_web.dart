import 'package:dio/dio.dart';
import 'package:dio/browser.dart';

Future<void> configurePlatformClient(Dio dio) async {
  dio.httpClientAdapter = BrowserHttpClientAdapter(withCredentials: true);
}

// HttpOnly cookies are cleared by the logout response; local identity is also removed.
Future<void> clearPlatformSession(Dio dio) async {}

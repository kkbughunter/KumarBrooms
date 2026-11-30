import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kumarbrooms/core/api/api_client.dart';
import 'package:kumarbrooms/features/auth/auth_service.dart';

class SessionServer implements HttpClientAdapter {
  bool expired = false, offline = false, refreshFails = false;
  int refreshCalls = 0, profileCalls = 0;
  final profile = {
    'userId': '1',
    'orgId': 'org',
    'fullName': 'Kumar',
    'roles': ['USER'],
  };
  ResponseBody reply(int code, dynamic data, [List<String>? cookies]) =>
      ResponseBody.fromString(
        jsonEncode({'success': code == 200, 'data': data}),
        code,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
          'set-cookie': ?cookies,
        },
      );
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (offline)
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    if (options.path == '/api/auth/login') {
      expect(options.data, {'phone': '9000000001', 'pin': '012345'});
      return reply(200, profile, [
        'accessToken=old; Path=/; Max-Age=900',
        'refreshToken=remembered; Path=/; Max-Age=31536000',
      ]);
    }
    if (options.path == '/api/auth/refresh') {
      refreshCalls++;
      expect(
        options.headers['cookie'].toString(),
        contains('refreshToken=remembered'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return refreshFails
          ? reply(401, null)
          : reply(200, null, ['accessToken=new; Path=/; Max-Age=900']);
    }
    if (options.path == '/api/auth/logout') {
      return reply(200, null, [
        'accessToken=; Path=/; Max-Age=0',
        'refreshToken=; Path=/; Max-Age=0',
      ]);
    }
    profileCalls++;
    final cookies = options.headers['cookie'].toString();
    if (!cookies.contains('accessToken=') ||
        expired && !cookies.contains('accessToken=new'))
      return reply(401, null);
    return reply(200, profile);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    directory = await Directory.systemTemp.createTemp('kumar-session-test-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => directory.path,
        );
  });
  tearDown(() async {
    await directory.delete(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
  });
  Future<ApiClient> client(SessionServer server) async {
    final client = await ApiClient.create();
    client.dio.httpClientAdapter = server;
    return client;
  }

  test(
    'expired concurrent requests share renewal and replay with fresh cookies',
    () async {
      final server = SessionServer();
      final api = await client(server);
      final auth = AuthService(api);
      await auth.login(phone: '9000000001', pin: '012345');
      server.expired = true;
      final profiles = await Future.wait([
        auth.loadProfile(),
        auth.loadProfile(),
      ]);
      expect(profiles.map((p) => p['userId']), ['1', '1']);
      expect(server.refreshCalls, 1);
      expect(server.profileCalls, 4);
      expect(auth.isAuthenticated, isTrue);
    },
  );
  test(
    'device restart restores saved cookies and identity without saving the PIN',
    () async {
      final server = SessionServer();
      final auth = AuthService(await client(server));
      await auth.login(phone: '9000000001', pin: '012345');
      server.expired = true;
      final restored = AuthService(await client(server));
      await restored.restoreSession();
      expect(restored.user?.fullName, 'Kumar');
      expect(server.refreshCalls, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys().map(prefs.get).join(), isNot(contains('012345')));
      await restored.logout();
      final loggedOut = AuthService(await client(server));
      await loggedOut.restoreSession();
      expect(loggedOut.isAuthenticated, isFalse);
    },
  );
  test(
    'offline restart and failed refresh preserve identity and stop retrying',
    () async {
      final server = SessionServer();
      final api = await client(server);
      await AuthService(api).login(phone: '9000000001', pin: '012345');
      server.offline = true;
      final restored = AuthService(await client(server));
      await restored.restoreSession();
      expect(restored.isAuthenticated, isTrue);
      server.offline = false;
      server.expired = true;
      server.refreshFails = true;
      await expectLater(restored.loadProfile(), throwsException);
      expect(server.refreshCalls, 1);
      expect(restored.isAuthenticated, isTrue);
      server.refreshFails = false;
      expect((await restored.loadProfile())['userId'], '1');
      expect(server.refreshCalls, 2);
    },
  );
  test(
    'explicit offline logout clears identity and native device cookies',
    () async {
      final server = SessionServer();
      final api = await client(server);
      final auth = AuthService(api);
      await auth.login(phone: '9000000001', pin: '012345');
      server.offline = true;
      await auth.logout();
      expect(auth.isAuthenticated, isFalse);
      server.offline = false;
      final restartedApi = await client(server);
      final restored = AuthService(restartedApi);
      await restored.restoreSession();
      expect(restored.isAuthenticated, isFalse);
      final cookies = await directory
          .list(recursive: true)
          .where((f) => f is File)
          .cast<File>()
          .toList();
      for (final file in cookies) {
        expect(await file.readAsString(), isNot(contains('remembered')));
      }
    },
  );
}

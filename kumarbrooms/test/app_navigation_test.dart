import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kumarbrooms/app/app.dart';
import 'package:kumarbrooms/core/api/api_client.dart';
import 'package:kumarbrooms/features/auth/auth_service.dart';
import 'package:kumarbrooms/features/auth/auth_user.dart';

/// A signed-in admin, without a network round trip to restore the session.
class _SignedInAdmin extends AuthService {
  _SignedInAdmin(super.client);

  static const _admin = AuthUser(
    userId: 'admin-id',
    orgId: 'org-id',
    orgCode: 'kumar',
    email: 'admin@example.com',
    fullName: 'Admin',
    roles: ['ADMIN'],
  );

  @override
  AuthUser? get user => _admin;

  @override
  bool get isAuthenticated => true;

  @override
  Future<void> restoreSession() async {}
}

void main() {
  testWidgets(
      'the first screen is the only route, so Back never reaches sign-in', (
    tester,
  ) async {
    // The API client stores cookies under the app support folder.
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      pathChannel,
      (call) async => Directory.systemTemp.createTempSync('kb_nav').path,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        pathChannel,
        null,
      ),
    );
    final auth = (await tester.runAsync(
      () async => _SignedInAdmin(await ApiClient.create()),
    ))!;

    await tester.pumpWidget(KumarBroomsApp(authService: auth));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    expect(navigator.canPop(), isFalse);
    await tester.pumpWidget(const SizedBox());
  });
}

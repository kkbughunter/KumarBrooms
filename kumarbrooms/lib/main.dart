import 'package:flutter/material.dart';

import 'app/app.dart';
import 'core/api/api_client.dart';
import 'features/auth/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final apiClient = await ApiClient.create();
  final authService = AuthService(apiClient);
  // The splash screen restores the saved sign-in, so the first screen shows
  // immediately instead of a blank page while the network is checked.
  runApp(KumarBroomsApp(authService: authService));
}

import 'package:flutter/material.dart';
import '../../app/routes.dart';
import '../auth/auth_service.dart';
import '../attendance/attendance_dashboard.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.authService});
  final AuthService authService;
  @override
  Widget build(BuildContext context) => AttendanceDashboard(
    service: authService.attendance,
    name: authService.user!.fullName,
    currentUserId: authService.user!.userId,
    onLogout: () async {
      await authService.logout();
      if (context.mounted) {
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
      }
    },
  );
}

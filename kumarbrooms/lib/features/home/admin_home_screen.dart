import 'package:flutter/material.dart';
import '../../app/routes.dart';
import '../auth/auth_service.dart';
import '../attendance/admin_attendance_screen.dart';

class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key, required this.authService});
  final AuthService authService;
  @override
  Widget build(BuildContext context) => AdminAttendanceScreen(
    service: authService.attendance,
    name: authService.user!.fullName,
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

import 'package:flutter/material.dart';

import '../../app/routes.dart';
import 'auth_service.dart';

/// Shown while the saved sign-in is checked, so a slow network never leaves a
/// blank screen. A saved sign-in opens the app after 6 seconds even if the
/// server has not answered yet.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.authService});
  final AuthService authService;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    await widget.authService.restoreSession().timeout(
          const Duration(seconds: 6),
          onTimeout: () {},
        );
    if (!mounted) return;
    final user = widget.authService.user;
    Navigator.of(context).pushReplacementNamed(
      user == null
          ? AppRoutes.login
          : user.isAdmin
              ? AppRoutes.adminDashboard
              : AppRoutes.userDashboard,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Icon(
                  Icons.cleaning_services_rounded,
                  size: 44,
                  color: colors.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 28),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

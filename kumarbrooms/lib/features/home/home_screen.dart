import 'package:flutter/material.dart';
import '../../app/routes.dart';
import '../auth/auth_service.dart';
import '../attendance/attendance_dashboard.dart';
import '../attendance/week_detail_screen.dart';
import '../attendance/year_summary_screen.dart';

/// An employee's signed-in area: Home (check in/out and team) and Week detail.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.authService});
  final AuthService authService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final authService = widget.authService;
    return Scaffold(
      body: switch (_tab) {
        0 => AttendanceDashboard(
            service: authService.attendance,
            name: authService.user!.fullName,
            currentUserId: authService.user!.userId,
            onLogout: () async {
              await authService.logout();
              if (context.mounted) {
                Navigator.of(context)
                    .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
              }
            },
          ),
        1 => WeekDetailScreen(
            key: const ValueKey('week'),
            service: authService.attendance,
          ),
        _ => YearSummaryScreen(
            key: const ValueKey('year'),
            service: authService.attendance,
          ),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (value) => setState(() => _tab = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.date_range_outlined),
            selectedIcon: Icon(Icons.date_range),
            label: 'Week detail',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_outlined),
            selectedIcon: Icon(Icons.event),
            label: 'Year',
          ),
        ],
      ),
    );
  }
}

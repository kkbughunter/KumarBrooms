import 'package:flutter/material.dart';
import 'attendance_dashboard.dart';
import 'attendance_service.dart';
import 'employees_screen.dart';
import 'settings_screen.dart';
import 'team_history_screen.dart';
import 'opening_counts_screen.dart';

class AdminAttendanceScreen extends StatefulWidget {
  const AdminAttendanceScreen({
    super.key,
    required this.service,
    required this.name,
    required this.onLogout,
  });
  final AttendanceService service;
  final String name;
  final Future<void> Function() onLogout;
  @override
  State<AdminAttendanceScreen> createState() => _AdminAttendanceScreenState();
}

class _AdminAttendanceScreenState extends State<AdminAttendanceScreen> {
  int _tab = 0;
  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  @override
  Widget build(BuildContext context) => Scaffold(
        body: switch (_tab) {
          0 => AttendanceDashboard(
              service: widget.service,
              name: widget.name,
              onLogout: widget.onLogout,
              admin: true,
            ),
          1 => TeamHistoryScreen(
              key: const ValueKey('log'),
              service: widget.service,
            ),
          2 => TeamHistoryScreen(
              key: const ValueKey('report'),
              service: widget.service,
              report: true,
            ),
          _ => Scaffold(
              appBar: AppBar(title: const Text('Setup')),
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.people_outline),
                      title: const Text('Manage employees'),
                      subtitle: const Text(
                        'Add people, reset PINs, view attendance',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          _open(EmployeesScreen(service: widget.service)),
                    ),
                  ),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.schedule),
                      title: const Text('Work schedule'),
                      subtitle: const Text(
                        'Work hours, lunch and leave days per year',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          _open(SettingsScreen(service: widget.service)),
                    ),
                  ),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.edit_calendar_outlined),
                      title: const Text('Starting leave counts'),
                      subtitle:
                          const Text('Leave already used before this app'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          _open(OpeningCountsScreen(service: widget.service)),
                    ),
                  ),
                ],
              ),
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
              icon: Icon(Icons.event_note_outlined),
              label: 'Log',
            ),
            NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Report'),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              label: 'Setup',
            ),
          ],
        ),
      );
}

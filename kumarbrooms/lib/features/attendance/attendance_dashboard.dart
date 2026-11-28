import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/api/api_exception.dart';
import 'attendance_service.dart';
import 'employees_screen.dart';
import 'settings_screen.dart';

class AttendanceDashboard extends StatefulWidget {
  const AttendanceDashboard({
    super.key,
    required this.service,
    required this.name,
    required this.onLogout,
    this.admin = false,
  });
  final AttendanceService service;
  final String name;
  final Future<void> Function() onLogout;
  final bool admin;
  @override
  State<AttendanceDashboard> createState() => _AttendanceDashboardState();
}

class _AttendanceDashboardState extends State<AttendanceDashboard>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _data;
  String? _error;
  bool _busy = false;
  bool _refreshing = false;
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    if (_busy || _refreshing) return;
    _refreshing = true;
    try {
      final result = await widget.service.dashboard();
      if (mounted) {
        setState(() {
          _data = result;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _punch() async {
    if (_busy || _refreshing || _data == null) return;
    setState(() => _busy = true);
    try {
      final result = await widget.service.punch(
        _data!['in'] == true,
        expectedDate: _data!['date'] as String,
        expectedRevision: _data!['revision'] as int,
      );
      if (mounted) {
        setState(() {
          _data = result;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout() async {
    setState(() => _busy = true);
    try {
      await widget.onLogout();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final inside = data?['in'] == true;
    final employees = (data?['employees'] as List? ?? []).cast<Map>();
    final colors = Theme.of(context).colorScheme;
    final schedule = data?['schedule'] as Map?;
    final today = data?['today'] as Map?;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.admin ? 'Attendance admin' : 'Kumar Brooms'),
        actions: [
          IconButton(
            onPressed: _busy ? null : _load,
            tooltip: 'Refresh attendance',
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            onPressed: _busy ? null : _logout,
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Hello, ${widget.name}',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text('${data?['date'] ?? ''}  •  India time'),
                    if (_error != null)
                      Card(
                        color: colors.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_error!),
                              TextButton(
                                onPressed: _load,
                                child: const Text('Retry / refresh'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (data == null && _error == null)
                      const Padding(
                        padding: EdgeInsets.all(40),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    if (widget.admin) ...[
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          FilledButton.icon(
                            onPressed: () =>
                                _open(EmployeesScreen(service: widget.service)),
                            icon: const Icon(Icons.people_outline),
                            label: const Text('Employees & attendance'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () =>
                                _open(SettingsScreen(service: widget.service)),
                            icon: const Icon(Icons.tune),
                            label: const Text('Schedule & rules'),
                          ),
                        ],
                      ),
                    ] else if (data != null) ...[
                      const SizedBox(height: 26),
                      Center(
                        child: SizedBox.square(
                          dimension: 190,
                          child: FilledButton(
                            key: const Key('attendance-action'),
                            style: FilledButton.styleFrom(
                              shape: const CircleBorder(),
                              backgroundColor: inside
                                  ? const Color(0xFFB85C24)
                                  : colors.primary,
                            ),
                            onPressed: _busy || _error != null ? null : _punch,
                            child: _busy
                                ? const CircularProgressIndicator()
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        inside
                                            ? Icons.logout_rounded
                                            : Icons.login_rounded,
                                        size: 42,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        inside ? 'Check Out' : 'Check In',
                                        style: const TextStyle(
                                          fontSize: 25,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: Text(
                          inside
                              ? 'You are currently IN'
                              : 'You are currently OUT',
                        ),
                      ),
                      if (schedule != null) ...[
                        const SizedBox(height: 10),
                        Center(
                          child: Text(
                            schedule['working'] == true
                                ? 'Shift ${timeText(schedule['inTime'])}–${timeText(schedule['outTime'])}'
                                : 'Today is a nonworking day',
                          ),
                        ),
                        Center(
                          child: Text(
                            'Lunch ${timeText(schedule['lunchStart'])}–${timeText(schedule['lunchEnd'])} • ${schedule['lunchMinutes']} min',
                          ),
                        ),
                        Center(
                          child: Text(
                            'Permission: ${schedule['permissionMinutes']} min / day',
                          ),
                        ),
                      ],
                      if (today != null) ...[
                        const SizedBox(height: 8),
                        Center(
                          child: Text(
                            'Today: ${readableStatus((today['result'] as Map?)?['status'])}',
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 6,
                            children: [
                              for (
                                int i = 0;
                                i < (today['punches'] as List).length;
                                i++
                              )
                                Chip(
                                  label: Text(
                                    '${i.isEven ? 'IN' : 'OUT'} ${timeText(today['punches'][i])}',
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 28),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Team right now',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        Text(
                          '${employees.where((e) => e['in'] == true).length} in • ${employees.where((e) => e['in'] != true).length} out',
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Names in red have half-day or full-day leave this week.',
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: employees.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'No employees yet. Add employees from the admin screen.',
                              ),
                            )
                          : Column(
                              children: [
                                for (final employee in employees)
                                  ListTile(
                                    leading: CircleAvatar(
                                      child: Icon(
                                        employee['in'] == true
                                            ? Icons.person
                                            : Icons.person_outline,
                                      ),
                                    ),
                                    title: Text(
                                      employee['name'].toString(),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: employee['redThisWeek'] == true
                                            ? Colors.red.shade700
                                            : colors.onSurface,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${readableStatus(employee['type'])}${employee['redThisWeek'] == true ? ' • Leave this week' : ''}',
                                    ),
                                    trailing: Chip(
                                      label: Text(
                                        employee['in'] == true ? 'IN' : 'OUT',
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                    if (!widget.admin && data != null) ...[
                      const SizedBox(height: 20),
                      Card(
                        color: colors.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your bonus leave • ${data['year']}',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                '${data['bonusUsed']} / ${data['bonusLimit']}',
                                style: Theme.of(context).textTheme.headlineLarge
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 12),
                              LinearProgressIndicator(
                                value:
                                    ((data['bonusUsed'] as num) /
                                            (data['bonusLimit'] as num))
                                        .clamp(0.0, 1.0),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Days used / annual allowance. Late, half-day and full-day leave each count as 1. Maximum 1 count per date.',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

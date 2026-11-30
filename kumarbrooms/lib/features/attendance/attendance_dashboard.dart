import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/api/api_exception.dart';
import 'attendance_service.dart';
import 'employee_card.dart';
import 'leave_requests_screen.dart';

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
  bool _busy = false, _refreshing = false;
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
      final data = await widget.service.dashboard();
      if (mounted) {
        setState(() {
          _data = data;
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
      final data = await widget.service.punch(
        _data!['in'] == true,
        expectedDate: _data!['date'] as String,
        expectedRevision: _data!['revision'] as int,
      );
      if (mounted) {
        setState(() {
          _data = data;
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

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final inside = data?['in'] == true;
    final employees = (data?['employees'] as List? ?? []).cast<Map>().toList()
      ..sort((a, b) {
        final state = (b['in'] == true ? 1 : 0).compareTo(
          a['in'] == true ? 1 : 0,
        );
        return state != 0
            ? state
            : a['name'].toString().toLowerCase().compareTo(
                b['name'].toString().toLowerCase(),
              );
      });
    final punches = ((data?['today'] as Map?)?['punches'] as List? ?? []);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.admin ? 'Home' : 'Kumar Brooms'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: _busy ? null : _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      widget.name,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    Text('${displayDate(data?['date'])} • IST'),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(Icons.event_available_outlined),
                        label: Text(
                          widget.admin ? 'Leave requests' : 'Request leave',
                        ),
                        onPressed: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => LeaveRequestsScreen(
                                service: widget.service,
                                admin: widget.admin,
                              ),
                            ),
                          );
                          if (mounted) await _load();
                        },
                      ),
                    ),
                    if (_error != null)
                      Card(
                        color: Theme.of(context).colorScheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: [
                              Text(_error!),
                              TextButton(
                                onPressed: _load,
                                child: const Text('Retry'),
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
                    if (!widget.admin && data != null) ...[
                      const SizedBox(height: 24),
                      Center(
                        child: SizedBox.square(
                          dimension: 180,
                          child: FilledButton(
                            key: const Key('attendance-action'),
                            style: FilledButton.styleFrom(
                              shape: const CircleBorder(),
                              backgroundColor: inside
                                  ? const Color(0xFFB85C24)
                                  : null,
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
                      if (punches.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Center(
                            child: Text(
                              '${punches.length.isOdd ? 'IN' : 'OUT'} ${timeText(punches.last)}',
                            ),
                          ),
                        ),
                      const SizedBox(height: 16),
                      Center(
                        child: Text(
                          'Leave used: ${data['bonusUsed']} / ${data['bonusLimit']}',
                          style: const TextStyle(fontSize: 18),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    Text(
                      'Team • ${employees.where((e) => e['in'] == true).length} IN / ${employees.where((e) => e['in'] != true).length} OUT',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    if (employees.isEmpty && data != null)
                      const Text('No employees'),
                    for (final employee in employees)
                      EmployeeCard(
                        employee: employee,
                        details: widget.admin
                            ? Text(
                                'Leave available: ${employee['remaining'] ?? 0}  •  Used: ${employee['yearUsed'] ?? 0}',
                              )
                            : null,
                      ),
                    if (employees.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text(
                        'Team week status',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      for (final employee in employees)
                        Card(
                          color: employee['redThisWeek'] == true
                              ? const Color(0xFFFFE8E8)
                              : null,
                          child: ListTile(
                            title: Text(
                              employee['name'].toString(),
                              style: TextStyle(
                                color: employee['redThisWeek'] == true
                                    ? Colors.red.shade700
                                    : null,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              employee['redThisWeek'] == true
                                  ? '${employee['weeklyRemainingIncidents'] ?? 1} late / leave day(s)'
                                  : 'No late / leave',
                            ),
                            trailing:
                                (employee['weeklyWaived'] as num? ?? 0) > 0
                                ? Text(
                                    '1 waived\n${displayDate(employee['waivedDate'])}',
                                    textAlign: TextAlign.end,
                                  )
                                : null,
                          ),
                        ),
                    ],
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

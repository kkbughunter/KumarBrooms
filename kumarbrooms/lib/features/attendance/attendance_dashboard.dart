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
    this.currentUserId,
    this.previewEmployeeId,
  });
  final AttendanceService service;
  final String name;
  final Future<void> Function() onLogout;
  final bool admin;

  /// The signed-in person's id, used to mark their own row in the team list.
  final String? currentUserId;

  /// Set by an admin to see one employee's own page. The page is read-only:
  /// only the employee can check in or request leave from their own login.
  final String? previewEmployeeId;
  @override
  State<AttendanceDashboard> createState() => _AttendanceDashboardState();
}

class _AttendanceDashboardState extends State<AttendanceDashboard>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _data;
  // A problem loading the latest status. Shown with a retry button.
  ApiException? _loadError;
  // A problem with the last Check In / Check Out tap. Shown by the button.
  ApiException? _actionError;
  bool _busy = false, _refreshing = false;
  Timer? _timer;

  bool get _previewing => widget.previewEmployeeId != null;

  bool get _sessionEnded =>
      (_loadError?.sessionEnded ?? false) ||
      (_actionError?.sessionEnded ?? false);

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
      final data = _previewing
          ? await widget.service.employeeDashboard(widget.previewEmployeeId!)
          : await widget.service.dashboard();
      if (mounted) {
        setState(() {
          _data = data;
          _loadError = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _loadError = e);
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _punch() async {
    if (_busy || _refreshing || _data == null || _sessionEnded || _previewing) {
      return;
    }
    setState(() {
      _busy = true;
      _actionError = null;
    });
    ApiException? failure;
    try {
      final data = await widget.service.punch(
        _data!['in'] == true,
        expectedDate: _data!['date'] as String,
        expectedRevision: _data!['revision'] as int,
      );
      if (mounted) {
        setState(() {
          _data = data;
          _loadError = null;
        });
      }
    } on ApiException catch (e) {
      failure = e;
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _actionError = failure;
        });
      }
    }
    // The status may have changed on another phone. Reload it so the next tap
    // is based on the current status.
    if (failure != null) await _load();
  }

  Future<void> _logout() async {
    setState(() => _busy = true);
    try {
      await widget.onLogout();
    } on ApiException catch (e) {
      if (mounted) setState(() => _loadError = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'You will need your phone number and PIN to sign in again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('No, stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Yes, sign out'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _logout();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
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
    final insideCount = employees.where((e) => e['in'] == true).length;
    final punches = ((data?['today'] as Map?)?['punches'] as List? ?? []);
    return Scaffold(
      appBar: AppBar(
        title: widget.admin
            ? const Text('Home')
            : _EmployeeTitle(name: widget.name, data: data),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
          if (!_previewing)
            TextButton.icon(
              onPressed: _busy ? null : _confirmLogout,
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          const SizedBox(width: 4),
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
                    if (_previewing)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Admin view. Only ${widget.name} can check in.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colors.onSecondaryContainer),
                        ),
                      ),
                    if (widget.admin) ...[
                      Text(
                        widget.name,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      if (data != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Today: ${displayDate(data['date'])}  •  India time',
                        ),
                      ],
                    ],
                    if (_sessionEnded)
                      _Notice(
                        color: colors.errorContainer,
                        message:
                            'Your sign-in has ended. Sign in again to continue.',
                        actionLabel: 'Sign in again',
                        onAction: _busy ? null : _logout,
                      )
                    else if (_loadError != null)
                      _Notice(
                        color: colors.errorContainer,
                        message: _loadError!.message,
                        actionLabel: 'Try again',
                        onAction: _load,
                      ),
                    if (data == null && _loadError == null)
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
                              backgroundColor:
                                  inside ? const Color(0xFFB85C24) : null,
                            ),
                            onPressed: _busy || _sessionEnded || _previewing
                                ? null
                                : _punch,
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
                      if (_actionError != null && !_sessionEnded)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            _actionError!.message,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: colors.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (punches.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Center(
                            child: Text(
                              inside
                                  ? 'Checked in at ${timeText(punches.last)}'
                                  : 'Checked out at ${timeText(punches.last)}',
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Team • $insideCount IN / ${employees.length - insideCount} OUT',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (!_previewing)
                          OutlinedButton.icon(
                            icon: const Icon(Icons.event_available_outlined),
                            label: Text(
                              widget.admin ? 'Leave requests' : 'Leave Request',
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
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (employees.isEmpty && data != null)
                      const Text('No employees yet.'),
                    for (final employee in employees)
                      _TeamMember(
                        key: ValueKey('member-${employee['id']}'),
                        employee: employee,
                        isMe: widget.currentUserId != null &&
                            employee['id'].toString() == widget.currentUserId,
                      ),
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

/// App bar for an employee: name, and this year's late/leave total against the allowance.
class _EmployeeTitle extends StatelessWidget {
  const _EmployeeTitle({required this.name, required this.data});

  final String name;
  final Map<String, dynamic>? data;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(name, overflow: TextOverflow.ellipsis),
          if (data != null)
            Text(
              '${data!['year']} late: ${data!['bonusUsed']}/${data!['bonusLimit']}',
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.normal),
            ),
        ],
      );
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.color,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final Color color;
  final String message;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Card(
        color: color,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Text(message, textAlign: TextAlign.center),
              TextButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ),
        ),
      );
}

/// One person in the team list. Shows name and IN/OUT; tap to see today's times.
class _TeamMember extends StatefulWidget {
  const _TeamMember({super.key, required this.employee, required this.isMe});

  final Map employee;
  final bool isMe;

  @override
  State<_TeamMember> createState() => _TeamMemberState();
}

class _TeamMemberState extends State<_TeamMember> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => EmployeeCard(
        employee: widget.employee,
        isMe: widget.isMe,
        expanded: _open,
        onTap: () => setState(() => _open = !_open),
        details: _open
            ? _TodayTimes(
                punches: widget.employee['punches'] as List? ?? const [],
                late: widget.employee['redThisWeek'] == true,
              )
            : null,
      );
}

/// Today's IN and OUT times for one person, in the order they were pressed.
class _TodayTimes extends StatelessWidget {
  const _TodayTimes({required this.punches, required this.late});

  final List punches;
  final bool late;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (punches.isEmpty)
          Text(
            'No check in today yet',
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
        for (var i = 0; i < punches.length; i++)
          DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(
                '${i.isEven ? 'IN' : 'OUT'} ${timeText(punches[i])}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        if (late)
          Text(
            'Late or leave this week',
            style: TextStyle(
              color: Colors.red.shade700,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }
}

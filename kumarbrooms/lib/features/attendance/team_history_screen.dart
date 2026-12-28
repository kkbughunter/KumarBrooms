import 'package:flutter/material.dart';
import '../../core/api/api_exception.dart';
import 'attendance_service.dart';
import 'employee_card.dart';
import 'history_screen.dart';

class TeamHistoryScreen extends StatefulWidget {
  const TeamHistoryScreen({
    super.key,
    required this.service,
    this.report = false,
  });
  final AttendanceService service;
  final bool report;
  @override
  State<TeamHistoryScreen> createState() => _TeamHistoryScreenState();
}

class _TeamHistoryScreenState extends State<TeamHistoryScreen> {
  DateTime _date = businessToday();
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  DateTime get _monday => _date.subtract(Duration(days: _date.weekday - 1));
  DateTime get _sunday => _monday.add(const Duration(days: 6));
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final end = widget.report
          ? (_sunday.isAfter(businessToday()) ? businessToday() : _sunday)
          : _date;
      final result = await widget.service.team(end);
      if (mounted) setState(() => _data = result);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _move(int direction) async {
    final candidate = _date.add(
      Duration(days: direction * (widget.report ? 7 : 1)),
    );
    setState(
      () => _date =
          candidate.isAfter(businessToday()) ? businessToday() : candidate,
    );
    await _load();
  }

  Future<void> _pick() async {
    final value = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: businessToday(),
    );
    if (value != null && mounted) {
      setState(() => _date = value);
      await _load();
    }
  }

  Future<void> _edit(Map row) async {
    if (row['day'] == null) return;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CorrectionScreen(
          service: widget.service,
          employee: Map<String, dynamic>.from(row),
          day: Map<String, dynamic>.from(row['day'] as Map),
        ),
      ),
    );
    if (mounted) await _load();
  }

  Widget _metrics(Map row) => Wrap(
        spacing: 12,
        runSpacing: 10,
        children: [
          for (final item in {
            'Late': row['weeklyLate'],
            'Full-day leave': row['weeklyFullLeave'],
            'Half-day leave': row['weeklyHalfLeave'],
            'Leave this week': row['weeklyUsed'],
            'Sunday work removed': row['weeklyWaived'] ?? 0,
            'Leave this year': row['yearUsed'],
            'Days left': row['remaining'],
          }.entries)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .65),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${item.key}: ${item.value}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final rows = (_data?['employees'] as List? ?? []).cast<Map>();
    final total = <String, int>{};
    for (final key in [
      'weeklyLate',
      'weeklyFullLeave',
      'weeklyHalfLeave',
      'weeklyUsed',
      'weeklyWaived',
      'yearUsed',
      'remaining',
    ]) {
      total[key] = rows.fold(
        0,
        (sum, row) => sum + ((row[key] as num?)?.toInt() ?? 0),
      );
    }
    final canForward = widget.report
        ? _sunday.isBefore(businessToday())
        : _date.isBefore(businessToday());
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.report ? 'Report' : 'Log'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: widget.report ? 'Previous week' : 'Previous day',
                onPressed: _loading ||
                        !_date.isAfter(DateTime(2000, 1, widget.report ? 7 : 1))
                    ? null
                    : () => _move(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Flexible(
                child: TextButton(
                  onPressed: _loading ? null : _pick,
                  child: Text(
                    widget.report
                        ? '${displayDate(_monday)} – ${displayDate(_sunday)}'
                        : '${DateUtils.isSameDay(_date, businessToday()) ? 'Today • ' : ''}${displayDate(_date)}',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              IconButton(
                tooltip: widget.report ? 'Next week' : 'Next day',
                onPressed: _loading || !canForward ? null : () => _move(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          if (_loading) const LinearProgressIndicator(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (_error != null)
                    Column(
                      children: [
                        Text(_error!),
                        TextButton(
                          onPressed: _load,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  if (!_loading && _error == null) ...[
                    if (widget.report) ...[
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Team totals',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 12),
                              _metrics(total),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Up to ${displayDate(_data?['date'])}. Each date is counted only once.\nLeave this year includes starting counts, late and leave.',
                        ),
                      ),
                    ],
                    if (!widget.report && rows.isNotEmpty)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: Text('Tap a name to correct that day.'),
                      ),
                    if (rows.isEmpty) const Center(child: Text('No employees')),
                    for (final row in rows)
                      EmployeeCard(
                        employee: row,
                        onTap: widget.report || row['day'] == null
                            ? null
                            : () => _edit(row),
                        details: widget.report
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _metrics(row),
                                  const SizedBox(height: 8),
                                  Text(
                                    row['redThisWeek'] == true
                                        ? 'This week: late or leave for ${dayCount((row['weeklyRemainingIncidents'] as num?)?.toInt() ?? 0)}'
                                        : 'This week: on time',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  if (row['waivedDate'] != null)
                                    Text(
                                      'Sunday work removed 1 day on ${displayDate(row['waivedDate'])}',
                                    ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Starting count: ${row['openingCount']}  •  Leave recorded this year: ${row['yearLeave']}',
                                  ),
                                ],
                              )
                            : _dayDetails(row),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayDetails(Map row) {
    final day = row['day'] as Map?;
    if (day == null) return const Text('Before attendance start');
    final punches = day['punches'] as List? ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          attendanceStatusLabel((day['result'] as Map?)?['status']),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        if (punches.isEmpty) const Text('No punches'),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            for (int i = 0; i < punches.length; i++)
              Text('${i.isEven ? 'IN' : 'OUT'} ${timeText(punches[i])}'),
          ],
        ),
      ],
    );
  }
}

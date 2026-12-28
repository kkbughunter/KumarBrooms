import 'package:flutter/material.dart';
import '../../core/api/api_exception.dart';
import 'attendance_service.dart';

const _weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Week detail for an employee: every person's days for one Monday-to-Sunday week.
/// Opens on the current week. Late punches are shown in red.
class WeekDetailScreen extends StatefulWidget {
  const WeekDetailScreen({super.key, required this.service});

  final AttendanceService service;

  @override
  State<WeekDetailScreen> createState() => _WeekDetailScreenState();
}

class _WeekDetailScreenState extends State<WeekDetailScreen> {
  late final DateTime _currentMonday = _mondayOf(businessToday());
  late DateTime _monday = _currentMonday;
  Map<String, dynamic>? _data;
  ApiException? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  static DateTime _mondayOf(DateTime day) =>
      day.subtract(Duration(days: day.weekday - 1));

  bool get _isCurrentWeek => _monday == _currentMonday;

  void _move(int weeks) {
    setState(() => _monday = _monday.add(Duration(days: 7 * weeks)));
    _load();
  }

  Future<void> _load() async {
    final requested = _monday;
    setState(() => _loading = true);
    try {
      final data = await widget.service.weekDetail(requested);
      if (mounted && requested == _monday) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted && requested == _monday) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final data = _data;
    final people = (data?['employees'] as List? ?? []).cast<Map>();
    return Scaffold(
      appBar: AppBar(title: const Text('Week detail')),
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
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Previous week',
                          icon: const Icon(Icons.chevron_left, size: 32),
                          onPressed: _loading ? null : () => _move(-1),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                '${displayDate(_monday)}  to  ${displayDate(_monday.add(const Duration(days: 6)))}',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              if (_isCurrentWeek)
                                const Text('This week',
                                    textAlign: TextAlign.center),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next week',
                          icon: const Icon(Icons.chevron_right, size: 32),
                          onPressed: _loading || _isCurrentWeek
                              ? null
                              : () => _move(1),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_error != null)
                      Card(
                        color: colors.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            children: [
                              Text(_error!.message,
                                  textAlign: TextAlign.center),
                              TextButton(
                                onPressed: _load,
                                child: const Text('Try again'),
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
                    if (data != null && people.isEmpty)
                      const Text('No employees yet.'),
                    for (final person in people) _PersonWeek(person: person),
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

/// One employee's week: name, total for the week, then each day.
class _PersonWeek extends StatelessWidget {
  const _PersonWeek({required this.person});

  final Map person;

  @override
  Widget build(BuildContext context) {
    final days = (person['days'] as List? ?? []).cast<Map>();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    person['name'].toString(),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  'This week leave: ${person['weeklyUsed']}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Divider(height: 24),
            if (days.isEmpty)
              const Text('No days yet.')
            else
              for (final day in days) DayRow(day: day),
          ],
        ),
      ),
    );
  }
}

/// One day: date, Late / No late, and the punch times. The late punch is red.
class DayRow extends StatelessWidget {
  const DayRow({super.key, required this.day});

  final Map day;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final date = DateTime.tryParse(day['date'].toString()) ?? DateTime(2000);
    final punches = (day['punches'] as List? ?? []);
    final future = day['future'] == true;
    final waived = day['waived'] == true;
    final late = day['late'] == true && !waived;
    final leave = day['leave'] == true;
    final off = day['status'] == 'OFF_DAY';
    final String status;
    if (future) {
      status = 'Not yet';
    } else if (off) {
      status = 'Day off';
    } else if (leave) {
      status = attendanceStatusLabel(day['status']);
    } else if (day['status'] == 'MISSING_OUT') {
      status = 'Late, no check out';
    } else if (late) {
      status = 'Late';
    } else if (day['late'] == true) {
      status = 'Late, cancelled by Sunday work';
    } else {
      status = 'No late';
    }
    final lateRed = Colors.red.shade700;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              '${_weekdayNames[date.weekday - 1]} ${displayDate(date)}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  status,
                  style: TextStyle(
                    color: late ? lateRed : colors.onSurface,
                    fontWeight: late ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                if (punches.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < punches.length; i++)
                        Text(
                          '${i.isEven ? 'IN' : 'OUT'} ${timeText(punches[i])}',
                          style: TextStyle(
                            // Only the punch that made the day late is red.
                            color: late && i == 0 ? lateRed : null,
                            fontWeight: late && i == 0
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

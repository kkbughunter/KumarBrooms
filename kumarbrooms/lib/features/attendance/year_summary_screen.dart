import 'package:flutter/material.dart';
import '../../core/api/api_exception.dart';
import 'attendance_service.dart';
import 'week_detail_screen.dart';

/// The employee's own late days for one year. Opens on this year; the arrows switch years.
class YearSummaryScreen extends StatefulWidget {
  const YearSummaryScreen({super.key, required this.service});

  final AttendanceService service;

  @override
  State<YearSummaryScreen> createState() => _YearSummaryScreenState();
}

class _YearSummaryScreenState extends State<YearSummaryScreen> {
  int _year = businessToday().year;
  Map<String, dynamic>? _data;
  ApiException? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _move(int years) {
    setState(() => _year += years);
    _load();
  }

  Future<void> _load() async {
    final requested = _year;
    setState(() => _loading = true);
    try {
      final data = await widget.service.yearSummary(requested);
      if (mounted && requested == _year) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted && requested == _year) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final data = _data;
    final startYear = data?['startYear'] as int? ?? _year;
    final currentYear = data?['currentYear'] as int? ?? _year;
    final days = (data?['lateDays'] as List? ?? []).cast<Map>();
    return Scaffold(
      appBar: AppBar(title: const Text('Year summary')),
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
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Previous year',
                          icon: const Icon(Icons.chevron_left, size: 32),
                          onPressed: _loading || _year <= startYear
                              ? null
                              : () => _move(-1),
                        ),
                        Text(
                          '$_year',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        IconButton(
                          tooltip: 'Next year',
                          icon: const Icon(Icons.chevron_right, size: 32),
                          onPressed: _loading || _year >= currentYear
                              ? null
                              : () => _move(1),
                        ),
                      ],
                    ),
                    Card(
                      color: colors.secondaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Text(
                              'Late days in $_year',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              data == null ? '--' : '${data['lateCount']}',
                              style: Theme.of(context)
                                  .textTheme
                                  .displaySmall
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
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
                    if (data != null && days.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 24),
                        child: Text(
                          'No late days this year.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    if (days.isNotEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final day in days) ...[
                                DayRow(day: day),
                                if (day != days.last) const Divider(height: 1),
                              ],
                            ],
                          ),
                        ),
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

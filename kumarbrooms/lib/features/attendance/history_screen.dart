import 'package:flutter/material.dart';
import '../../core/api/api_exception.dart';
import 'attendance_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.service,
    required this.employee,
  });
  final AttendanceService service;
  final Map<String, dynamic> employee;
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late DateTime _from;
  late DateTime _to;
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = false;
  @override
  void initState() {
    super.initState();
    _to = businessToday();
    final start = DateTime.parse(widget.employee['startDate'].toString());
    final month = DateTime(_to.year, _to.month, 1);
    _from = start.isAfter(month) ? start : month;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.service.history(
        widget.employee['id'].toString(),
        dateText(_from),
        dateText(_to),
      );
      if (mounted) setState(() => _data = data);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _range() async {
    final result = await showDateRangePicker(
      context: context,
      firstDate: DateTime.parse(widget.employee['startDate'].toString()),
      lastDate: businessToday(),
      initialDateRange: DateTimeRange(start: _from, end: _to),
    );
    if (result != null && mounted) {
      setState(() {
        _from = result.start;
        _to = result.end;
      });
      await _load();
    }
  }

  Future<void> _edit(Map<String, dynamic> day) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CorrectionScreen(
          service: widget.service,
          employee: widget.employee,
          day: day,
        ),
      ),
    );
    if (changed == true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final days = (_data?['days'] as List? ?? []).cast<Map>().toList().reversed;
    final waivedDates = (_data?['waivedDates'] as List? ?? []).toSet();
    final used =
        _data?['netUsed'] ??
        days.fold<int>(
          0,
          (sum, day) => sum + ((day['result'] as Map)['bonusCount'] as int),
        );
    return Scaffold(
      appBar: AppBar(title: Text('${widget.employee['name']} • Attendance')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          OutlinedButton.icon(
            onPressed: _loading ? null : _range,
            icon: const Icon(Icons.date_range),
            label: Text('${displayDate(_from)} to ${displayDate(_to)}'),
          ),
          const SizedBox(height: 12),
          Text(
            '$used bonus-leave days used in this period',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          const Text(
            'Tap a date to adjust IN/OUT times or mark leave. Today’s attendance is provisional until the shift ends.',
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) ...[
            Text(_error!),
            TextButton(onPressed: _load, child: const Text('Retry')),
          ],
          if (!_loading && _error == null && days.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text('No attendance dates in this period.'),
            ),
          if (!_loading && _error == null)
            for (final day in days)
              Card(
                child: ListTile(
                  title: Text(
                    '${displayDate(day['date'])} • ${readableStatus((day['result'] as Map)['status'])}',
                  ),
                  subtitle: Text(
                    (day['punches'] as List).isEmpty
                        ? 'No punches'
                        : [
                            for (
                              int i = 0;
                              i < (day['punches'] as List).length;
                              i++
                            )
                              '${i.isEven ? 'IN' : 'OUT'} ${timeText(day['punches'][i])}',
                          ].join('  →  '),
                  ),
                  trailing: Text(
                    waivedDates.contains(day['date'])
                        ? 'Sunday waiver'
                        : '+${(day['result'] as Map)['bonusCount']} day',
                  ),
                  onTap: () => _edit(Map<String, dynamic>.from(day)),
                ),
              ),
          const SizedBox(height: 24),
          Text(
            'Correction history',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if ((_data?['audits'] as List? ?? []).isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No corrections in this period.'),
            ),
          for (final audit in _data?['audits'] as List? ?? [])
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${displayDate(audit['workDate'])} • ${audit['reason']}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text('Before: ${displayAuditValue(audit['beforeValue'])}'),
                    Text('After: ${displayAuditValue(audit['afterValue'])}'),
                    Text(
                      'Changed ${displayInstant(audit['changedAt'])}\nAdmin ${audit['actorId']}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class CorrectionScreen extends StatefulWidget {
  const CorrectionScreen({
    super.key,
    required this.service,
    required this.employee,
    required this.day,
  });
  final AttendanceService service;
  final Map<String, dynamic> employee;
  final Map<String, dynamic> day;
  @override
  State<CorrectionScreen> createState() => _CorrectionScreenState();
}

class _CorrectionScreenState extends State<CorrectionScreen> {
  final _reason = TextEditingController();
  final _form = GlobalKey<FormState>();
  late List<String> _punches;
  late String _override;
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _punches = (widget.day['punches'] as List).cast<String>().toList();
    _override = widget.day['override'] as String;
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _time([int? index]) async {
    final parts = (index == null ? '09:00' : _punches[index]).split(':');
    final result = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.parse(parts[0]),
        minute: int.parse(parts[1]),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        final value =
            '${result.hour.toString().padLeft(2, '0')}:${result.minute.toString().padLeft(2, '0')}:00';
        if (index == null) {
          _punches.add(value);
        } else {
          _punches[index] = value;
        }
      });
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    for (int i = 1; i < _punches.length; i++) {
      if (_punches[i].compareTo(_punches[i - 1]) <= 0) {
        setState(() => _error = 'Punches must be in increasing time order');
        return;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.service.correct(
        widget.employee['id'].toString(),
        widget.day['date'].toString(),
        {
          'punches': _punches,
          'override': _override,
          'reason': _reason.text.trim(),
        },
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Adjust ${displayDate(widget.day['date'])}')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 650),
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                widget.employee['name'].toString(),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              const Text(
                'Times alternate IN, OUT, IN, OUT. Removing a time changes the labels after it. An odd number of punches leaves the employee checked in for that date.',
              ),
              for (int i = 0; i < _punches.length; i++)
                ListTile(
                  title: Text(
                    '${i.isEven ? 'IN' : 'OUT'} ${timeText(_punches[i])}',
                  ),
                  onTap: _busy ? null : () => _time(i),
                  trailing: IconButton(
                    tooltip: 'Remove punch',
                    onPressed: _busy
                        ? null
                        : () => setState(() => _punches.removeAt(i)),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: _busy || _punches.length >= 100 ? null : _time,
                icon: const Icon(Icons.add),
                label: Text(
                  'Add ${_punches.length.isEven ? 'IN' : 'OUT'} time',
                ),
              ),
              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                initialValue: _override,
                decoration: const InputDecoration(
                  labelText: 'Attendance adjustment',
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'AUTO',
                    child: Text('Calculate from times'),
                  ),
                  DropdownMenuItem(
                    value: 'PRESENT',
                    child: Text('Present / excuse bonus deduction'),
                  ),
                  DropdownMenuItem(
                    value: 'HALF_DAY',
                    child: Text('Half-day leave (1 bonus day)'),
                  ),
                  DropdownMenuItem(
                    value: 'FULL_DAY',
                    child: Text('Full-day leave (1 bonus day)'),
                  ),
                ],
                onChanged: _busy ? null : (v) => setState(() => _override = v!),
              ),
              const SizedBox(height: 12),
              const Text(
                'The adjustment controls leave counting. IN/OUT status comes from the recorded times. Nonworking days do not consume bonus leave.',
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _reason,
                maxLength: 500,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Reason for correction',
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'A reason is required for the audit history'
                    : null,
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: Text(_busy ? 'Saving…' : 'Save correction'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

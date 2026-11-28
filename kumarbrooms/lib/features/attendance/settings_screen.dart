import 'package:flutter/material.dart';
import '../../core/api/api_exception.dart';
import 'attendance_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.service});
  final AttendanceService service;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _form = GlobalKey<FormState>();
  Map<String, dynamic>? _settings;
  List<Map<String, dynamic>> _versions = [];
  final Map<String, TextEditingController> _numbers = {};
  final Set<int> _days = {};
  String? _error;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _numbers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _use(Map<String, dynamic> settings) {
    _settings = Map.of(settings);
    _settings!['effectiveFrom'] = dateText(businessToday());
    _days.clear();
    _days.addAll(settings['workingDays'].toString().split(',').map(int.parse));
    for (final key in [
      'annualAllowance',
      'weekdayLunchMinutes',
      'weekdayPermissionMinutes',
      'sundayLunchMinutes',
      'sundayPermissionMinutes',
    ]) {
      _numbers.putIfAbsent(key, TextEditingController.new).text = settings[key]
          .toString();
    }
  }

  Future<void> _load() async {
    try {
      final settings = await widget.service.settings();
      final history = await widget.service.settingsHistory();
      if (mounted) {
        setState(() {
          _use(settings);
          _versions = history;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_days.isEmpty) {
      setState(() => _error = 'Select at least one working day');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final value = Map<String, dynamic>.of(_settings!);
    final days = _days.toList()..sort();
    value['workingDays'] = days.join(',');
    for (final entry in _numbers.entries) {
      value[entry.key] = int.parse(entry.value.text);
    }
    try {
      await widget.service.saveSettings(value);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Schedule saved')));
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _time(String key) async {
    final pieces = _settings![key].toString().split(':');
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.parse(pieces[0]),
        minute: int.parse(pieces[1]),
      ),
    );
    if (time != null && mounted) {
      setState(
        () => _settings![key] =
            '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:00',
      );
    }
  }

  Widget _number(String key, String label, int max, {int min = 0}) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: _numbers[key],
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label),
      validator: (v) {
        final n = int.tryParse(v ?? '');
        return n == null || n < min || n > max ? 'Enter $min–$max' : null;
      },
    ),
  );
  Widget _schedule(String prefix, String title) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          for (final entry in {
            'In': 'Check-in time',
            'Out': 'Check-out time',
            'LunchStart': 'Lunch window starts',
            'LunchEnd': 'Lunch window ends',
          }.entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(entry.value),
              trailing: TextButton(
                onPressed: _busy ? null : () => _time('$prefix${entry.key}'),
                child: Text(timeText(_settings!['$prefix${entry.key}'])),
              ),
            ),
          const SizedBox(height: 12),
          _number('${prefix}LunchMinutes', 'Lunch duration (minutes)', 720),
          _number(
            '${prefix}PermissionMinutes',
            'Permission per day (minutes)',
            720,
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    const labels = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Schedule & attendance rules')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  TextButton(
                    onPressed: _busy ? null : _load,
                    child: const Text('Reload settings'),
                  ),
                ],
                if (_settings == null && _error == null)
                  const Center(child: CircularProgressIndicator()),
                if (_settings != null) ...[
                  const Text(
                    'All times use India time. Changes apply from the selected date; earlier attendance keeps its original schedule.',
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Effective from'),
                    trailing: TextButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              final date = await showDatePicker(
                                context: context,
                                initialDate: DateTime.parse(
                                  _settings!['effectiveFrom'].toString(),
                                ),
                                firstDate: businessToday(),
                                lastDate: businessToday().add(
                                  const Duration(days: 366),
                                ),
                              );
                              if (date != null && mounted) {
                                setState(
                                  () => _settings!['effectiveFrom'] = dateText(
                                    date,
                                  ),
                                );
                              }
                            },
                      child: Text(_settings!['effectiveFrom'].toString()),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Working days',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (int i = 0; i < 7; i++)
                        FilterChip(
                          label: Text(labels[i]),
                          selected: _days.contains(i + 1),
                          onSelected: (selected) => setState(() {
                            selected ? _days.add(i + 1) : _days.remove(i + 1);
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    initialValue: _settings!['weekStart'] as int,
                    decoration: const InputDecoration(
                      labelText: 'Week starts on',
                    ),
                    items: [
                      for (int i = 0; i < 7; i++)
                        DropdownMenuItem(value: i + 1, child: Text(labels[i])),
                    ],
                    onChanged: (v) =>
                        setState(() => _settings!['weekStart'] = v),
                  ),
                  const SizedBox(height: 16),
                  _number(
                    'annualAllowance',
                    'Annual bonus-leave allowance (days)',
                    366,
                    min: 1,
                  ),
                  _schedule('weekday', 'Monday–Saturday'),
                  const SizedBox(height: 16),
                  _schedule('sunday', 'Sunday'),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Late, half-day and full-day leave each use 1 day, maximum once per date. One lunch break is allowed. Other breaks and excess lunch use permission time.',
                    ),
                  ),
                  FilledButton(
                    onPressed: _busy ? null : _save,
                    child: Text(_busy ? 'Saving…' : 'Save rules'),
                  ),
                  if (_versions.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Text(
                      'Saved schedules',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    for (final version in _versions)
                      ListTile(
                        title: Text('Effective ${version['effectiveFrom']}'),
                        subtitle: Text(
                          'Weekday ${timeText(version['weekdayIn'])}–${timeText(version['weekdayOut'])} • Sunday ${timeText(version['sundayIn'])}–${timeText(version['sundayOut'])}',
                        ),
                        trailing: TextButton(
                          onPressed: () => setState(() => _use(version)),
                          child: const Text('Use as template'),
                        ),
                      ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

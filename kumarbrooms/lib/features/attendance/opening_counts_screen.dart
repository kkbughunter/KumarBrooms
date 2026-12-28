import 'package:flutter/material.dart';
import '../../core/api/api_exception.dart';
import 'attendance_service.dart';

class OpeningCountsScreen extends StatefulWidget {
  const OpeningCountsScreen({super.key, required this.service});
  final AttendanceService service;
  @override
  State<OpeningCountsScreen> createState() => _OpeningCountsScreenState();
}

class _OpeningCountsScreenState extends State<OpeningCountsScreen> {
  List<Map<String, dynamic>>? _employees;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await widget.service.employees();
      if (mounted) {
        setState(() {
          _employees = data;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _edit(Map<String, dynamic> employee) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            OpeningCountForm(service: widget.service, employee: employee),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Starting leave counts')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Enter the leave days each person already used before this app. New attendance is added automatically.',
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              Text(_error!),
              TextButton(onPressed: _load, child: const Text('Retry')),
            ],
            if (_employees == null && _error == null)
              const Center(child: CircularProgressIndicator()),
            if (_employees?.isEmpty == true) const Text('Add employees first.'),
            for (final employee in _employees ?? <Map<String, dynamic>>[])
              Card(
                child: ListTile(
                  title: Text(employee['name'].toString()),
                  subtitle: Text(
                    '${employee['openingYear']}  •  Already used before this app: ${employee['openingCount']}',
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => _edit(employee),
                ),
              ),
          ],
        ),
      );
}

class OpeningCountForm extends StatefulWidget {
  const OpeningCountForm({
    super.key,
    required this.service,
    required this.employee,
  });
  final AttendanceService service;
  final Map<String, dynamic> employee;
  @override
  State<OpeningCountForm> createState() => _OpeningCountFormState();
}

class _OpeningCountFormState extends State<OpeningCountForm> {
  final _form = GlobalKey<FormState>();
  late final _count = TextEditingController(
    text: '${widget.employee['openingCount'] ?? 0}',
  );
  final _reason = TextEditingController();
  String? _error;
  bool _busy = false;
  @override
  void dispose() {
    _count.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.service.saveOpening(
        widget.employee['id'].toString(),
        widget.employee['openingYear'] as int,
        int.parse(_count.text),
        _reason.text.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Starting count saved.')),
        );
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.employee['name'].toString())),
        body: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Leave already used in ${widget.employee['openingYear']}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(
                'Count only late or leave days before ${displayDate(widget.employee['startDate'])}. Each date counts once. This replaces the old count. Attendance in this app is not changed.',
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _count,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Days already used'),
                validator: (v) {
                  final count = int.tryParse(v ?? '');
                  return count == null || count < 0 || count > 366
                      ? 'Enter 0–366'
                      : null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _reason,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Where did this number come from?',
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Please write where it came from'
                    : null,
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: Text(_busy ? 'Saving…' : 'Save count'),
              ),
            ],
          ),
        ),
      );
}

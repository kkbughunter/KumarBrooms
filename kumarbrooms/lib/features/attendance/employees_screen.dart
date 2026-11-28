import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/api/api_exception.dart';
import 'attendance_service.dart';
import 'history_screen.dart';

class EmployeesScreen extends StatefulWidget {
  const EmployeesScreen({super.key, required this.service});
  final AttendanceService service;
  @override
  State<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends State<EmployeesScreen> {
  List<Map<String, dynamic>>? _employees;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final result = await widget.service.employees();
      if (mounted) {
        setState(() {
          _employees = result;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _edit([Map<String, dynamic>? employee]) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            EmployeeForm(service: widget.service, employee: employee),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Employees')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _edit,
      icon: const Icon(Icons.person_add_alt_1),
      label: const Text('Add employee'),
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
        children: [
          if (_error != null) ...[
            Text(_error!),
            TextButton(onPressed: _load, child: const Text('Retry')),
          ],
          if (_employees == null && _error == null)
            const Center(child: CircularProgressIndicator()),
          if (_employees?.isEmpty == true)
            const Text(
              'Create your first employee. They will sign in using your organization code, phone number and PIN.',
            ),
          for (final employee in _employees ?? <Map<String, dynamic>>[])
            Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                title: Text(employee['name'].toString()),
                subtitle: Text(
                  '${readableStatus(employee['type'])} • ${employee['phone']}\nAttendance from ${employee['startDate']}',
                ),
                isThreeLine: true,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => HistoryScreen(
                      service: widget.service,
                      employee: employee,
                    ),
                  ),
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (_) => _edit(employee),
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'pin',
                      child: Text('Reset login PIN'),
                    ),
                  ],
                ),
              ),
            ),
          if (_employees?.isNotEmpty == true)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Tap an employee to view or adjust attendance.'),
            ),
        ],
      ),
    ),
  );
}

class EmployeeForm extends StatefulWidget {
  const EmployeeForm({super.key, required this.service, this.employee});
  final AttendanceService service;
  final Map<String, dynamic>? employee;
  @override
  State<EmployeeForm> createState() => _EmployeeFormState();
}

class _EmployeeFormState extends State<EmployeeForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _pin = TextEditingController();
  String _type = 'FULL_TIME';
  String? _error;
  bool _busy = false;
  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.employee == null) {
        await widget.service.createEmployee({
          'name': _name.text.trim(),
          'phone': _phone.text.trim(),
          'pin': _pin.text,
          'type': _type,
        });
      } else {
        await widget.service.resetPin(
          widget.employee!['id'].toString(),
          _pin.text,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.employee == null
            ? 'Create employee'
            : 'Reset PIN • ${widget.employee!['name']}',
      ),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              if (widget.employee == null) ...[
                TextFormField(
                  controller: _name,
                  maxLength: 150,
                  decoration: const InputDecoration(labelText: 'Employee name'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Enter a name' : null,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _type,
                  decoration: const InputDecoration(
                    labelText: 'Employment type',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'FULL_TIME',
                      child: Text('Full-time'),
                    ),
                    DropdownMenuItem(
                      value: 'PART_TIME',
                      child: Text('Part-time'),
                    ),
                  ],
                  onChanged: (v) => setState(() => _type = v!),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(15),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Phone number',
                    helperText: '10–15 digits; unique within your organization',
                  ),
                  validator: (v) => RegExp(r'^[0-9]{10,15}$').hasMatch(v ?? '')
                      ? null
                      : 'Enter 10–15 digits',
                ),
                const SizedBox(height: 16),
              ],
              TextFormField(
                controller: _pin,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: const InputDecoration(
                  labelText: '6-digit login PIN',
                  helperText:
                      'Give this PIN to the employee. Leading zeros are allowed.',
                ),
                validator: (v) => RegExp(r'^[0-9]{6}$').hasMatch(v ?? '')
                    ? null
                    : 'Enter exactly 6 digits',
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: Text(_busy ? 'Saving…' : 'Save employee'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

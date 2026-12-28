import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/api/api_exception.dart';
import 'attendance_service.dart';
import 'attendance_dashboard.dart';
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

  Future<void> _setActive(Map<String, dynamic> employee, bool active) async {
    final name = employee['name'].toString();
    if (!active) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Deactivate $name?'),
          content: const Text(
            'They will not be able to sign in, and will leave the team list. Their past attendance is kept.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('No, keep'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Yes, deactivate'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.service.setEmployeeActive(employee['id'].toString(), active);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            active ? '$name can sign in again.' : '$name is deactivated.',
          ),
        ),
      );
      if (mounted) await _load();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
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
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Employees')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add employee'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
          children: [
            if (_error != null) ...[
              Text(_error!, style: TextStyle(color: colors.error)),
              TextButton(onPressed: _load, child: const Text('Try again')),
            ],
            if (_employees == null && _error == null)
              const Center(child: CircularProgressIndicator()),
            if (_employees?.isEmpty == true)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Text(
                  'No employees yet. Tap "Add employee" to add the first one.',
                  textAlign: TextAlign.center,
                ),
              ),
            for (final employee in _employees ?? <Map<String, dynamic>>[])
              Card(
                color: employee['active'] == false
                    ? colors.surfaceContainerHighest
                    : null,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const CircleAvatar(
                            child: Icon(Icons.person_outline),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  employee['name'].toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  '${readableStatus(employee['type'])}  •  ${employee['phone']}',
                                ),
                                Text(
                                  'Attendance from ${displayDate(employee['startDate'])}',
                                  style: TextStyle(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                if (employee['active'] == false)
                                  Text(
                                    'Deactivated. Cannot sign in.',
                                    style: TextStyle(
                                      color: colors.error,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (employee['active'] == false)
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              icon: const Icon(Icons.person_add_alt_1),
                              label: const Text('Activate'),
                              onPressed: () => _setActive(employee, true),
                            ),
                          ],
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              icon: const Icon(Icons.visibility_outlined),
                              label: const Text('View employee page'),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => AttendanceDashboard(
                                    service: widget.service,
                                    name: employee['name'].toString(),
                                    currentUserId: employee['id'].toString(),
                                    previewEmployeeId:
                                        employee['id'].toString(),
                                    onLogout: () async {},
                                  ),
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.history),
                              label: const Text('Attendance history'),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => HistoryScreen(
                                    service: widget.service,
                                    employee: employee,
                                  ),
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.lock_reset),
                              label: const Text('Reset PIN'),
                              onPressed: () => _edit(employee),
                            ),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.person_off_outlined),
                              label: const Text('Deactivate'),
                              onPressed: () => _setActive(employee, false),
                            ),
                          ],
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
  bool _showPin = false;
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
    final messenger = ScaffoldMessenger.of(context);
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
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              widget.employee == null
                  ? 'Employee added. Give them their phone number and PIN.'
                  : 'New PIN saved for ${widget.employee!['name']}.',
            ),
          ),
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
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final employee = widget.employee;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          employee == null ? 'Add employee' : 'Reset PIN',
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
                if (employee != null) ...[
                  Text(
                    employee['name'].toString(),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text('Set a new 6-digit PIN and tell it to them.'),
                  const SizedBox(height: 20),
                ],
                if (employee == null) ...[
                  TextFormField(
                    controller: _name,
                    maxLength: 150,
                    decoration:
                        const InputDecoration(labelText: 'Employee name'),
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
                      helperText:
                          '10 to 15 digits. Each employee needs their own number.',
                    ),
                    validator: (v) =>
                        RegExp(r'^[0-9]{10,15}$').hasMatch(v ?? '')
                            ? null
                            : 'Enter 10 to 15 digits',
                  ),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  controller: _pin,
                  obscureText: !_showPin,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  decoration: InputDecoration(
                    labelText: '6-digit login PIN',
                    helperText:
                        'Tell this PIN to the employee. It can start with 0.',
                    suffixIcon: IconButton(
                      tooltip: 'Show or hide PIN',
                      onPressed: () => setState(() => _showPin = !_showPin),
                      icon: Icon(
                        _showPin
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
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
                      style: TextStyle(color: colors.error),
                    ),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  style:
                      FilledButton.styleFrom(padding: const EdgeInsets.all(16)),
                  child: Text(
                    _busy
                        ? 'Saving…'
                        : employee == null
                            ? 'Save employee'
                            : 'Save new PIN',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

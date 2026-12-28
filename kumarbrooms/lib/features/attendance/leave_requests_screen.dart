import 'package:flutter/material.dart';
import '../../core/api/api_exception.dart';
import '../../shared/widgets/quick_reasons.dart';
import 'attendance_service.dart';

const _pendingColor = Color(0xFF9A5B00);
const _approvedColor = Color(0xFF176C36);
const _rejectedColor = Color(0xFFB3261E);

class LeaveRequestsScreen extends StatefulWidget {
  const LeaveRequestsScreen({
    super.key,
    required this.service,
    this.admin = false,
  });
  final AttendanceService service;
  final bool admin;
  @override
  State<LeaveRequestsScreen> createState() => _LeaveRequestsScreenState();
}

class _LeaveRequestsScreenState extends State<LeaveRequestsScreen> {
  List<Map<String, dynamic>>? _rows;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await widget.service.leaveRequests(admin: widget.admin);
      if (mounted) {
        setState(() {
          _rows = rows;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _open([Map<String, dynamic>? request]) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            LeaveRequestForm(service: widget.service, request: request),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Leave requests')),
      floatingActionButton: widget.admin
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _open(),
              icon: const Icon(Icons.add),
              label: const Text('Request leave'),
            ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            if (_error != null) ...[
              Text(_error!, style: TextStyle(color: colors.error)),
              TextButton(onPressed: _load, child: const Text('Try again')),
            ],
            if (_rows == null && _error == null)
              const Center(child: CircularProgressIndicator()),
            if (_rows?.isEmpty == true)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Text(
                  'No leave requests yet.',
                  textAlign: TextAlign.center,
                ),
              ),
            for (final row in _rows ?? <Map<String, dynamic>>[])
              _RequestCard(
                row: row,
                admin: widget.admin,
                onReview: () => _open(row),
              ),
          ],
        ),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.row,
    required this.admin,
    required this.onReview,
  });

  final Map<String, dynamic> row;
  final bool admin;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final status = row['status']?.toString();
    final (IconData icon, Color color) = switch (status) {
      'APPROVED' => (Icons.check_circle, _approvedColor),
      'REJECTED' => (Icons.cancel, _rejectedColor),
      _ => (Icons.hourglass_top_rounded, _pendingColor),
    };
    final halfDay = row['type'] == 'HALF_DAY';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (admin)
              Text(
                row['name'].toString(),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            Text(
              '${displayDate(row['date'])}  •  ${halfDay ? 'Half day' : 'Full day'}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text('Reason: ${row['reason']}'),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 8),
                Text(
                  leaveStatusLabel(status),
                  style: TextStyle(color: color, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            if (row['decisionReason'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Note from admin: ${row['decisionReason']}'),
              ),
            if (admin && status == 'PENDING')
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: onReview,
                  child: const Text('Review'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class LeaveRequestForm extends StatefulWidget {
  const LeaveRequestForm({super.key, required this.service, this.request});
  final AttendanceService service;
  final Map<String, dynamic>? request;
  @override
  State<LeaveRequestForm> createState() => _LeaveRequestFormState();
}

class _LeaveRequestFormState extends State<LeaveRequestForm> {
  static const _employeeReasons = [
    'Not feeling well',
    'Family work',
    'Personal work',
    'Other',
  ];
  static const _adminNotes = ['Approved', 'Not approved', 'Talk to me first'];

  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  DateTime _date = businessToday();
  String _type = 'FULL_DAY';
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit([String? decision]) async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (widget.request != null) {
        await widget.service.decideLeave(
          widget.request!['id'].toString(),
          decision!,
          _reason.text.trim(),
        );
      } else {
        await widget.service.requestLeave(_date, _type, _reason.text.trim());
      }
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              widget.request == null
                  ? 'Leave request sent.'
                  : decision == 'APPROVED'
                      ? 'Leave approved.'
                      : 'Leave not approved.',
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
    final request = widget.request;
    return Scaffold(
      appBar: AppBar(
        title: Text(request == null ? 'Request leave' : 'Answer leave request'),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (request == null) ...[
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today),
                label: Text('Date: ${displayDate(_date)}'),
                onPressed: _busy
                    ? null
                    : () async {
                        final value = await showDatePicker(
                          context: context,
                          initialDate: _date,
                          firstDate: businessToday(),
                          lastDate: businessToday().add(
                            const Duration(days: 366),
                          ),
                        );
                        if (value != null && mounted) {
                          setState(() => _date = value);
                        }
                      },
              ),
              const SizedBox(height: 16),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'FULL_DAY', label: Text('Full day')),
                  ButtonSegment(value: 'HALF_DAY', label: Text('Half day')),
                ],
                selected: {_type},
                onSelectionChanged:
                    _busy ? null : (s) => setState(() => _type = s.first),
              ),
            ] else ...[
              Text(
                request['name'].toString(),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                '${displayDate(request['date'])}  •  ${request['type'] == 'HALF_DAY' ? 'Half day' : 'Full day'}',
              ),
              const SizedBox(height: 8),
              Text('Reason: ${request['reason']}'),
            ],
            const SizedBox(height: 20),
            QuickReasons(
              reasons: request == null ? _employeeReasons : _adminNotes,
              enabled: !_busy,
              onSelected: (text) => setState(() => _reason.text = text),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _reason,
              maxLength: 500,
              decoration: InputDecoration(
                labelText: request == null ? 'Reason' : 'Note for the employee',
              ),
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Please write a reason'
                  : null,
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: TextStyle(color: colors.error)),
              ),
            const SizedBox(height: 20),
            if (request == null)
              FilledButton(
                onPressed: _busy ? null : _submit,
                style:
                    FilledButton.styleFrom(padding: const EdgeInsets.all(16)),
                child: Text(_busy ? 'Sending…' : 'Send request'),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => _submit('REJECTED'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.all(16),
                      ),
                      child: const Text('Do not approve'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _busy ? null : () => _submit('APPROVED'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.all(16),
                      ),
                      child: const Text('Approve'),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

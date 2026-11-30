import 'package:flutter/material.dart';
import '../../core/api/api_exception.dart';
import 'attendance_service.dart';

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
      if (mounted)
        setState(() {
          _rows = rows;
          _error = null;
        });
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Leave requests')),
    floatingActionButton: widget.admin
        ? null
        : FloatingActionButton.extended(
            onPressed: _open,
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
            Text(_error!),
            TextButton(onPressed: _load, child: const Text('Retry')),
          ],
          if (_rows == null && _error == null)
            const Center(child: CircularProgressIndicator()),
          if (_rows?.isEmpty == true) const Text('No requests'),
          for (final row in _rows ?? <Map<String, dynamic>>[])
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.admin)
                      Text(
                        row['name'].toString(),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    Text(
                      '${displayDate(row['date'])} • ${row['type'] == 'HALF_DAY' ? 'Half day' : 'Full day'}',
                    ),
                    const SizedBox(height: 8),
                    Text(row['reason'].toString()),
                    const SizedBox(height: 8),
                    Text(
                      readableStatus(row['status']),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    if (row['decisionReason'] != null)
                      Text(row['decisionReason'].toString()),
                    if (widget.admin && row['status'] == 'PENDING')
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton(
                          onPressed: () => _open(row),
                          child: const Text('Review'),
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

class LeaveRequestForm extends StatefulWidget {
  const LeaveRequestForm({super.key, required this.service, this.request});
  final AttendanceService service;
  final Map<String, dynamic>? request;
  @override
  State<LeaveRequestForm> createState() => _LeaveRequestFormState();
}

class _LeaveRequestFormState extends State<LeaveRequestForm> {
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
      title: Text(widget.request == null ? 'Request leave' : 'Review leave'),
    ),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (widget.request == null) ...[
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today),
              label: Text(displayDate(_date)),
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
                      if (value != null && mounted)
                        setState(() => _date = value);
                    },
            ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'FULL_DAY', label: Text('Full day')),
                ButtonSegment(value: 'HALF_DAY', label: Text('Half day')),
              ],
              selected: {_type},
              onSelectionChanged: _busy
                  ? null
                  : (s) => setState(() => _type = s.first),
            ),
          ] else ...[
            Text(
              widget.request!['name'].toString(),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              '${displayDate(widget.request!['date'])} • ${readableStatus(widget.request!['type'])}',
            ),
            const SizedBox(height: 12),
            Text(widget.request!['reason'].toString()),
          ],
          const SizedBox(height: 20),
          TextFormField(
            controller: _reason,
            maxLength: 500,
            decoration: InputDecoration(
              labelText: widget.request == null ? 'Reason' : 'Decision note',
            ),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Enter a reason' : null,
          ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 20),
          if (widget.request == null)
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'Sending…' : 'Send request'),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : () => _submit('REJECTED'),
                    child: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _busy ? null : () => _submit('APPROVED'),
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

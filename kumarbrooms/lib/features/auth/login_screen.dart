import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/routes.dart';
import '../../core/api/api_exception.dart';
import '../../shared/widgets/auth_layout.dart';
import 'auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.authService});
  final AuthService authService;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _pin = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _setup = false, _busy = false, _obscure = true;
  String? _error;
  @override
  void dispose() {
    for (final c in [_phone, _pin, _email, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = _setup
          ? await widget.authService.setupPin(
              email: _email.text,
              password: _password.text,
              phone: _phone.text,
              pin: _pin.text,
            )
          : await widget.authService.login(phone: _phone.text, pin: _pin.text);
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
        user.isAdmin ? AppRoutes.adminDashboard : AppRoutes.userDashboard,
        (_) => false,
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toggleSetup() => setState(() {
        _setup = !_setup;
        _error = null;
        _form.currentState?.reset();
      });

  // Admin-only actions sit behind one link so employees see just the sign-in.
  Future<void> _showAdminOptions() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.add_business_outlined),
              title: const Text('Create organization'),
              onTap: () => Navigator.pop(sheetContext, 'create'),
            ),
            ListTile(
              leading: const Icon(Icons.key_outlined),
              title: const Text('Set up PIN (existing admin)'),
              onTap: () => Navigator.pop(sheetContext, 'setup'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'create') {
      Navigator.of(context).pushNamed(AppRoutes.register);
    } else if (choice == 'setup') {
      _toggleSetup();
    }
  }

  @override
  Widget build(BuildContext context) => AuthLayout(
        title: _setup ? 'Set up admin PIN' : 'Kumar Brooms',
        subtitle: _setup ? 'Verify your existing admin account once.' : null,
        child: AutofillGroup(
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_setup) ...[
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Existing admin email',
                    ),
                    validator: (v) => v == null || !v.contains('@')
                        ? 'Enter your email'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Existing password',
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Enter your password' : null,
                  ),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.username],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(15),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Phone number',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: (v) => RegExp(r'^[0-9]{10,15}$').hasMatch(v ?? '')
                      ? null
                      : 'Enter 10–15 digits',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _pin,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  obscureText: _obscure,
                  autofillHints: const [AutofillHints.password],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: _setup ? 'New 6-digit PIN' : '6-digit PIN',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: 'Show or hide PIN',
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: (v) => RegExp(r'^[0-9]{6}$').hasMatch(v ?? '')
                      ? null
                      : 'Enter 6 digits',
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(
                      _error!,
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      _busy
                          ? 'Please wait…'
                          : _setup
                              ? 'Save PIN & sign in'
                              : 'Sign in',
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : (_setup ? _toggleSetup : _showAdminOptions),
                  child: Text(_setup ? 'Back to sign in' : 'Admin options'),
                ),
              ],
            ),
          ),
        ),
      );
}

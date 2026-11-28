import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/api/api_exception.dart';
import '../../core/utils/validators.dart';
import '../../shared/widgets/auth_layout.dart';
import 'auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.authService});
  final AuthService authService;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _orgCode = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscurePassword = true;
  bool _submitting = false;
  bool _employee = true;
  String? _error;

  @override
  void dispose() {
    _orgCode.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final user = await widget.authService.login(
        orgCode: _orgCode.text,
        email: _email.text,
        password: _password.text,
        employee: _employee,
      );
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
        user.isAdmin ? AppRoutes.adminDashboard : AppRoutes.userDashboard,
        (_) => false,
      );
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Welcome back',
      subtitle: 'Sign in to manage your Kumar Brooms workspace.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('Employee')),
                ButtonSegment(value: false, label: Text('Admin')),
              ],
              selected: {_employee},
              onSelectionChanged: _submitting
                  ? null
                  : (value) => setState(() {
                      _employee = value.first;
                      _email.clear();
                      _password.clear();
                      _error = null;
                      _formKey.currentState?.reset();
                    }),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _orgCode,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Organization code',
                prefixIcon: Icon(Icons.business_outlined),
              ),
              validator: (value) =>
                  Validators.required(value, 'Organization code'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              keyboardType: _employee
                  ? TextInputType.phone
                  : TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: _employee ? 'Phone number' : 'Email address',
                prefixIcon: Icon(
                  _employee ? Icons.phone_outlined : Icons.mail_outline,
                ),
              ),
              validator: _employee
                  ? (value) =>
                        RegExp(r'^[0-9]{10,15}$').hasMatch(value?.trim() ?? '')
                        ? null
                        : 'Enter 10–15 digits'
                  : Validators.email,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              obscureText: _obscurePassword,
              keyboardType: _employee
                  ? TextInputType.number
                  : TextInputType.visiblePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _login(),
              decoration: InputDecoration(
                labelText: _employee ? '6-digit PIN' : 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              validator: _employee
                  ? (value) => RegExp(r'^[0-9]{6}$').hasMatch(value ?? '')
                        ? null
                        : 'Enter your 6-digit PIN'
                  : Validators.password,
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _submitting ? null : _login,
              style: FilledButton.styleFrom(padding: const EdgeInsets.all(16)),
              child: _submitting
                  ? const SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Sign in'),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _submitting
                  ? null
                  : () => Navigator.of(context).pushNamed(AppRoutes.register),
              child: const Text('Create a new organization'),
            ),
          ],
        ),
      ),
    );
  }
}

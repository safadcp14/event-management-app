import 'package:flutter/material.dart';

import 'api_client.dart';

enum _AuthMode { login, register, reset }

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onSignedIn});
  final void Function(String token, Map<String, dynamic> user) onSignedIn;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _codeController = TextEditingController();
  final _api = ApiClient();

  _AuthMode _mode = _AuthMode.login;
  bool _codeSent = false;
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _switchMode(_AuthMode mode) {
    setState(() {
      _mode = mode;
      _codeSent = false;
      _error = null;
      _codeController.clear();
      _passwordController.clear();
      _confirmPasswordController.clear();
    });
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      switch (_mode) {
        case _AuthMode.login:
          await _login();
        case _AuthMode.register:
          if (_codeSent) {
            await _confirmRegister();
          } else {
            await _requestRegisterCode();
          }
        case _AuthMode.reset:
          if (_codeSent) {
            await _confirmReset();
          } else {
            await _requestResetCode();
          }
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not connect. Check the API address and try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _login() async {
    final result = await _api.post('auth/login/', body: {
      'email': _emailController.text.trim(),
      'password': _passwordController.text,
    }) as Map<String, dynamic>;
    widget.onSignedIn(result['token'] as String, result['user'] as Map<String, dynamic>);
  }

  Future<void> _requestRegisterCode() async {
    await _api.post('auth/register/request/', body: {'email': _emailController.text.trim()});
    if (mounted) setState(() => _codeSent = true);
  }

  Future<void> _confirmRegister() async {
    if (_passwordController.text != _confirmPasswordController.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    final result = await _api.post('auth/register/confirm/', body: {
      'email': _emailController.text.trim(),
      'code': _codeController.text.trim(),
      'password': _passwordController.text,
    }) as Map<String, dynamic>;
    widget.onSignedIn(result['token'] as String, result['user'] as Map<String, dynamic>);
  }

  Future<void> _requestResetCode() async {
    await _api.post('auth/password-reset/request/', body: {'email': _emailController.text.trim()});
    if (mounted) setState(() => _codeSent = true);
  }

  Future<void> _confirmReset() async {
    if (_passwordController.text != _confirmPasswordController.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    final result = await _api.post('auth/password-reset/confirm/', body: {
      'email': _emailController.text.trim(),
      'code': _codeController.text.trim(),
      'password': _passwordController.text,
    }) as Map<String, dynamic>;
    widget.onSignedIn(result['token'] as String, result['user'] as Map<String, dynamic>);
  }

  String get _title => switch (_mode) {
        _AuthMode.login => 'Sign in',
        _AuthMode.register => _codeSent ? 'Verify and create password' : 'Create customer account',
        _AuthMode.reset => _codeSent ? 'Set a new password' : 'Forgot password',
      };

  String get _subtitle => switch (_mode) {
        _AuthMode.login => 'Managers and customers sign in with email and password.',
        _AuthMode.register => _codeSent
            ? 'Enter the 6-digit code from your email, then choose a password.'
            : 'We’ll email a one-time code so you can set your password.',
        _AuthMode.reset => _codeSent
            ? 'Enter the 6-digit code from your email, then choose a new password.'
            : 'We’ll email a one-time code if an account exists for that address.',
      };

  String get _primaryLabel => switch (_mode) {
        _AuthMode.login => 'Sign in',
        _AuthMode.register => _codeSent ? 'Create account' : 'Send verification code',
        _AuthMode.reset => _codeSent ? 'Save new password' : 'Send reset code',
      };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final needsPassword = _mode == _AuthMode.login || _codeSent;
    final needsConfirm = (_mode == _AuthMode.register || _mode == _AuthMode.reset) && _codeSent;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 76,
                    width: 76,
                    decoration: BoxDecoration(color: colors.primary, borderRadius: BorderRadius.circular(24)),
                    child: const Icon(Icons.celebration_rounded, color: Colors.white, size: 38),
                  ),
                  const SizedBox(height: 30),
                  Text('Gather', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 34)),
                  const SizedBox(height: 8),
                  Text('Find the right space for your next celebration.', style: Theme.of(context).textTheme.bodyLarge),
                  const SizedBox(height: 32),
                  Text(_title, style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(_subtitle),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    enabled: !_loading && !_codeSent,
                    decoration: const InputDecoration(labelText: 'Email address', prefixIcon: Icon(Icons.mail_outline)),
                  ),
                  if (_codeSent) ...[
                    const SizedBox(height: 14),
                    TextField(
                      controller: _codeController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      enabled: !_loading,
                      decoration: const InputDecoration(labelText: '6-digit code', prefixIcon: Icon(Icons.pin_outlined)),
                    ),
                  ],
                  if (needsPassword) ...[
                    const SizedBox(height: 14),
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      enabled: !_loading,
                      autofillHints: [
                        if (_mode == _AuthMode.login) AutofillHints.password else AutofillHints.newPassword,
                      ],
                      decoration: InputDecoration(
                        labelText: _mode == _AuthMode.reset ? 'New password' : 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        ),
                      ),
                    ),
                  ],
                  if (needsConfirm) ...[
                    const SizedBox(height: 14),
                    TextField(
                      controller: _confirmPasswordController,
                      obscureText: _obscurePassword,
                      enabled: !_loading,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: const InputDecoration(
                        labelText: 'Confirm password',
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: colors.error)),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(_primaryLabel),
                  ),
                  const SizedBox(height: 8),
                  if (_mode == _AuthMode.login) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _loading ? null : () => _switchMode(_AuthMode.reset),
                        child: const Text('Forgot password?'),
                      ),
                    ),
                    Row(
                      children: [
                        const Text('New customer?'),
                        TextButton(
                          onPressed: _loading ? null : () => _switchMode(_AuthMode.register),
                          child: const Text('Create an account'),
                        ),
                      ],
                    ),
                  ] else ...[
                    if (_codeSent)
                      TextButton(
                        onPressed: _loading
                            ? null
                            : () => setState(() {
                                  _codeSent = false;
                                  _codeController.clear();
                                  _passwordController.clear();
                                  _confirmPasswordController.clear();
                                }),
                        child: const Text('Use a different email'),
                      ),
                    TextButton(
                      onPressed: _loading ? null : () => _switchMode(_AuthMode.login),
                      child: const Text('Back to sign in'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

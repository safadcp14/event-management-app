import 'package:flutter/material.dart';

import 'api_client.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onSignedIn});
  final void Function(String token, Map<String, dynamic> user) onSignedIn;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _api = ApiClient();
  bool _codeSent = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _requestCode() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _api.post('auth/email-otp/request/', body: {'email': _emailController.text.trim()});
      if (mounted) setState(() => _codeSent = true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not connect. Check the API address and try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyCode() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _api.post('auth/email-otp/verify/', body: {
        'email': _emailController.text.trim(),
        'code': _codeController.text.trim(),
      }) as Map<String, dynamic>;
      widget.onSignedIn(result['token'] as String, result['user'] as Map<String, dynamic>);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not connect. Check the API address and try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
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
                  Text(_codeSent ? 'Check your email' : 'Sign in with email', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(_codeSent
                      ? 'Enter the 6-digit code printed in the email (or runserver terminal during local development).'
                      : 'We’ll send you a one-time sign-in code.'),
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
                      decoration: const InputDecoration(labelText: '6-digit code', prefixIcon: Icon(Icons.lock_outline)),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: colors.error)),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _loading ? null : (_codeSent ? _verifyCode : _requestCode),
                    child: _loading
                        ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(_codeSent ? 'Verify and continue' : 'Send sign-in code'),
                  ),
                  if (_codeSent)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton(
                          onPressed: _loading ? null : _requestCode,
                          child: const Text('Resend code'),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: _loading
                              ? null
                              : () => setState(() {
                                    _codeSent = false;
                                    _codeController.clear();
                                  }),
                          child: const Text('Use a different email'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

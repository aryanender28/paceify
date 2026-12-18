import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/brand.dart';
import '../../widgets/notice_banner.dart';
import '../../widgets/primary_button.dart';
import 'forgot_password_screen.dart';

final emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

String? validateEmail(String? v) =>
    emailPattern.hasMatch(v?.trim() ?? '') ? null : 'Enter a valid email';

/// Sign in and create account on one screen (Stitch "Login" and "Create Account").
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _isRegister = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _switchMode() => setState(() {
        _isRegister = !_isRegister;
        _error = null;
        _formKey.currentState?.reset();
      });

  Future<void> _forgotPassword() async {
    final email = await ForgotPasswordScreen.open(context, _email.text);
    if (email != null && mounted) setState(() => _email.text = email);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final auth = context.read<AuthProvider>();
    try {
      if (_isRegister) {
        await auth.register(_name.text, _email.text, _password.text);
      } else {
        await auth.login(_email.text, _password.text);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.details);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notice = context.watch<AuthProvider>().notice;

    return PopScope(
      // From "Create account", back returns to sign in instead of leaving the app.
      canPop: !_isRegister,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_loading) _switchMode();
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _formKey,
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            if (_isRegister) ...[
                              IconButton(
                                tooltip: 'Back to sign in',
                                onPressed: _loading ? null : _switchMode,
                                icon: const Icon(Icons.arrow_back),
                              ),
                              const SizedBox(width: 4),
                            ],
                            const PaceifyWordmark(),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text('Find your pace.',
                                  textAlign: TextAlign.end,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall),
                            ),
                          ],
                        ),
                        const SizedBox(height: 40),
                        Semantics(
                          header: true,
                          child: Text(
                              _isRegister ? 'Create account' : 'Welcome back',
                              style: theme.textTheme.displaySmall),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _isRegister
                              ? 'Set up your personal workspace and plan days you can actually finish.'
                              : 'Pick up your daily plan where you left off.',
                          style: theme.textTheme.bodyMedium,
                        ),
                        if (notice != null && _error == null) ...[
                          const SizedBox(height: 16),
                          NoticeBanner(notice),
                        ],
                        const SizedBox(height: 28),
                        if (_isRegister) ...[
                          AppTextField(
                            controller: _name,
                            label: 'Full name',
                            textCapitalization: TextCapitalization.words,
                            autofillHints: const [AutofillHints.name],
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Enter your name'
                                : null,
                          ),
                          const SizedBox(height: 16),
                        ],
                        AppTextField(
                          controller: _email,
                          label: 'Email address',
                          hint: 'you@example.com',
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          validator: validateEmail,
                        ),
                        const SizedBox(height: 16),
                        AppTextField(
                          controller: _password,
                          label: 'Password',
                          hint: _isRegister
                              ? 'At least 8 characters'
                              : 'Enter your password',
                          obscureText: true,
                          textInputAction: _isRegister
                              ? TextInputAction.next
                              : TextInputAction.done,
                          autofillHints: [
                            _isRegister
                                ? AutofillHints.newPassword
                                : AutofillHints.password
                          ],
                          onSubmitted: _isRegister ? null : (_) => _submit(),
                          validator: (v) {
                            if (v == null || v.isEmpty) {
                              return 'Enter your password';
                            }
                            if (_isRegister && v.length < 8) {
                              return 'Use at least 8 characters';
                            }
                            if (_isRegister && v.length > 72) {
                              return 'Use at most 72 characters';
                            }
                            return null;
                          },
                        ),
                        if (_isRegister) ...[
                          const SizedBox(height: 16),
                          AppTextField(
                            controller: _confirm,
                            label: 'Confirm password',
                            obscureText: true,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submit(),
                            validator: (v) => v == _password.text
                                ? null
                                : 'Passwords do not match',
                          ),
                        ] else
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _loading ? null : _forgotPassword,
                              child: const Text('Forgot password?'),
                            ),
                          ),
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          NoticeBanner(_error!, isError: true),
                        ],
                        SizedBox(height: _isRegister ? 28 : 12),
                        PrimaryButton(
                          label: _isRegister ? 'Create account' : 'Sign in',
                          loading: _loading,
                          onPressed: _submit,
                        ),
                        const SizedBox(height: 28),
                        const Divider(),
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                                _isRegister
                                    ? 'Already have an account?'
                                    : 'New to Paceify?',
                                style: theme.textTheme.bodySmall),
                            TextButton(
                              onPressed: _loading ? null : _switchMode,
                              child: Text(
                                  _isRegister ? 'Log in' : 'Create account'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

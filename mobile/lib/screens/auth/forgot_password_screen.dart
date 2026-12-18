import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/feedback.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/brand.dart';
import '../../widgets/notice_banner.dart';
import '../../widgets/primary_button.dart';
import 'auth_screen.dart' show validateEmail;

enum _Step { email, code, done }

/// Email -> emailed one-time code + new password -> done. Pops with the email so the
/// sign-in form can be prefilled.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  final String initialEmail;

  static Future<String?> open(BuildContext context, String email) =>
      Navigator.of(context).push<String>(MaterialPageRoute(
          builder: (_) => ForgotPasswordScreen(initialEmail: email.trim())));

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

/// Codes are 8 letters/digits; the dash and case are optional when typing.
String? validateResetCode(String? v) => RegExp(r'^[A-Za-z0-9]{8}$')
        .hasMatch((v ?? '').replaceAll(RegExp(r'[\s-]'), ''))
    ? null
    : 'Enter the 8-character code from the email';

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  _Step _step = _Step.email;
  bool _loading = false;
  String? _error;
  String? _sentMessage;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await action();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.details);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sendCode({bool resend = false}) async {
    // A resend only needs the email; the code and password fields may still be empty.
    final ready = resend
        ? validateEmail(_email.text) == null
        : _formKey.currentState!.validate();
    if (!ready) return;
    await _run(() async {
      final message =
          await context.read<AuthProvider>().requestPasswordReset(_email.text);
      if (!mounted) return;
      setState(() {
        _sentMessage = message;
        _step = _Step.code;
      });
      if (resend) {
        showSnack(context, 'If the account exists, a new code is on its way.');
      }
    });
  }

  void _haveCode() {
    if (validateEmail(_email.text) != null) {
      _formKey.currentState!.validate();
      return;
    }
    setState(() {
      _error = null;
      _step = _Step.code;
    });
  }

  Future<void> _reset() async {
    if (!_formKey.currentState!.validate()) return;
    await _run(() async {
      await context
          .read<AuthProvider>()
          .resetPassword(_email.text, _code.text, _password.text);
      if (mounted) setState(() => _step = _Step.done);
    });
  }

  void _back() {
    if (_step == _Step.code && !_loading) {
      setState(() {
        _error = null;
        _step = _Step.email;
      });
    } else {
      Navigator.of(context)
          .pop(_step == _Step.done ? _email.text.trim() : null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (title, subtitle) = switch (_step) {
      _Step.email => (
          'Reset your password',
          "Enter the email you signed up with and we'll send you a code to set a new password."
        ),
      _Step.code => (
          'Check your email',
          _sentMessage ?? 'Enter the code we emailed to ${_email.text.trim()}.'
        ),
      _Step.done => (
          'Password updated',
          'Sign in with your new password. For your security, every device that was signed in has been signed out.'
        ),
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 12, 20, 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        onPressed: _back,
                        icon: const Icon(Icons.arrow_back),
                      ),
                      const SizedBox(width: 4),
                      const PaceifyWordmark(),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: Column(
                        key: ValueKey(_step),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 40),
                          if (_step == _Step.done) ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                width: 48,
                                height: 48,
                                decoration: const BoxDecoration(
                                    color: AppColors.successSoft,
                                    shape: BoxShape.circle),
                                child: const Icon(Icons.check,
                                    color: AppColors.success),
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],
                          Semantics(
                            header: true,
                            child: Text(title,
                                style: theme.textTheme.displaySmall),
                          ),
                          const SizedBox(height: 8),
                          Text(subtitle, style: theme.textTheme.bodyMedium),
                          const SizedBox(height: 28),
                          ..._fields(theme),
                          if (_error != null) ...[
                            const SizedBox(height: 16),
                            NoticeBanner(_error!, isError: true),
                          ],
                          const SizedBox(height: 24),
                          ..._actions(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _fields(ThemeData theme) => switch (_step) {
        _Step.email => [
            AppTextField(
              controller: _email,
              label: 'Email address',
              hint: 'you@example.com',
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.email],
              onSubmitted: (_) => _sendCode(),
              validator: validateEmail,
            ),
          ],
        _Step.code => [
            AppTextField(
              controller: _code,
              label: 'Reset code',
              hint: 'ABCD-EFGH',
              textCapitalization: TextCapitalization.characters,
              autofillHints: const [AutofillHints.oneTimeCode],
              validator: validateResetCode,
              helper: 'It expires 15 minutes after it was sent and works once.',
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _password,
              label: 'New password',
              hint: 'At least 8 characters',
              obscureText: true,
              autofillHints: const [AutofillHints.newPassword],
              validator: (v) {
                if (v == null || v.length < 8) {
                  return 'Use at least 8 characters';
                }
                if (v.length > 72) return 'Use at most 72 characters';
                return null;
              },
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _confirm,
              label: 'Confirm new password',
              obscureText: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _reset(),
              validator: (v) =>
                  v == _password.text ? null : 'Passwords do not match',
            ),
          ],
        _Step.done => const [],
      };

  List<Widget> _actions() => switch (_step) {
        _Step.email => [
            PrimaryButton(
                label: 'Send reset code',
                loading: _loading,
                onPressed: _sendCode),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _loading ? null : _haveCode,
              child: const Text('I already have a code'),
            ),
          ],
        _Step.code => [
            PrimaryButton(
                label: 'Reset password', loading: _loading, onPressed: _reset),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton(
                  onPressed: _loading ? null : () => _sendCode(resend: true),
                  child: const Text('Send a new code'),
                ),
                TextButton(
                  onPressed: _loading ? null : _back,
                  child: const Text('Use a different email'),
                ),
              ],
            ),
          ],
        _Step.done => [
            FilledButton(
                onPressed: _back, child: const Text('Back to sign in')),
          ],
      };
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import 'auth_repository.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  bool _codeSent = false;
  bool _requiresPassword = false;
  bool _loading = false;
  int _resendRemaining = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _emailController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _startResendTimer(int seconds) {
    _timer?.cancel();
    setState(() => _resendRemaining = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _resendRemaining <= 1) {
        timer.cancel();
        if (mounted) setState(() => _resendRemaining = 0);
      } else {
        setState(() => _resendRemaining--);
      }
    });
  }

  Future<void> _requestCode() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final delivery = await ref
          .read(authRepositoryProvider)
          .requestCode(_emailController.text.trim().toLowerCase());
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _requiresPassword = delivery.requiresPassword;
      });
      if (!delivery.requiresPassword) {
        _startResendTimer(delivery.resendAfter);
      }
    } on ApiException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError('Unable to send a login code. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyCode() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .verifyCode(
            _emailController.text.trim().toLowerCase(),
            _codeController.text,
          );
    } on ApiException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError('Unable to sign in. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 56,
                        height: 56,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.accent500,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outline,
                          ),
                        ),
                        child: Text(
                          'M',
                          style: GoogleFonts.unbounded(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'UCA Marketplace',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _codeSent
                          ? (_requiresPassword
                                ? 'Enter the admin password'
                                : 'Enter the code sent to your email')
                          : 'Sign in with your UCA email',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                    const SizedBox(height: 32),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'Email'),
                      enabled: !_loading && !_codeSent,
                      validator: (value) {
                        final email = value?.trim() ?? '';
                        final normalized = email.toLowerCase();
                        if (normalized == 'uca_marketplace_admin@admin.com' ||
                            normalized.endsWith('@ucentralasia.org')) {
                          return null;
                        }
                        return 'Use your @ucentralasia.org email';
                      },
                    ),
                    if (_codeSent) ...[
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _codeController,
                        enabled: !_loading,
                        autofocus: true,
                        obscureText: _requiresPassword,
                        keyboardType: _requiresPassword
                            ? TextInputType.visiblePassword
                            : TextInputType.number,
                        autofillHints: _requiresPassword
                            ? const [AutofillHints.password]
                            : const [AutofillHints.oneTimeCode],
                        inputFormatters: _requiresPassword
                            ? [LengthLimitingTextInputFormatter(128)]
                            : [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(6),
                              ],
                        decoration: InputDecoration(
                          labelText: _requiresPassword
                              ? 'Admin password'
                              : '6-digit code',
                        ),
                        validator: (value) {
                          if (_requiresPassword) {
                            return (value?.isNotEmpty ?? false)
                                ? null
                                : 'Enter the admin password';
                          }
                          return value?.length == 6
                              ? null
                              : 'Enter the 6-digit code';
                        },
                        onFieldSubmitted: (_) =>
                            _loading ? null : _verifyCode(),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _loading
                          ? null
                          : (_codeSent ? _verifyCode : _requestCode),
                      child: _loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              _codeSent
                                  ? (_requiresPassword
                                        ? 'Sign in'
                                        : 'Verify and sign in')
                                  : 'Send login code',
                            ),
                    ),
                    if (_codeSent && !_requiresPassword) ...[
                      TextButton(
                        onPressed: _loading || _resendRemaining > 0
                            ? null
                            : _requestCode,
                        child: Text(
                          _resendRemaining > 0
                              ? 'Resend in ${_resendRemaining}s'
                              : 'Resend code',
                        ),
                      ),
                      TextButton(
                        onPressed: _loading
                            ? null
                            : () {
                                _timer?.cancel();
                                _codeController.clear();
                                setState(() {
                                  _codeSent = false;
                                  _requiresPassword = false;
                                  _resendRemaining = 0;
                                });
                              },
                        child: const Text('Use a different email'),
                      ),
                    ] else if (_codeSent) ...[
                      TextButton(
                        onPressed: _loading
                            ? null
                            : () {
                                _codeController.clear();
                                setState(() {
                                  _codeSent = false;
                                  _requiresPassword = false;
                                });
                              },
                        child: const Text('Use a different email'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

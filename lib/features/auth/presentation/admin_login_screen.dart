import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/admin_env.dart';
import '../../../core/theme/admin_theme.dart';
import '../../../core/utils/validators.dart';
import 'admin_auth_controller.dart';

/// Two-step Admin login screen:
/// 1. Email + password (`POST /admin/auth/login`)
/// 2. 6-digit TOTP MFA (`POST /admin/auth/mfa/verify`)
class AdminLoginScreen extends ConsumerStatefulWidget {
  const AdminLoginScreen({super.key, this.idleReason = false});

  final bool idleReason;

  @override
  ConsumerState<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends ConsumerState<AdminLoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _totpController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _totpController.dispose();
    super.dispose();
  }

  bool get _credentialsValid =>
      AdminValidators.email(_emailController.text) == null &&
      AdminValidators.password(_passwordController.text) == null;

  bool get _totpValid => AdminValidators.totpCode(_totpController.text) == null;

  Future<void> _submitCredentials() async {
    if (!_credentialsValid) return;
    await ref.read(adminAuthControllerProvider.notifier).submitCredentials(
          email: _emailController.text,
          password: _passwordController.text,
        );
    _passwordController.clear();
  }

  Future<void> _submitTotp() async {
    if (!_totpValid) return;
    final ok = await ref
        .read(adminAuthControllerProvider.notifier)
        .verifyTotp(_totpController.text);
    if (!ok) _totpController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(adminAuthControllerProvider);
    final scheme = Theme.of(context).colorScheme;
    final showIdleBanner = widget.idleReason || auth.signedOutForInactivity;

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AdminSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(AdminSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.admin_panel_settings_outlined,
                          size: 32,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: AdminSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'VOICE Sadhana Admin',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              Text(
                                'Developer Console (MFA Required)',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AdminSpacing.lg),
                    if (showIdleBanner) ...[
                      _Banner(
                        icon: Icons.schedule_outlined,
                        color: const Color(0xFFFFF3E0),
                        textColor: const Color(0xFFE65100),
                        message: 'Signed out for inactivity (15 minutes). Please sign in again.',
                      ),
                      const SizedBox(height: AdminSpacing.md),
                    ],
                    if (auth.errorMessage != null) ...[
                      _Banner(
                        icon: auth.isLockedOut
                            ? Icons.lock_outline
                            : Icons.error_outline,
                        color: scheme.errorContainer,
                        textColor: scheme.onErrorContainer,
                        message: auth.errorMessage!,
                      ),
                      const SizedBox(height: AdminSpacing.md),
                    ],
                    if (auth.step == AdminLoginStep.credentials) ...[
                      TextField(
                        controller: _emailController,
                        enabled: !auth.isSubmitting && !auth.isLockedOut,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const <String>[AutofillHints.email],
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _submitCredentials(),
                        decoration: InputDecoration(
                          labelText: 'Admin Email',
                          errorText: auth.fieldErrors['email'],
                          prefixIcon: const Icon(Icons.email_outlined),
                        ),
                      ),
                      const SizedBox(height: AdminSpacing.md),
                      TextField(
                        controller: _passwordController,
                        enabled: !auth.isSubmitting && !auth.isLockedOut,
                        obscureText: _obscurePassword,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _submitCredentials(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          errorText: auth.fieldErrors['password'],
                          prefixIcon: const Icon(Icons.key_outlined),
                          suffixIcon: IconButton(
                            tooltip: _obscurePassword
                                ? 'Show password'
                                : 'Hide password',
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AdminSpacing.lg),
                      FilledButton(
                        onPressed: (!auth.isSubmitting &&
                                !auth.isLockedOut &&
                                _credentialsValid)
                            ? _submitCredentials
                            : null,
                        child: auth.isSubmitting
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Continue to MFA'),
                      ),
                    ] else ...[
                      Text(
                        'Enter the 6-digit code from your authenticator app.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AdminSpacing.md),
                      TextField(
                        controller: _totpController,
                        enabled: !auth.isSubmitting && !auth.isLockedOut,
                        keyboardType: TextInputType.number,
                        autofocus: true,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _submitTotp(),
                        decoration: InputDecoration(
                          labelText: '6-digit TOTP Code',
                          errorText: auth.fieldErrors['totpCode'],
                          prefixIcon: const Icon(Icons.security_outlined),
                        ),
                      ),
                      const SizedBox(height: AdminSpacing.lg),
                      FilledButton(
                        onPressed: (!auth.isSubmitting &&
                                !auth.isLockedOut &&
                                _totpValid)
                            ? _submitTotp
                            : null,
                        child: auth.isSubmitting
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Verify & Sign In'),
                      ),
                      const SizedBox(height: AdminSpacing.xs),
                      TextButton(
                        onPressed: auth.isSubmitting
                            ? null
                            : () => ref
                                .read(adminAuthControllerProvider.notifier)
                                .backToCredentials(),
                        child: const Text('Back to email & password'),
                      ),
                    ],
                    if (AdminEnv.useMock) ...[
                      const SizedBox(height: AdminSpacing.md),
                      Text(
                        'Mock mode active (USE_MOCK=true): any valid email + '
                        'password (≥8 chars), TOTP code 123456. Tokens stay in '
                        'memory only.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                        textAlign: TextAlign.center,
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

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.color,
    required this.textColor,
    required this.message,
  });

  final IconData icon;
  final Color color;
  final Color textColor;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AdminSpacing.sm),
          child: Row(
            children: [
              Icon(icon, size: 18, color: textColor),
              const SizedBox(width: AdminSpacing.xs),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: textColor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

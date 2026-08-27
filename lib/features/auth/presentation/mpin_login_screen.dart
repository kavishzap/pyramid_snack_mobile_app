import 'package:flutter/material.dart';

import '../../../app.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/mpin_input.dart';
import 'widgets/auth_layout.dart';

class MpinLoginScreen extends StatefulWidget {
  const MpinLoginScreen({super.key});

  @override
  State<MpinLoginScreen> createState() => _MpinLoginScreenState();
}

class _MpinLoginScreenState extends State<MpinLoginScreen> {
  final _mpinController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;
  String? _displayEmail;

  @override
  void initState() {
    super.initState();
    _mpinController.addListener(() => setState(() {}));
    _loadUserInfo();
  }

  Future<void> _loadUserInfo() async {
    final authService = context.authService;
    final email = authService.userEmail ?? await authService.savedEmail();

    if (!mounted) return;
    setState(() => _displayEmail = email);
  }

  @override
  void dispose() {
    _mpinController.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_mpinController.text.length != 4) {
      setState(() => _errorMessage = 'MPIN must be 4 digits');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authService = context.authService;
      final mpinService = context.mpinService;

      final userId = authService.userId ?? await authService.savedUserId();

      if (userId == null) {
        if (!mounted) return;
        context.goToLogin();
        return;
      }

      final isValid = await mpinService.verifyMpin(
        userId,
        _mpinController.text,
      );

      if (!mounted) return;

      if (!isValid) {
        setState(() {
          _errorMessage = 'Incorrect MPIN. Please try again.';
          _mpinController.clear();
        });
        return;
      }

      final sessionValid = await authService.ensureValidSession();

      if (!mounted) return;

      if (sessionValid) {
        try {
          await authService.glAccountsService.syncForCurrentTenant();
        } catch (_) {}
        if (!mounted) return;
        context.goToHome();
      } else {
        setState(() {
          _errorMessage =
              'Your session expired. Sign in with your password to continue.';
        });
        await Future<void>.delayed(const Duration(milliseconds: 1200));
        if (!mounted) return;
        context.goToLogin();
      }
    } catch (_) {
      setState(() {
        _errorMessage = 'Something went wrong. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _forgotMpin() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      context.appSession.lock();

      final authService = context.authService;
      final mpinService = context.mpinService;
      final userId = authService.userId ?? await authService.savedUserId();

      if (userId != null) {
        await mpinService.clearMpin(userId);
        await mpinService.clearPendingMpin();
      }

      await authService.signOut(clearLocalUser: false);

      if (!mounted) return;
      context.goToLogin();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not reset MPIN. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _switchAccount() async {
    context.appSession.lock();
    await context.authService.signOut(clearLocalUser: true);
    if (!mounted) return;
    context.goToLogin();
  }

  @override
  Widget build(BuildContext context) {
    return AuthScreenShell(
      cardBuilder: (compact) {
        final theme = Theme.of(context);
        final email = _displayEmail;

        return AuthCard(
          compact: compact,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Welcome back',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontSize: compact ? 22 : 26,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Enter your 4-digit MPIN to continue.',
                style: theme.textTheme.bodyMedium,
              ),
              if (email != null) ...[
                const SizedBox(height: 14),
                _EmailChip(email: email),
              ],
              SizedBox(height: compact ? 20 : 28),
              MpinInput(
                controller: _mpinController,
                autofocus: true,
                compact: compact,
                onCompleted: _verify,
              ),
              if (_errorMessage != null) ...[
                SizedBox(height: compact ? 14 : 18),
                AuthErrorBanner(message: _errorMessage!),
              ],
              SizedBox(height: compact ? 20 : 28),
              AppButton(
                label: 'Unlock',
                icon: Icons.lock_open_rounded,
                height: compact ? 48 : 52,
                isLoading: _isLoading,
                onPressed: _verify,
                isEnabled: _mpinController.text.length == 4,
              ),
              SizedBox(height: compact ? 8 : 12),
              TextButton(
                onPressed: _isLoading ? null : _forgotMpin,
                child: const Text('Forgot MPIN?'),
              ),
              TextButton(
                onPressed: _isLoading ? null : _switchAccount,
                child: const Text('Use a different account'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EmailChip extends StatelessWidget {
  const _EmailChip({required this.email});

  final String email;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.person_outline_rounded,
            size: 16,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              email,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

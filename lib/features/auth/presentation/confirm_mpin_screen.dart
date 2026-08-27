import 'package:flutter/material.dart';

import '../../../app.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/mpin_input.dart';
import 'widgets/auth_layout.dart';

class ConfirmMpinScreen extends StatefulWidget {
  const ConfirmMpinScreen({super.key, this.pendingMpin});

  /// The MPIN entered on the create screen, passed via the router.
  final String? pendingMpin;

  @override
  State<ConfirmMpinScreen> createState() => _ConfirmMpinScreenState();
}

class _ConfirmMpinScreenState extends State<ConfirmMpinScreen> {
  final _mpinController = TextEditingController();

  String? _errorMessage;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _mpinController.addListener(() => setState(() {}));

    // No pending MPIN means this screen was reached directly — start over.
    if (widget.pendingMpin == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.goToCreateMpin();
      });
    }
  }

  @override
  void dispose() {
    _mpinController.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final pending = widget.pendingMpin;
    if (pending == null) return;

    final error = AuthValidators.confirmMpin(_mpinController.text, pending);

    if (error != null) {
      setState(() {
        _errorMessage = error;
        _mpinController.clear();
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final userId = context.authService.userId;
      if (userId == null) {
        setState(() => _errorMessage = 'Session expired. Please sign in again.');
        return;
      }

      final mpinService = context.mpinService;
      final authService = context.authService;
      await mpinService.saveMpin(userId, _mpinController.text);
      await mpinService.clearPendingMpin();

      final email = authService.userEmail;
      if (email != null) {
        await authService.localUserService.saveUser(
          userId: userId,
          email: email,
        );
      }

      if (!mounted) return;
      context.goToHome();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not save MPIN. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.pendingMpin == null) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return AuthScreenShell(
      cardBuilder: (compact) {
        final theme = Theme.of(context);

        return AuthCard(
          compact: compact,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  tooltip: 'Back',
                  onPressed: _isLoading ? null : () => context.goToCreateMpin(),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
              ),
              Text(
                'Confirm your MPIN',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontSize: compact ? 22 : 26,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Re-enter your 4-digit PIN to confirm.',
                style: theme.textTheme.bodyMedium,
              ),
              SizedBox(height: compact ? 20 : 28),
              MpinInput(
                controller: _mpinController,
                autofocus: true,
                compact: compact,
                onCompleted: _confirm,
              ),
              if (_errorMessage != null) ...[
                SizedBox(height: compact ? 14 : 18),
                AuthErrorBanner(message: _errorMessage!),
              ],
              SizedBox(height: compact ? 20 : 28),
              AppButton(
                label: 'Confirm MPIN',
                icon: Icons.check_rounded,
                height: compact ? 48 : 52,
                isLoading: _isLoading,
                onPressed: _confirm,
                isEnabled: _mpinController.text.length == 4,
              ),
            ],
          ),
        );
      },
    );
  }
}

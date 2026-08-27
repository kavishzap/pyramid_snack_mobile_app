import 'package:flutter/material.dart';

import '../../../app.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/mpin_input.dart';
import 'widgets/auth_layout.dart';

class CreateMpinScreen extends StatefulWidget {
  const CreateMpinScreen({super.key});

  @override
  State<CreateMpinScreen> createState() => _CreateMpinScreenState();
}

class _CreateMpinScreenState extends State<CreateMpinScreen> {
  final _mpinController = TextEditingController();
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _mpinController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _mpinController.dispose();
    super.dispose();
  }

  void _continue() {
    final error = AuthValidators.mpin(_mpinController.text);
    if (error != null) {
      setState(() => _errorMessage = error);
      return;
    }

    setState(() => _errorMessage = null);
    context.goToConfirmMpin(_mpinController.text);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScreenShell(
      cardBuilder: (compact) {
        final theme = Theme.of(context);

        return AuthCard(
          compact: compact,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Set your MPIN',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontSize: compact ? 22 : 26,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Create a 4-digit PIN for quick and secure access.',
                style: theme.textTheme.bodyMedium,
              ),
              SizedBox(height: compact ? 20 : 28),
              MpinInput(
                controller: _mpinController,
                autofocus: true,
                compact: compact,
                onCompleted: _continue,
              ),
              if (_errorMessage != null) ...[
                SizedBox(height: compact ? 14 : 18),
                AuthErrorBanner(message: _errorMessage!),
              ],
              SizedBox(height: compact ? 20 : 28),
              AppButton(
                label: 'Continue',
                icon: Icons.arrow_forward_rounded,
                height: compact ? 48 : 52,
                onPressed: _continue,
                isEnabled: _mpinController.text.length == 4,
              ),
            ],
          ),
        );
      },
    );
  }
}

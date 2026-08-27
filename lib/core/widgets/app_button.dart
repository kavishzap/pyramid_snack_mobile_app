import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

enum AppButtonVariant { primary, secondary, outline, success, danger }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.isEnabled = true,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.fullWidth = true,
    this.height = 52,
    this.dense = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isEnabled;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool fullWidth;
  final double height;
  final bool dense;

  bool get _enabled => isEnabled && !isLoading && onPressed != null;

  ButtonStyle _materialStyle({
    required Color background,
    required Color foreground,
    Color? disabledBackground,
    BorderSide? side,
  }) {
    return ButtonStyle(
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return disabledBackground ?? AppColors.disabled;
        }
        return background;
      }),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return AppColors.disabledText;
        }
        return foreground;
      }),
      minimumSize: WidgetStateProperty.all(
        Size(fullWidth ? double.infinity : 0, height),
      ),
      fixedSize: WidgetStateProperty.all(
        Size(fullWidth ? double.infinity : 0, height),
      ),
      padding: WidgetStateProperty.all(
        EdgeInsets.symmetric(horizontal: dense ? 10 : 16),
      ),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      elevation: WidgetStateProperty.all(0),
      side: side == null ? null : WidgetStateProperty.all(side),
      shape: WidgetStateProperty.all(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final child = _buildChild();

    Widget button;
    switch (variant) {
      case AppButtonVariant.primary:
        button = _PrimaryButton(
          onPressed: _enabled ? onPressed : null,
          height: height,
          child: child,
        );
      case AppButtonVariant.secondary:
        button = ElevatedButton(
          onPressed: _enabled ? onPressed : null,
          style: _materialStyle(
            background: AppColors.primary,
            foreground: AppColors.onPrimary,
          ),
          child: child,
        );
      case AppButtonVariant.outline:
        button = OutlinedButton(
          onPressed: _enabled ? onPressed : null,
          style: _materialStyle(
            background: Colors.transparent,
            foreground: AppColors.textPrimary,
            side: const BorderSide(color: AppColors.borderStrong),
          ),
          child: child,
        );
      case AppButtonVariant.success:
        button = FilledButton(
          onPressed: _enabled ? onPressed : null,
          style: _materialStyle(
            background: AppColors.success,
            foreground: AppColors.onSuccess,
          ),
          child: child,
        );
      case AppButtonVariant.danger:
        button = OutlinedButton(
          onPressed: _enabled ? onPressed : null,
          style: _materialStyle(
            background: Colors.transparent,
            foreground: AppColors.error,
            side: BorderSide(
              color: AppColors.error.withValues(alpha: 0.45),
            ),
          ),
          child: child,
        );
    }

    if (!fullWidth) return button;

    return button;
  }

  Widget _buildChild() {
    if (isLoading) {
      return SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: variant == AppButtonVariant.outline ||
                  variant == AppButtonVariant.danger
              ? AppColors.accent
              : Colors.white,
        ),
      );
    }

    final fontSize = dense ? 14.0 : 17.0;
    final iconSize = dense ? 18.0 : 20.0;

    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
    );

    if (icon == null) return text;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: iconSize),
        SizedBox(width: dense ? 6 : 8),
        Flexible(child: text),
      ],
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.onPressed,
    required this.height,
    required this.child,
  });

  final VoidCallback? onPressed;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: enabled ? AppColors.accentGradient : null,
            color: enabled ? null : AppColors.disabled,
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: AppColors.accent.withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: DefaultTextStyle(
              style: TextStyle(
                color: enabled ? AppColors.onAccent : AppColors.disabledText,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
              child: IconTheme(
                data: IconThemeData(
                  color: enabled ? AppColors.onAccent : AppColors.disabledText,
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

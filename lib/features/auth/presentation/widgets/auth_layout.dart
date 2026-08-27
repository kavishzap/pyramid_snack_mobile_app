import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_brand_logo.dart';

class AuthScreenShell extends StatelessWidget {
  const AuthScreenShell({super.key, required this.cardBuilder});

  final Widget Function(bool compact) cardBuilder;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height;
    final useSplitLayout = isLandscape && size.width >= 700;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const AuthBackdrop(),
          SafeArea(
            child: useSplitLayout
                ? _SplitLayout(card: cardBuilder(true))
                : _StackedLayout(
                    compact: isLandscape,
                    card: cardBuilder(isLandscape),
                  ),
          ),
        ],
      ),
    );
  }
}

class _StackedLayout extends StatelessWidget {
  const _StackedLayout({required this.compact, required this.card});

  final bool compact;
  final Widget card;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, compact ? 8 : 12, 20, 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight - (compact ? 28 : 32),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppBrandLogo(
                      size: compact ? 52 : 68,
                      borderRadius: compact ? 14 : 16,
                    ),
                    SizedBox(height: compact ? 16 : 28),
                    card,
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SplitLayout extends StatelessWidget {
  const _SplitLayout({required this.card});

  final Widget card;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
      child: Row(
        children: [
          const Expanded(flex: 4, child: AuthBrandHero()),
          const SizedBox(width: 24),
          Expanded(
            flex: 6,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SingleChildScrollView(child: card),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AuthBrandHero extends StatelessWidget {
  const AuthBrandHero({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const AppBrandLogo(size: 92, borderRadius: 22),
        const SizedBox(height: 20),
        Text(
          'Lokal POS',
          style: theme.textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 260),
          child: Text(
            'Restaurant ordering made simple',
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

class AuthCard extends StatelessWidget {
  const AuthCard({
    super.key,
    required this.child,
    this.compact = false,
  });

  final Widget child;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(compact ? 22 : 28),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.07),
            blurRadius: 32,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          compact ? 20 : 28,
          24,
          compact ? 18 : 24,
        ),
        child: child,
      ),
    );
  }
}

class AuthBackdrop extends StatelessWidget {
  const AuthBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: Stack(
        children: [
          Positioned.fill(child: ColoredBox(color: AppColors.background)),
          Positioned(
            top: -90,
            right: -70,
            child: _GlowCircle(size: 260, color: Color(0x24E85D04)),
          ),
          Positioned(
            top: 180,
            left: -100,
            child: _GlowCircle(size: 220, color: Color(0x1A16A34A)),
          ),
          Positioned(
            bottom: -60,
            right: 40,
            child: _GlowCircle(size: 160, color: Color(0x142563EB)),
          ),
        ],
      ),
    );
  }
}

class _GlowCircle extends StatelessWidget {
  const _GlowCircle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
      ),
    );
  }
}

class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.errorSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AppColors.error,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.error,
                fontSize: 14,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

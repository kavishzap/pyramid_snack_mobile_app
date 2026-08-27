import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app.dart';
import '../../../core/router/app_router.dart';
import '../../../core/widgets/app_brand_logo.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await Future<void>.delayed(const Duration(milliseconds: 1200));

    if (!mounted) return;

    final authService = context.authService;
    final mpinService = context.mpinService;

    await authService.ensureValidSession();

    if (authService.isAuthenticated) {
      try {
        await authService.glAccountsService.syncForCurrentTenant();
      } catch (_) {}
    }

    if (!mounted) return;

    final rememberedUserId = await authService.savedUserId();
    final userId = authService.userId ?? rememberedUserId;

    if (userId == null) {
      context.go(AppRouter.login);
      return;
    }

    final hasMpin = await mpinService.hasMpin(userId);

    if (!mounted) return;

    if (!hasMpin) {
      if (authService.isAuthenticated) {
        context.go(AppRouter.createMpin);
      } else {
        context.go(AppRouter.login);
      }
      return;
    }

    if (!mounted) return;
    context.go(AppRouter.mpinLogin);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const AppBrandLogo(size: 112, borderRadius: 24),
            const SizedBox(height: 24),
            Text(
              'Lokal POS',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Restaurant ordering made simple',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 48),
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ],
        ),
      ),
    );
  }
}

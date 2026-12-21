import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app.dart';
import '../../menu/presentation/bloc/cart_cubit.dart';
import '../../../core/printing/print_helper.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_decorations.dart';
import '../../../core/widgets/app_brand_logo.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isLoggingOut = false;

  void _startOrder(BuildContext context) {
    final cart = context.read<CartCubit>();
    if (cart.state.isEditingOrder) {
      cart.clearCart();
    }
    context.goToMenuPeriod();
  }
  bool _headerLoaded = false;
  String? _restaurantName;
  String? _email;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_headerLoaded) {
      _headerLoaded = true;
      _loadHeader();
    }
  }

  Future<void> _loadHeader() async {
    final company = await context.companyService.getCachedCompany();
    final email =
        context.authService.userEmail ?? await context.authService.savedEmail();

    if (!mounted) return;
    setState(() {
      _restaurantName = company?.companyUsername.trim();
      _email = email;
    });
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('Log out?'),
          content: const Text(
            'You will need to sign in again to access the app.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
              ),
              child: const Text('Log out'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;
    await _logout();
  }

  Future<void> _logout() async {
    setState(() => _isLoggingOut = true);

    try {
      final userId = context.authService.userId;
      final mpinService = context.mpinService;
      context.appSession.lock();

      await context.authService.signOut(clearLocalUser: true);

      if (userId != null) {
        await mpinService.clearMpin(userId);
        await mpinService.clearPendingMpin();
      }

      if (!mounted) return;
      context.goToLogin();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not sign out. Please try again.')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoggingOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height;
    final useGrid = isLandscape && size.width >= 700;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            useGrid ? 28 : 20,
            12,
            useGrid ? 28 : 20,
            16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DashboardHeader(
                restaurantName: (_restaurantName?.isNotEmpty ?? false)
                    ? _restaurantName!
                    : 'Lokal POS',
                email: _email,
                isLoggingOut: _isLoggingOut,
                compact: isLandscape,
                onOpenDrawer: () => openCashDrawer(context),
                onLogout: _confirmLogout,
              ),
              SizedBox(height: useGrid ? 20 : 24),
              Text(
                'Dashboard',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontSize: isLandscape ? 22 : 26,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Choose a section to get started',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              SizedBox(height: useGrid ? 16 : 22),
              Expanded(
                child: useGrid
                    ? _LandscapeActions(
                        onStartOrder: () => _startOrder(context),
                        onViewOrders: () => context.goToOrders(),
                      )
                    : _PortraitActions(
                        compact: isLandscape,
                        onStartOrder: () => _startOrder(context),
                        onViewOrders: () => context.goToOrders(),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({
    required this.restaurantName,
    required this.isLoggingOut,
    required this.compact,
    required this.onOpenDrawer,
    required this.onLogout,
    this.email,
  });

  final String restaurantName;
  final String? email;
  final bool isLoggingOut;
  final bool compact;
  final VoidCallback onOpenDrawer;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: AppDecorations.card(radius: 22),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: compact ? 12 : 14,
        ),
        child: Row(
          children: [
            AppBrandLogo(size: compact ? 40 : 48, borderRadius: 12),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    restaurantName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    email ?? 'Staff workspace',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            _HeaderAction(
              tooltip: 'Open cash drawer',
              icon: Icons.point_of_sale_outlined,
              onPressed: isLoggingOut ? null : onOpenDrawer,
            ),
            const SizedBox(width: 8),
            _HeaderAction(
              tooltip: 'Log out',
              icon: Icons.logout_rounded,
              color: AppColors.error,
              background: AppColors.errorSoft,
              onPressed: isLoggingOut ? null : onLogout,
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.color = AppColors.textPrimary,
    this.background = AppColors.surfaceMuted,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: background,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(icon, size: 20, color: color),
          ),
        ),
      ),
    );
  }
}

class _PortraitActions extends StatelessWidget {
  const _PortraitActions({
    required this.compact,
    required this.onStartOrder,
    required this.onViewOrders,
  });

  final bool compact;
  final VoidCallback onStartOrder;
  final VoidCallback onViewOrders;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: _ActionCard(
            title: 'Start Order',
            subtitle: 'Create a new customer order',
            icon: Icons.add_shopping_cart_rounded,
            iconBackground: AppColors.accentSoft,
            iconColor: AppColors.accent,
            featured: true,
            vertical: true,
            onTap: onStartOrder,
          ),
        ),
        SizedBox(height: compact ? 12 : 14),
        Expanded(
          child: _ActionCard(
            title: 'View Orders',
            subtitle: 'Browse and manage existing orders',
            icon: Icons.receipt_long_rounded,
            iconBackground: AppColors.infoSoft,
            iconColor: AppColors.info,
            vertical: true,
            onTap: onViewOrders,
          ),
        ),
      ],
    );
  }
}

class _LandscapeActions extends StatelessWidget {
  const _LandscapeActions({
    required this.onStartOrder,
    required this.onViewOrders,
  });

  final VoidCallback onStartOrder;
  final VoidCallback onViewOrders;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _ActionCard(
            title: 'Start Order',
            subtitle: 'Create a new customer order',
            icon: Icons.add_shopping_cart_rounded,
            iconBackground: AppColors.accentSoft,
            iconColor: AppColors.accent,
            featured: true,
            vertical: true,
            onTap: onStartOrder,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _ActionCard(
            title: 'View Orders',
            subtitle: 'Browse and manage existing orders',
            icon: Icons.receipt_long_rounded,
            iconBackground: AppColors.infoSoft,
            iconColor: AppColors.info,
            vertical: true,
            onTap: onViewOrders,
          ),
        ),
      ],
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.onTap,
    this.featured = false,
    this.vertical = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final VoidCallback onTap;
  final bool featured;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Ink(
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: featured
                  ? AppColors.accent.withValues(alpha: 0.28)
                  : AppColors.border,
            ),
            boxShadow: [
              BoxShadow(
                color: (featured ? AppColors.accent : AppColors.primary)
                    .withValues(alpha: featured ? 0.10 : 0.06),
                blurRadius: featured ? 24 : 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          padding: EdgeInsets.symmetric(
            horizontal: vertical ? 24 : 18,
            vertical: vertical ? 24 : 18,
          ),
          child: vertical
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _IconBadge(
                      icon: icon,
                      iconBackground: iconBackground,
                      iconColor: iconColor,
                      large: true,
                    ),
                    const SizedBox(height: 18),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 18),
                    _GoHint(color: iconColor, background: iconBackground),
                  ],
                )
              : Row(
                  children: [
                    _IconBadge(
                      icon: icon,
                      iconBackground: iconBackground,
                      iconColor: iconColor,
                      large: true,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            style: theme.textTheme.bodyMedium,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    _GoHint(color: iconColor, background: iconBackground),
                  ],
                ),
        ),
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    this.large = false,
  });

  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final size = large ? 64.0 : 48.0;
    return Container(
      width: size,
      height: size,
      decoration: AppDecorations.iconTile(iconBackground, radius: 18),
      child: Icon(icon, size: large ? 30 : 24, color: iconColor),
    );
  }
}

class _GoHint extends StatelessWidget {
  const _GoHint({required this.color, required this.background});

  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: background,
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.arrow_forward_rounded, size: 18, color: color),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../../app.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_decorations.dart';
import '../../data/models/menu_period.dart';

class MenuPeriodPage extends StatelessWidget {
  const MenuPeriodPage({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height;
    final useGrid = isLandscape && size.width >= 700;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Start Order'),
        backgroundColor: AppColors.background,
      ),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            useGrid ? 28 : 20,
            8,
            useGrid ? 28 : 20,
            16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Choose a menu',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontSize: isLandscape ? 22 : 26,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Only items available for that period will be shown.',
                style: theme.textTheme.bodyMedium,
              ),
              SizedBox(height: useGrid ? 16 : 22),
              Expanded(
                child: useGrid
                    ? Row(
                        children: [
                          for (var i = 0; i < MenuPeriod.values.length; i++) ...[
                            if (i > 0) const SizedBox(width: 16),
                            Expanded(
                              child: _PeriodCard(
                                period: MenuPeriod.values[i],
                                onTap: () => context.goToMenu(MenuPeriod.values[i]),
                              ),
                            ),
                          ],
                        ],
                      )
                    : Column(
                        children: [
                          for (var i = 0; i < MenuPeriod.values.length; i++) ...[
                            if (i > 0) const SizedBox(height: 14),
                            Expanded(
                              child: _PeriodCard(
                                period: MenuPeriod.values[i],
                                onTap: () =>
                                    context.goToMenu(MenuPeriod.values[i]),
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PeriodCard extends StatelessWidget {
  const _PeriodCard({required this.period, required this.onTap});

  final MenuPeriod period;
  final VoidCallback onTap;

  Color get _iconColor {
    switch (period) {
      case MenuPeriod.day:
        return AppColors.accent;
      case MenuPeriod.night:
        return AppColors.info;
      case MenuPeriod.happyHour:
        return AppColors.kitchen;
    }
  }

  Color get _iconBackground {
    switch (period) {
      case MenuPeriod.day:
        return AppColors.accentSoft;
      case MenuPeriod.night:
        return AppColors.infoSoft;
      case MenuPeriod.happyHour:
        return AppColors.kitchenSoft;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Ink(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _iconColor.withValues(alpha: 0.22)),
            boxShadow: [
              BoxShadow(
                color: _iconColor.withValues(alpha: 0.08),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: AppDecorations.iconTile(_iconBackground, radius: 16),
                child: Icon(period.icon, size: 28, color: _iconColor),
              ),
              const Spacer(),
              Text(period.label, style: theme.textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                period.subtitle,
                style: theme.textTheme.bodyMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 16),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _iconBackground,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 18,
                  color: _iconColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

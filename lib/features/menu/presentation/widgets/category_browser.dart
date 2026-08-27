import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/bol_menu_config.dart';
import '../../data/models/category_model.dart';
import '../bloc/menu_cubit.dart';
import '../bloc/menu_state.dart';
import 'bol_flow.dart';

class CategoryBrowser extends StatelessWidget {
  const CategoryBrowser({
    super.key,
    required this.state,
    this.vertical = false,
  });

  final MenuState state;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final categories = state.menuCategories;
    if (categories.isEmpty) return const SizedBox.shrink();

    if (vertical) {
      return _CategoryRail(state: state, categories: categories);
    }
    return _CategoryChips(state: state, categories: categories);
  }
}

class _CategoryChips extends StatelessWidget {
  const _CategoryChips({required this.state, required this.categories});

  final MenuState state;
  final List<CategoryModel> categories;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: categories.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            return _Chip(
              label: 'All',
              count: state.totalVisibleCount,
              selected: state.selectedCategory == allCategoryId,
              onTap: () =>
                  context.read<MenuCubit>().selectCategory(allCategoryId),
            );
          }

          final category = categories[index - 1];
          return _Chip(
            label: category.categoryName,
            count: _categoryCount(state, category),
            selected: state.selectedCategory == category.id,
            onTap: () => _onCategoryTap(context, category),
          );
        },
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.accent : AppColors.surface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? AppColors.accent : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.onAccent : AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.2)
                      : AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? AppColors.onAccent : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryRail extends StatelessWidget {
  const _CategoryRail({required this.state, required this.categories});

  final MenuState state;
  final List<CategoryModel> categories;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
            child: Text(
              'Categories',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          _RailItem(
            label: 'All items',
            description: 'Everything available now',
            count: state.totalVisibleCount,
            icon: Icons.grid_view_rounded,
            selected: state.selectedCategory == allCategoryId,
            onTap: () => context.read<MenuCubit>().selectCategory(allCategoryId),
          ),
          const SizedBox(height: 8),
          ...categories.map(
            (category) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _RailItem(
                label: category.categoryName,
                description: category.categoryDescription,
                count: _categoryCount(state, category),
                icon: categoryIconFor(category.categoryName),
                selected: state.selectedCategory == category.id,
                onTap: () => _onCategoryTap(context, category),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

int _categoryCount(MenuState state, CategoryModel category) {
  if (BolMenuConfig.isBolCategory(category)) {
    return BolMenuConfig.pieceOptions.length;
  }
  return state.countForCategory(category);
}

void _onCategoryTap(BuildContext context, CategoryModel category) {
  if (BolMenuConfig.isBolCategory(category)) {
    startBolFlow(context);
    return;
  }
  context.read<MenuCubit>().selectCategory(category.id);
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.label,
    required this.count,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.description,
  });

  final String label;
  final String? description;
  final int count;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: selected ? AppColors.accentSoft : AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? AppColors.accent.withValues(alpha: 0.35)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: selected ? AppColors.accent : AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: selected ? AppColors.onAccent : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 15,
                      ),
                    ),
                    if ((description ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        description!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? AppColors.accent : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData categoryIconFor(String name) {
  final value = name.trim().toLowerCase();
  if (value.contains('drink') || value.contains('beverage') || value.contains('bar')) {
    return Icons.local_bar_rounded;
  }
  if (value.contains('dessert') || value.contains('sweet') || value.contains('cake')) {
    return Icons.icecream_rounded;
  }
  if (value.contains('starter') || value.contains('appetizer') || value.contains('snack')) {
    return Icons.tapas_rounded;
  }
  if (value.contains('salad')) {
    return Icons.eco_rounded;
  }
  if (value.contains('pizza')) {
    return Icons.local_pizza_rounded;
  }
  if (value.contains('grill') || value.contains('bbq') || value.contains('meat')) {
    return Icons.outdoor_grill_rounded;
  }
  if (value.contains('coffee') || value.contains('tea')) {
    return Icons.local_cafe_rounded;
  }
  if (value.contains('breakfast')) {
    return Icons.free_breakfast_rounded;
  }
  if (value.contains('seafood') || value.contains('fish')) {
    return Icons.set_meal_rounded;
  }
  if (value.contains('bol')) {
    return Icons.ramen_dining_rounded;
  }
  if (value.contains('dim') || value.contains('boulette')) {
    return Icons.set_meal_rounded;
  }
  return Icons.restaurant_rounded;
}

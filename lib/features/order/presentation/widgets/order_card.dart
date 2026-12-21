import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_decorations.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/app_button.dart';
import '../../data/models/order_model.dart';
import 'item_price_breakdown.dart';

class OrderCard extends StatelessWidget {
  const OrderCard({
    super.key,
    required this.order,
    required this.onPrint,
    this.onSendToKitchen,
    this.onModify,
    this.onComplete,
    this.onCancel,
    this.compact = false,
  });

  final OrderModel order;
  final VoidCallback onPrint;
  final VoidCallback? onSendToKitchen;
  final VoidCallback? onModify;
  final VoidCallback? onComplete;
  final VoidCallback? onCancel;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: AppDecorations.card(radius: 22),
      child: Padding(
        padding: EdgeInsets.all(compact ? 16 : 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.orderNumber,
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatDateTime(order.createdAt),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                _StatusChip(order: order),
              ],
            ),
            SizedBox(height: compact ? 12 : 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _MetaPill(
                  icon: Icons.table_restaurant_rounded,
                  label: order.table.trim().isEmpty
                      ? 'No table'
                      : 'Table ${order.table}',
                ),
                _MetaPill(
                  icon: Icons.person_outline_rounded,
                  label: order.reference.trim().isEmpty
                      ? 'No name'
                      : order.reference.trim(),
                ),
              ],
            ),
            if (order.notes != null && order.notes!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                order.notes!.trim(),
                style: theme.textTheme.bodyMedium,
              ),
            ],
            SizedBox(height: compact ? 12 : 14),
            _OrderActions(
              order: order,
              compact: compact,
              onPrint: onPrint,
              onSendToKitchen: onSendToKitchen,
              onModify: onModify,
              onComplete: onComplete,
              onCancel: onCancel,
            ),
            SizedBox(height: compact ? 12 : 16),
            const Divider(height: 1, color: AppColors.border),
            SizedBox(height: compact ? 12 : 14),
            Text('Items', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            ItemPriceBreakdown(
              items: order.billableItems,
              dense: true,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text('Total', style: theme.textTheme.titleMedium),
                const Spacer(),
                Text(
                  CurrencyFormatter.format(order.orderTotal),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _formatDateTime(DateTime? value) {
    if (value == null) return '—';
    final local = value.toLocal();
    final hour =
        local.hour > 12 ? local.hour - 12 : (local.hour == 0 ? 12 : local.hour);
    final period = local.hour >= 12 ? 'PM' : 'AM';
    final minute = local.minute.toString().padLeft(2, '0');
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[local.month - 1]} ${local.day} • $hour:$minute $period';
  }
}

class _OrderActions extends StatelessWidget {
  const _OrderActions({
    required this.order,
    required this.compact,
    required this.onPrint,
    this.onSendToKitchen,
    this.onModify,
    this.onComplete,
    this.onCancel,
  });

  final OrderModel order;
  final bool compact;
  final VoidCallback onPrint;
  final VoidCallback? onSendToKitchen;
  final VoidCallback? onModify;
  final VoidCallback? onComplete;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final showKitchen =
        !order.isCancelled && onSendToKitchen != null;
    final showModify = order.canModify && onModify != null;
    final showComplete = order.isOpen && onComplete != null;
    final showCancel = order.canCancel && onCancel != null;

    if (!showKitchen && !showModify && !showComplete && !showCancel) {
      return AppButton(
        label: 'Print',
        icon: Icons.print_outlined,
        variant: AppButtonVariant.outline,
        height: 48,
        onPressed: onPrint,
      );
    }

    final buttonHeight = compact ? 48.0 : 52.0;
    final spacing = compact ? 8.0 : 10.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              flex: 2,
              child: AppButton(
                label: 'Print',
                icon: Icons.print_outlined,
                variant: AppButtonVariant.outline,
                height: buttonHeight,
                dense: true,
                fullWidth: true,
                onPressed: onPrint,
              ),
            ),
            if (showKitchen) ...[
              SizedBox(width: spacing),
              Expanded(
                flex: 3,
                child: AppButton(
                  label: 'Send to Kitchen',
                  icon: Icons.restaurant_menu_rounded,
                  variant: AppButtonVariant.success,
                  height: buttonHeight,
                  dense: true,
                  fullWidth: true,
                  onPressed: onSendToKitchen,
                ),
              ),
            ],
          ],
        ),
        if (showModify || showComplete) ...[
          SizedBox(height: spacing),
          Row(
            children: [
              if (showModify)
                Expanded(
                  child: AppButton(
                    label: 'Modify',
                    icon: Icons.edit_outlined,
                    variant: AppButtonVariant.outline,
                    height: buttonHeight,
                    dense: true,
                    fullWidth: true,
                    onPressed: onModify,
                  ),
                ),
              if (showModify && showComplete) SizedBox(width: spacing),
              if (showComplete)
                Expanded(
                  child: AppButton(
                    label: 'Complete Bill',
                    icon: Icons.check_circle_outline_rounded,
                    height: buttonHeight,
                    dense: true,
                    fullWidth: true,
                    onPressed: onComplete,
                  ),
                ),
            ],
          ),
        ],
        if (showCancel) ...[
          SizedBox(height: spacing),
          AppButton(
            label: 'Cancel',
            icon: Icons.cancel_outlined,
            variant: AppButtonVariant.danger,
            height: buttonHeight,
            onPressed: onCancel,
          ),
        ],
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.order});

  final OrderModel order;

  @override
  Widget build(BuildContext context) {
    final (color, background) = switch (order.statusValue) {
      'completed' => (AppColors.success, AppColors.successSoft),
      'cancelled' => (AppColors.error, AppColors.errorSoft),
      _ => (AppColors.accent, AppColors.accentSoft),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        order.statusLabel,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

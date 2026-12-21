import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_decorations.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../order/data/models/order_model.dart';
import '../../../order/presentation/widgets/order_display_styles.dart';
import '../../../order/presentation/widgets/order_info_row.dart';
import '../../../order/presentation/widgets/order_line_items_list.dart';

class KitchenOrderCard extends StatelessWidget {
  const KitchenOrderCard({
    super.key,
    required this.order,
    required this.onComplete,
    required this.isCompleting,
  });

  final OrderModel order;
  final VoidCallback onComplete;
  final bool isCompleting;

  String _formatDateTime(DateTime? value) {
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
    return '${months[local.month - 1]} ${local.day}, ${local.year} • $hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: AppDecorations.card(),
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
                    Text(order.orderNumber, style: OrderDisplayStyles.headline),
                    const SizedBox(height: 6),
                    Text(
                      _formatDateTime(order.createdAt),
                      style: OrderDisplayStyles.bodySecondary,
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Pending',
                  style: OrderDisplayStyles.badge.copyWith(
                    color: AppColors.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          OrderInfoRow(label: 'Table', value: order.table),
          const SizedBox(height: 8),
          OrderInfoRow(label: 'Name', value: order.reference),
          const SizedBox(height: 18),
          const Divider(height: 1),
          const SizedBox(height: 18),
          const Text('Items', style: OrderDisplayStyles.body),
          const SizedBox(height: 14),
          OrderLineItemsList(items: order.kitchenItems),
          const SizedBox(height: 12),
          AppButton(
            label: isCompleting ? 'Completing...' : 'Complete',
            icon: Icons.check_rounded,
            variant: AppButtonVariant.success,
            isLoading: isCompleting,
            onPressed: onComplete,
          ),
        ],
      ),
    );
  }
}

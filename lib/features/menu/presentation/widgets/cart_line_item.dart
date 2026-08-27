import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_decorations.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../bloc/cart_cubit.dart';
import '../widgets/quantity_selector.dart';

class CartLineItem extends StatelessWidget {
  const CartLineItem({
    super.key,
    required this.item,
    required this.index,
    required this.onRemove,
    required this.onQuantityChanged,
  });

  final CartItem item;
  final int index;
  final VoidCallback onRemove;
  final ValueChanged<int> onQuantityChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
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
                    Text(item.productName, style: theme.textTheme.titleMedium),
                    if (item.category.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(item.category, style: theme.textTheme.bodyMedium),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline, color: AppColors.error),
              ),
            ],
          ),
          if (item.specialInstructions.isNotEmpty && !item.isBolBundle) ...[
            const SizedBox(height: 8),
            Text(
              'Note: ${item.specialInstructions}',
              style: theme.textTheme.bodyMedium,
            ),
          ],
          if (item.isBolBundle) ...[
            const SizedBox(height: 8),
            Text('Selection', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            for (final selection in item.bolSelectionLines) ...[
              Text(
                '${selection.quantity} × ${selection.productName}',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 4),
            ],
          ],
          const SizedBox(height: 10),
          _PriceRow(
            label:
                '${item.quantity} × ${CurrencyFormatter.format(item.price)}',
            amount: item.price * item.quantity,
          ),
          if (item.addOns.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Add-ons', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            for (final addon in item.addOns) ...[
              Text(
                addon.quantity > 1
                    ? '+ ${addon.name}  (×${addon.quantity} each)'
                    : '+ ${addon.name}',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 2),
              _PriceRow(
                label:
                    '${addon.quantity * item.quantity} × ${CurrencyFormatter.format(addon.price)}',
                amount: addon.price * addon.quantity * item.quantity,
                indent: true,
              ),
              const SizedBox(height: 6),
            ],
          ],
          const SizedBox(height: 4),
          Row(
            children: [
              QuantitySelector(
                quantity: item.quantity,
                onDecrement: () => onQuantityChanged(item.quantity - 1),
                onIncrement: () => onQuantityChanged(item.quantity + 1),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (item.addOns.isNotEmpty)
                    Text(
                      'Item total',
                      style: theme.textTheme.bodyMedium,
                    ),
                  Text(
                    CurrencyFormatter.format(item.lineTotal),
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: AppColors.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.label,
    required this.amount,
    this.indent = false,
  });

  final String label;
  final double amount;
  final bool indent;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge;

    return Padding(
      padding: EdgeInsets.only(left: indent ? 16 : 0),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(
            CurrencyFormatter.format(amount),
            style: style?.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

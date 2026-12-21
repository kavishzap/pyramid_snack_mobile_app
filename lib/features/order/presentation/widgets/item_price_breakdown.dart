import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../data/models/order_line_item_model.dart';

class ItemPriceBreakdown extends StatelessWidget {
  const ItemPriceBreakdown({
    super.key,
    required this.items,
    this.dense = false,
    this.showItemTotal = true,
  });

  final List<OrderLineItemModel> items;
  final bool dense;
  final bool showItemTotal;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) SizedBox(height: dense ? 10 : 14),
          _ItemBlock(
            item: items[i],
            dense: dense,
            showItemTotal: showItemTotal,
          ),
        ],
      ],
    );
  }
}

class _ItemBlock extends StatelessWidget {
  const _ItemBlock({
    required this.item,
    required this.dense,
    required this.showItemTotal,
  });

  final OrderLineItemModel item;
  final bool dense;
  final bool showItemTotal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleStyle = dense
        ? theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)
        : theme.textTheme.titleMedium;
    final bodyStyle = dense ? theme.textTheme.bodyMedium : theme.textTheme.bodyLarge;
    final muteStyle = theme.textTheme.bodyMedium;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item.productName, style: titleStyle),
        if (item.category.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(item.category, style: muteStyle),
        ],
        const SizedBox(height: 6),
        _PriceRow(
          label:
              '${item.quantity} × ${CurrencyFormatter.format(item.foodUnitPrice)}',
          amount: item.baseTotal,
          style: bodyStyle,
        ),
        for (final addon in item.addOns) ...[
          const SizedBox(height: 4),
          _AddonRow(
            item: item,
            addon: addon,
            style: muteStyle,
          ),
        ],
        if (item.specialInstructions.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Note: ${item.specialInstructions}',
            style: muteStyle,
          ),
        ],
        if (showItemTotal && item.hasAddOns) ...[
          const SizedBox(height: 6),
          _PriceRow(
            label: 'Item total',
            amount: item.baseTotal + item.addOnsExtra,
            style: (bodyStyle ?? const TextStyle()).copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
            emphasize: true,
          ),
        ],
      ],
    );
  }
}

class _AddonRow extends StatelessWidget {
  const _AddonRow({
    required this.item,
    required this.addon,
    required this.style,
  });

  final OrderLineItemModel item;
  final OrderAddOnLineModel addon;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final servings = addon.servingsPerItem;
    final totalQty = addon.totalServings(item.quantity);
    final name = servings > 1
        ? '+ ${addon.displayName}  (×$servings each)'
        : '+ ${addon.displayName}';
    final qtyLabel = '$totalQty × ${CurrencyFormatter.format(addon.unitPrice)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: style),
        const SizedBox(height: 2),
        _PriceRow(
          label: qtyLabel,
          amount: addon.extraTotal(item.quantity),
          style: style,
          indent: true,
        ),
      ],
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.label,
    required this.amount,
    required this.style,
    this.indent = false,
    this.emphasize = false,
  });

  final String label;
  final double amount;
  final TextStyle? style;
  final bool indent;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: indent ? 16 : 0),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(
            CurrencyFormatter.format(amount),
            style: (style ?? const TextStyle()).copyWith(
              fontWeight: emphasize ? FontWeight.w700 : FontWeight.w600,
              color: emphasize ? AppColors.accent : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

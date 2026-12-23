import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../data/models/dining_table_model.dart';
import '../../data/models/order_model.dart';

class DiningTableDropdown extends StatelessWidget {
  const DiningTableDropdown({
    super.key,
    required this.tables,
    required this.selectedTableId,
    required this.isLoading,
    required this.onChanged,
    this.error,
    this.onRetry,
    this.allowEmpty = true,
    this.emptyLabel = 'All tables',
  });

  final List<DiningTableModel> tables;
  final String? selectedTableId;
  final bool isLoading;
  final String? error;
  final VoidCallback? onRetry;
  final ValueChanged<DiningTableModel?> onChanged;
  final bool allowEmpty;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return InputDecorator(
        decoration: _decoration(),
        child: Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Text(
              'Loading tables…',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: AppColors.textTertiary,
                  ),
            ),
          ],
        ),
      );
    }

    if (error != null) {
      return InputDecorator(
        decoration: _decoration(errorText: error),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: onRetry,
            child: const Text('Retry'),
          ),
        ),
      );
    }

    return DropdownButtonFormField<String>(
      value: _resolvedValue,
      isExpanded: true,
      decoration: _decoration(),
      hint: Text(allowEmpty ? emptyLabel : 'Select a table'),
      items: [
        if (allowEmpty)
          DropdownMenuItem<String>(
            value: _emptyValue,
            child: Text(emptyLabel),
          ),
        for (final table in tables)
          DropdownMenuItem<String>(
            value: table.id,
            child: Text(table.label),
          ),
      ],
      onChanged: (value) {
        if (value == null || value == _emptyValue) {
          onChanged(null);
          return;
        }
        for (final table in tables) {
          if (table.id == value) {
            onChanged(table);
            return;
          }
        }
        onChanged(null);
      },
    );
  }

  static const _emptyValue = '__all__';

  String? get _resolvedValue {
    final ids = {for (final table in tables) table.id};
    if (selectedTableId != null && ids.contains(selectedTableId)) {
      return selectedTableId;
    }
    return allowEmpty ? _emptyValue : null;
  }

  InputDecoration _decoration({String? errorText}) {
    return InputDecoration(
      labelText: 'Table',
      filled: true,
      fillColor: AppColors.surfaceMuted,
      prefixIcon: const Icon(Icons.chair_alt_outlined),
      errorText: errorText,
    );
  }
}

class CustomerOption {
  const CustomerOption({
    required this.name,
    required this.table,
    required this.orderCount,
    required this.total,
    required this.orderNumbers,
  });

  final String name;
  final String table;
  final int orderCount;
  final double total;
  final List<String> orderNumbers;

  static List<CustomerOption> fromOrders(List<OrderModel> orders) {
    final grouped = <String, CustomerOption>{};

    for (final order in orders.where((item) => item.isBillable)) {
      final name = order.reference.trim();
      if (name.isEmpty) continue;

      final table = order.table.trim();
      final key = '${name.toLowerCase()}|$table';
      final existing = grouped[key];
      final orderNumber = order.orderNumber.trim();
      if (existing == null) {
        grouped[key] = CustomerOption(
          name: name,
          table: table,
          orderCount: 1,
          total: order.orderTotal,
          orderNumbers: [
            if (orderNumber.isNotEmpty) orderNumber,
          ],
        );
      } else {
        grouped[key] = CustomerOption(
          name: existing.name,
          table: existing.table,
          orderCount: existing.orderCount + 1,
          total: existing.total + order.orderTotal,
          orderNumbers: [
            ...existing.orderNumbers,
            if (orderNumber.isNotEmpty &&
                !existing.orderNumbers.contains(orderNumber))
              orderNumber,
          ],
        );
      }
    }

    final customers = grouped.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return customers;
  }
}

class CustomerSelectTile extends StatelessWidget {
  const CustomerSelectTile({
    super.key,
    required this.customer,
    required this.onTap,
    this.selected = false,
  });

  final CustomerOption customer;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: selected ? AppColors.accentSoft : AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: selected
                    ? AppColors.accent
                    : AppColors.accentSoft,
                foregroundColor:
                    selected ? AppColors.onAccent : AppColors.accent,
                child: Text(
                  customer.name[0].toUpperCase(),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(customer.name, style: theme.textTheme.titleMedium),
                    Text(
                      customer.table.isEmpty
                          ? '${customer.orderCount} orders'
                          : 'Table ${customer.table} · ${customer.orderCount} orders',
                      style: theme.textTheme.bodyMedium,
                    ),
                    if (customer.orderNumbers.isNotEmpty)
                      Text(
                        customer.orderNumbers.join(' · '),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                CurrencyFormatter.format(customer.total),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

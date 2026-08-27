import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../data/models/cart_addon_model.dart';
import '../../data/models/product_model.dart';

Future<List<CartAddOn>> showAddOnPickerSheet({
  required BuildContext context,
  required List<ProductModel> addOnProducts,
  String categoryName = 'Add ons',
  String? parentCategoryName,
}) {
  return showModalBottomSheet<List<CartAddOn>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => _AddOnPickerSheet(
      addOnProducts: addOnProducts,
      categoryName: categoryName,
      parentCategoryName: parentCategoryName,
    ),
  ).then((value) => value ?? <CartAddOn>[]);
}

class _AddOnPickerSheet extends StatefulWidget {
  const _AddOnPickerSheet({
    required this.addOnProducts,
    required this.categoryName,
    this.parentCategoryName,
  });

  final List<ProductModel> addOnProducts;
  final String categoryName;
  final String? parentCategoryName;

  @override
  State<_AddOnPickerSheet> createState() => _AddOnPickerSheetState();
}

class _AddOnPickerSheetState extends State<_AddOnPickerSheet> {
  final Map<String, int> _selected = {};

  void _toggle(ProductModel product) {
    setState(() {
      if (_selected.containsKey(product.id)) {
        _selected.remove(product.id);
      } else {
        _selected[product.id] = 1;
      }
    });
  }

  void _increment(ProductModel product) {
    setState(() {
      _selected[product.id] = (_selected[product.id] ?? 0) + 1;
    });
  }

  void _decrement(ProductModel product) {
    setState(() {
      final current = _selected[product.id] ?? 0;
      if (current <= 1) {
        _selected.remove(product.id);
      } else {
        _selected[product.id] = current - 1;
      }
    });
  }

  List<CartAddOn> _buildSelection() {
    return widget.addOnProducts
        .where((product) => _selected.containsKey(product.id))
        .map(
          (product) => CartAddOn(
            productId: product.id,
            name: product.productName,
            price: product.productSellingPrice,
            quantity: _selected[product.id] ?? 1,
            manufacturingPrice: product.productManufacturingPrice,
          ),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderStrong,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.categoryName,
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.parentCategoryName == null ||
                                  widget.parentCategoryName!.trim().isEmpty
                              ? 'Choose extras from this category'
                              : 'Extras for ${widget.parentCategoryName}',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${widget.addOnProducts.length}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.addOnProducts.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'No add-ons for this category.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                  itemCount: widget.addOnProducts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final product = widget.addOnProducts[index];
                    final isSelected = _selected.containsKey(product.id);
                    final qty = _selected[product.id] ?? 0;

                    return Material(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        onTap: () => _toggle(product),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.outline,
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      product.productName,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      CurrencyFormatter.format(
                                        product.productSellingPrice,
                                      ),
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                  ],
                                ),
                              ),
                              if (isSelected) ...[
                                IconButton(
                                  onPressed: () => _decrement(product),
                                  icon: const Icon(Icons.remove_circle_outline),
                                ),
                                Text('$qty', style: theme.textTheme.titleMedium),
                                IconButton(
                                  onPressed: () => _increment(product),
                                  icon: const Icon(Icons.add_circle_outline),
                                ),
                              ] else
                                Icon(
                                  Icons.circle_outlined,
                                  color: theme.colorScheme.outline,
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: AppButton(
                label: 'Add Selected',
                onPressed: () => Navigator.pop(context, _buildSelection()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
